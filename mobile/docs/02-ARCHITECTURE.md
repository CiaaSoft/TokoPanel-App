# CiaaTopUp Android — Tahap 2: Rancangan Arsitektur Flutter

Dasar: `01-AUDIT-REPORT.md`. Dokumen ini **hanya rancangan**; belum ada kode aplikasi dan tidak ada
perubahan pada website maupun backend production. Spesifikasi endpoint baru ada di `03-BACKEND-ADDITIONS-SPEC.md`.

## 0. Keputusan Kunci (ringkas)

| Topik | Keputusan |
|---|---|
| Framework | Flutter (Dart 3), Android native experience, **tanpa WebView sebagai app**. Satu-satunya WebView: kotak kecil widget Turnstile bila CAPTCHA aktif (bagian 4.4) |
| State management | `flutter_riverpod` (tanpa codegen) |
| Networking | `dio` + interceptor (auth, device-id, refresh, error mapping) |
| Model data | **Ditulis manual (`fromJson`)**, tanpa `build_runner`/`freezed`. Alasan: sandbox kerja saya tidak punya Flutter, jadi kode generate tidak bisa saya verifikasi; kode manual lebih mudah dikoreksi dari log CI |
| Navigasi | `go_router` + `StatefulShellRoute` (bottom navigation 5 tab) |
| Token | `flutter_secure_storage` (Android Keystore) |
| Backend | Tetap FastAPI existing; hanya **penambahan endpoint (additive)**, tidak ada perubahan kontrak lama |
| Build | **GitHub Actions** (CI + release APK/AAB). Laptop Anda tidak dipakai build |
| Push | FCM ditunda; arsitektur sudah memisahkan `NotificationService` agar FCM tinggal ditambah |

Catatan jujur: karena Flutter tidak ada di sandbox saya, kode dari Tahap 3 dan seterusnya **pertama kali dikompilasi di GitHub Actions**.
Alur kerja: saya tulis kode → Anda push ke branch → CI menjalankan `analyze` + `test` → log error Anda kirim → saya perbaiki sampai hijau.

---

## 1. Struktur Folder `mobile/`

```
mobile/
├── pubspec.yaml                 # dependensi, constraint caret; pubspec.lock di-commit
├── analysis_options.yaml        # flutter_lints + aturan ketat (no print, prefer_const, dst.)
├── README.md
├── docs/                        # 01-AUDIT, 02-ARCHITECTURE, 03-BACKEND-SPEC, INSTALL, API, TEST-REPORT, PLAYSTORE
├── assets/
│   ├── images/ (logo, splash, empty states)   └── fonts/ (font dibundel, tidak diunduh runtime)
├── android/                     # Gradle, manifest, network_security_config, signing via key.properties
├── lib/
│   ├── main.dart                # runApp(ProviderScope(...))
│   ├── app.dart                 # MaterialApp.router, tema, locale id_ID
│   ├── core/
│   │   ├── config/              # AppConfig (baseUrl dari --dart-define, flags), constants
│   │   ├── network/             # api_client.dart, interceptors/, api_exception.dart, connectivity.dart
│   │   ├── storage/             # secure_token_store.dart, device_id_store.dart, prefs (non-sensitif)
│   │   ├── error/               # app_failure.dart (sealed), error_mapper.dart
│   │   ├── router/              # app_router.dart, route_names.dart, guards
│   │   ├── theme/               # tokens warna, ThemeData light+dark, gradient brand
│   │   ├── notifications/       # notification_service.dart (interface), in_app_notification_service.dart
│   │   └── utils/               # rupiah, tanggal WIB, clipboard, debounce, validators
│   ├── shared/
│   │   └── widgets/             # skeleton, empty_state, error_view, primary_button, money_text, status_chip,
│   │                            #   async_value_view, connectivity_banner, biometric_gate, qr_card
│   └── features/
│       ├── auth/        (data: auth_repository, models | application: session_controller | presentation: splash, login, register, otp, 2fa, forgot, captcha_widget)
│       ├── home/        (dashboard: saldo, ringkasan, pengumuman, aksi cepat)
│       ├── store/       (plans, plan detail, checkout form, preview, bayar saldo/QRIS, hasil)
│       ├── servers/     (daftar & detail server, resources, power, auto-restart/auto-renew, client key, kredensial, perpanjang)
│       ├── wallet/      (deposit, QRIS topup, voucher, tier upgrade, referral)
│       ├── history/     (billing gabungan, transactions, struk)
│       ├── notifications/ (daftar pengumuman, status baca)
│       ├── support/     (tiket, live chat, FAQ/kontak)
│       ├── account/     (profil, ubah profil, ganti sandi, 2FA, WhatsApp, API key, hapus akun, tema, tentang)
│       └── content/     (blog opsional, top global opsional, cek masa aktif opsional)
└── test/
    ├── fixtures/                # contoh JSON respons backend (dari serializer di server.py)
    ├── core/  ├── features/  └── widget/
integration_test/                # alur end-to-end (jalan di emulator CI terhadap staging)
```

Pola per fitur (3 lapis, sengaja ramping agar tidak berlebihan boilerplate):

```
data/          <Feature>Repository (satu-satunya yang memanggil ApiClient) + model + parsing JSON defensif
application/   Notifier/AsyncNotifier Riverpod (state + aksi); tidak menyentuh Dio
presentation/  Screen + widget; hanya membaca provider
```

---

## 2. Komunikasi dengan Backend

### 2.1 Konfigurasi
- `BASE_URL` lewat `--dart-define=API_BASE_URL=https://tokopanel.ciaatopup.com` (bukan rahasia). Staging: URL berbeda, build flavor `staging`/`prod`.
- Semua endpoint di bawah `{BASE_URL}/api`. HTTPS wajib; `network_security_config.xml` melarang cleartext (kecuali emulator debug `10.0.2.2`).

### 2.2 `ApiClient` (Dio) dan urutan interceptor

| Urutan | Interceptor | Tugas |
|---|---|---|
| 1 | `DeviceIdInterceptor` | Menambah `X-Device-Id` (UUID acak persisten, dibuat sekali) dan `X-Client: mobile` |
| 2 | `AuthInterceptor` | Menambah `Authorization: Bearer <access>` kecuali endpoint publik/auth |
| 3 | `RefreshInterceptor` | Pada 401 (bukan dari login/refresh): panggil `/auth/refresh` **satu kali bersama** (single-flight via `Completer`), ulangi request asli sekali. Gagal → `SessionController.expire()` |
| 4 | `RetryInterceptor` | Retry otomatis **hanya GET** pada timeout/koneksi putus/502/503/520 (maks 2x, backoff 400ms/1,2s). **POST tidak pernah di-retry otomatis** |
| 5 | `ErrorInterceptor` | Memetakan `DioException` → `AppFailure` |

Timeout: connect 10 dtk, receive 30 dtk; khusus pembelian panel (`/checkout/balance`, `/panel/order`, `/renew`) receive 90 dtk
(backend membuat server di Pterodactyl, batas serverless 60 dtk).

### 2.3 Aturan keamanan transaksi di client
- App **hanya mengirim** `plan_id`, `panel_username`, `panel_password`, `room_name`, `bonus_code`, `amount` deposit. Harga/diskon/total tidak pernah dikirim; nilai yang tampil selalu hasil `/checkout/preview`.
- Tombol bayar dikunci setelah ditekan (`isSubmitting`) agar tidak dobel kirim; backend punya cooldown 20 dtk sebagai jaring kedua.
- Jika request pembelian **timeout**, app tidak mengulang; ia membuka layar "Memeriksa status pesanan…" yang memuat `GET /panel/orders` dan `GET /billing` untuk melihat apakah order terbentuk, lalu memberi tahu user.
- Respons divalidasi: tipe field diperiksa saat parse, field wajib hilang → `ParseFailure` (bukan crash).

### 2.4 Kebijakan error (`AppFailure`, sealed class)

| Failure | Sumber | Perilaku UI |
|---|---|---|
| `NetworkFailure` | tidak ada internet, DNS, timeout | Banner "Tidak ada koneksi" + tombol Coba lagi; data terakhir tetap tampil bila ada |
| `UnauthorizedFailure` | 401 setelah refresh gagal | Kembali ke login dengan pesan sesi berakhir |
| `ForbiddenFailure` | 403 (akun ditangguhkan, WA belum verifikasi, email belum verifikasi) | Pesan backend; akun ditangguhkan → logout paksa |
| `ValidationFailure` | 400/422 (`detail` string atau array `msg`) | Pesan di bawah field / snackbar |
| `RateLimitFailure` | 429 | Pesan backend + countdown tombol |
| `ServerFailure` | 5xx, 502 gateway, Cloudflare 520 | "Server sedang sibuk", Coba lagi |
| `ParseFailure` | respons tak sesuai | Pesan generik + dilaporkan ke log lokal |

Pesan backend sudah berbahasa Indonesia (`detail`), langsung ditampilkan. Tidak ada stack trace/ID internal yang ditampilkan ke user.

### 2.5 Pola loading & koneksi
- Setiap layar daftar: `AsyncValue` → **skeleton** saat loading pertama, `RefreshIndicator` (pull-to-refresh), `EmptyState` bila kosong, `ErrorView` + retry bila gagal.
- `connectivity_plus` hanya untuk banner informatif; kebenaran status tetap dari hasil request.
- Refresh otomatis saat app kembali ke foreground (`AppLifecycleListener`) untuk saldo, order aktif, dan status pembayaran pending.
- Cache: hanya di memori (Riverpod `keepAlive`) untuk `/plans`, `/public/settings`, `/announcements` (stale-while-revalidate). **Tidak ada data sensitif disimpan ke disk** selain token.
- Backend tidak punya paginasi (daftar dibatasi 50–100 item); klien memakai `ListView.builder` + pencarian/filter lokal. Bila nanti perlu, paginasi diusulkan sebagai endpoint baru (tidak dilakukan sekarang).

---

## 3. Pemetaan Endpoint → Repository

| Repository | Endpoint yang dipakai |
|---|---|
| `AuthRepository` | `POST /auth/register|verify-otp|resend-otp|login|login/verify-2fa|forgot-password|reset-password`, `GET /auth/me`, `POST /auth/refresh`★, `POST /auth/logout`+`/auth/mobile/logout`★ |
| `AppSettingsRepository` | `GET /public/settings` (fitur beli/perpanjang aktif, min/max deposit, kontak, **captcha**), `GET /public/tiers` |
| `HomeRepository` | `GET /me/summary`, `GET /announcements`, `GET /referral` |
| `StoreRepository` | `GET /plans`, `POST /checkout/preview`, `POST /checkout`, `POST /checkout/balance`, `GET /checkout/{ref}`, `POST /checkout/{ref}/cancel` |
| `ServerRepository` | `GET /panel/orders`, `GET /panel/orders/{id}`, `/credentials`, `/resources`, `POST /power`, `/auto-restart`, `/auto-renew`, `PUT|DELETE /client-key`, `GET /renew-quote`, `POST /renew`, `POST /renew-qris`, `GET /panel/renew-qris/{id}` |
| `WalletRepository` | `POST /topups`, `GET /topups`, `GET /topups/{id}/state`, `POST /topups/{id}/cancel`, `GET /topups/{id}/receipt`, `POST /vouchers/redeem`, `POST /me/tier/upgrade` |
| `HistoryRepository` | `GET /billing`, `GET /transactions`, `GET /receipt/{rid}` |
| `SupportRepository` | `GET|POST /tickets`, `/tickets/{id}/reply`, `/rating`; `/chat/config|mine|start|{id}|message|image|end|rate` |
| `AccountRepository` | `GET|POST /profile/wa`, `/wa/request`, `/wa/verify`, `POST /profile/2fa`, `/profile/webhook`, `POST /auth/api-key`, **`PUT /profile`★, `POST /profile/password`★, `POST /profile/account/delete-request|delete-cancel`★** |
| `ContentRepository` (opsional) | `GET /blog`, `/blog/{slug}`, `/blog/{slug}/comments`, `/public/top-customers`, `/public/masa-aktif*` |

★ = endpoint baru (lihat dokumen 03). Tidak dipakai di app: `/admin/*`, `/api/v1/*`, `/webhooks/*`, `/topups/{id}/stream` (SSE), route invoice HTML.

### 3.1 Alur kritis

**Beli panel (saldo)**
`StoreScreen` → `PlanDetail` → cek gerbang (`features.purchase_enabled`, WA terverifikasi via `GET /profile/wa`) → form (nama ruang, username 3–20, sandi ≥8, kode bonus) → `POST /checkout/preview` → konfirmasi → `POST /checkout/balance` → layar sukses berisi kredensial (disembunyikan, tampil setelah biometrik/konfirmasi).

**Beli panel (QRIS)**
`POST /checkout` → layar pembayaran: render `payment_code` sebagai QR (`qr_flutter`), hitung mundur dari `seconds_left`, **polling `GET /checkout/{ref}` tiap 3 dtk** (berhenti saat status ≠ `pending`, saat layar ditutup, atau app masuk background; lanjut saat resume) → status `active` → layar sukses. Tombol: Batalkan, Simpan/Bagikan QR.
Catatan verifikasi (Tahap 4): format isi `payment_code` (string QRIS EMV vs URL/gambar) akan dipastikan dengan respons staging; parser disiapkan untuk ketiganya.

**Deposit**
`POST /topups` (min/max dari `/public/settings`, dicek di client hanya untuk UX, backend tetap penentu) → layar QRIS yang sama komponennya → polling `GET /topups/{id}/state` tiap 3 dtk → saldo di-refresh saat `paid`.

**Server**: daftar dari `/panel/orders`; detail memuat `/resources` (polling 5–10 dtk **hanya saat layar terbuka**), aksi power dengan dialog konfirmasi untuk stop/kill/restart. Bila `has_client_key == false`, tampil panduan memasang client key (`PUT /client-key`) — field disembunyikan dan dikosongkan dari memori setelah kirim.

---

## 4. Autentikasi & Manajemen Sesi

### 4.1 Alur token
```
Login/Register/OTP/2FA/Reset  ──(header X-Client: mobile)──►  body: {user, tokens:{access, refresh, expires_in}}
                                   (cookie web tetap dikirim seperti biasa)
Access token  : 30 menit (jenis "access" — diterima get_current_user tanpa perubahan)
Refresh token : 30 hari, rotasi tiap pakai, disimpan server (hash), terikat device_id
```
- Fallback kompatibilitas: bila respons login belum memuat `tokens` (backend belum di-update), klien membaca header `Set-Cookie` (`access_token`, `refresh_token`) — sehingga pengembangan Tahap 3–4 tidak tertahan rollout backend. Fallback dihapus setelah backend baru live.
- Rotasi + deteksi pemakaian ulang refresh token lama → seluruh sesi device tersebut dicabut (detail di dokumen 03).

### 4.2 `SessionController` (AsyncNotifier)
Status: `unknown` → (`unauthenticated` | `authenticated(user)` | `twoFactorPending(email)` | `otpPending(email)`).
- **Splash**: baca token dari secure storage → bila ada, `GET /auth/me` (interceptor menyegarkan bila perlu) → `authenticated`; bila tidak/gagal → `unauthenticated`. Animasi splash minimum ±1 dtk agar tidak berkedip.
- `login()`, `register()`, `verifyOtp()`, `verify2fa()`, `forgot/reset()`, `logout()` (panggil server dulu, **selalu** hapus token lokal walau gagal jaringan), `expire(reason)`.
- Akun ditangguhkan (403 "Akun ditangguhkan") → sesi dihapus + pesan.
- Pengguna model `UserProfile` memakai **whitelist field** (`id,name,email,balance,tier,role,twofa_enabled,wa_number,wa_verified,api_key,referral_code,created_at,deletion_*`); field internal (`register_ip`, dsb.) diabaikan.
- Admin: role `admin` tetap bisa masuk, tapi app pelanggan tidak menyediakan fitur admin.

### 4.3 Penyimpanan token (keamanan)
| Data | Tempat | Catatan |
|---|---|---|
| access/refresh token, expiry | `flutter_secure_storage` (Android Keystore, AES) | dihapus saat logout/expire |
| device id | secure storage | tidak berubah antar login |
| preferensi (tema, status baca pengumuman, onboarding) | `shared_preferences` | non-sensitif |
| password panel, API key | **tidak pernah disimpan**; hanya di memori saat layar terbuka | tampil setelah biometrik/PIN perangkat (`local_auth`) bila tersedia |

Hardening Android: `android:allowBackup="false"` + `dataExtractionRules`/`fullBackupContent` mengecualikan data app;
`FLAG_SECURE` pada layar kredensial/API key (blokir screenshot & preview recent apps);
release di-build dengan `--obfuscate --split-debug-info`; tidak ada secret di aplikasi (hanya base URL & Turnstile *site key*, yang memang publik dan dibaca runtime dari `/public/settings`);
tidak ada certificate pinning pada sertifikat leaf (Cloudflare merotasi sertifikat; pinning berisiko mengunci user), keamanan bertumpu pada HTTPS + validasi sistem.
Log aplikasi tidak pernah mencetak token, sandi, atau body autentikasi.

### 4.4 CAPTCHA Turnstile — hasil audit dan rancangan mobile

**Hasil audit (dari kode):**
- Default **nonaktif** (`turnstile_enabled: False`). Nilai production **disimpan di MongoDB** (`settings.security`: `turnstile_enabled`, `turnstile_site_key`, `turnstile_secret`), dikelola di Admin › Pengaturan › Keamanan. **Status aktif/tidaknya di production tidak bisa dibaca dari source code**; saya juga tidak bisa menjangkau situs dari sandbox.
- Cara Anda memastikan (tanpa mengubah apa pun): buka Admin › Pengaturan › Keamanan, atau jalankan
  `curl -s https://tokopanel.ciaatopup.com/api/public/settings` lalu lihat blok `"captcha": {"enabled": …, "site_key": …}`. Endpoint ini publik dan **tidak membocorkan secret**.
- Validasi: field `captcha` di body `POST /auth/register`, `/auth/login`, `/auth/forgot-password` → server memanggil Cloudflare `siteverify` dengan secret + IP pengguna. Tidak ada pengecekan hostname/action. Jika Cloudflare tidak terjangkau, validasi dilewati (fail-open; tetap ada rate limit). Endpoint lain (verify-otp, 2FA, reset-password) tidak memakai CAPTCHA.

**Rancangan (proteksi tidak dikurangi, tidak ada bypass):**
1. Saat membuka layar Login/Daftar/Lupa sandi, app membaca `captcha.enabled/site_key` dari `/public/settings` (runtime; tidak di-hardcode).
2. Jika `enabled` → tampil `CaptchaWidget`: WebView kecil (`webview_flutter`) memuat HTML minimal yang merender Turnstile dengan `site_key`, dimuat dengan `baseUrl = https://tokopanel.ciaatopup.com` sehingga hostname yang dilihat Cloudflare sama dengan situs web (domain sudah terdaftar di widget Turnstile Anda). Token dikirim ke Flutter via `JavaScriptChannel`, lalu dimasukkan ke field `captcha`.
3. WebView dibatasi: JavaScript aktif hanya untuk widget ini, navigasi diblokir selain `challenges.cloudflare.com` & `*.cloudflare.com`, tanpa akses file/konten lokal, token dibuang setelah dipakai/kedaluwarsa (reset widget saat gagal, sama seperti web).
4. Jika `enabled == false`, widget tidak tampil dan field `captcha` tidak dikirim (perilaku identik dengan web).
5. Peningkatan opsional di masa depan (butuh persetujuan terpisah): atestasi **Google Play Integrity** sebagai pengganti CAPTCHA khusus mobile. Tidak dikerjakan sekarang.

---

## 5. Navigasi & Struktur Halaman

Bottom navigation (5 tab, `StatefulShellRoute` agar state tiap tab terjaga):

| Tab | Isi |
|---|---|
| **Beranda** | Kartu saldo + aksi cepat (Isi saldo, Beli panel, Voucher), ringkasan server aktif/akan habis, pengumuman, lonceng notifikasi, pintasan bantuan |
| **Produk** | Daftar paket (`/plans`) dengan flash sale & stok, detail paket, alur beli |
| **Server** | Daftar server (status, sisa hari), detail, kontrol power, perpanjang |
| **Riwayat** | Billing gabungan + transaksi saldo, detail & struk |
| **Akun** | Profil, keamanan (sandi, 2FA, WhatsApp, API key), tier & referral, tema, bantuan, hapus akun, keluar |

Rute (go_router): 
```
/splash   /login   /register   /verify-otp   /login/2fa   /forgot
/home  /store  /store/plan/:id  /store/checkout/:id  /store/pay/:ref  /store/done/:ref
/servers  /servers/:id  /servers/:id/renew  /servers/:id/credentials
/wallet/topup  /wallet/topup/:id  /wallet/voucher  /wallet/tier  /wallet/referral
/history  /history/:kind/:id
/notifications
/support  /support/tickets  /support/tickets/:id  /support/chat  /support/new
/account  /account/profile  /account/password  /account/security  /account/whatsapp  /account/api-key  /account/delete  /account/about
/blog (opsional)  /blog/:slug  /top  /cek-masa-aktif
```
Guard `redirect`: belum login → `/login`; sudah login membuka `/login` → `/home`; sesi `unknown` → `/splash`.
Tombol back mengikuti Predictive Back Android; deep link internal disiapkan lewat skema `ciaatopup://` untuk payload notifikasi (`{type, id}`) agar FCM nanti hanya meneruskan payload yang sama.

### 5.1 Notifikasi (tanpa FCM, siap FCM)
```dart
abstract class NotificationService {
  Stream<List<AppNotification>> watch();   // sumber untuk lonceng & daftar
  Future<void> refresh();
  Future<void> markRead(String id);
}
// Sekarang: InAppNotificationService = /announcements + peristiwa lokal (deposit sukses, order aktif, tiket dibalas)
// Nanti   : FcmNotificationService   = token → POST /devices (endpoint E5, belum ada) + payload {type,id} → rute yang sama
```
Batas yang harus Anda ketahui: tanpa FCM, konfirmasi pembayaran **hanya terdeteksi saat app terbuka** (polling) atau saat dibuka kembali; app tidak melakukan polling di background demi baterai.

### 5.2 Tampilan
Identitas brand CiaaTopUp (gradasi biru–ungu, tema gelap sebagai default futuristik + mode terang), token warna terpusat, Material 3, font dibundel,
kartu bersudut membulat, animasi ringan (≤300 ms, `AnimatedSwitcher`/`Hero` terbatas) supaya mulus di perangkat low-end, skeleton buatan sendiri (tanpa paket), ikon/splash dari aset logo CiaaTopUp. Tidak menyalin identitas visual aplikasi lain.

---

## 6. Kompatibilitas Android

| Aspek | Rencana |
|---|---|
| `minSdk` | Mengikuti minimum SDK Flutter yang dipakai (≈ Android 6–7); dikunci saat Tahap 3 setelah versi Flutter dipilih |
| `targetSdk`/`compileSdk` | Mengikuti syarat Google Play terkini; **wajib dicek ulang di Tahap 7** (kebijakan berubah tiap tahun) |
| Layar | Responsif: `LayoutBuilder` + breakpoint (compact <600dp, medium ≥600dp); teks `textScaler` dibatasi 0,9–1,3; uji 320dp–tablet; edge-to-edge + `SafeArea`, dukung notch |
| Performa low-end | `const` widget, `ListView.builder`, gambar ringan & di-cache, tanpa animasi berat, target jalan baik di RAM 2 GB |
| ABI | APK release dipecah per-ABI (arm64-v8a, armeabi-v7a, x86_64) **plus** APK universal untuk uji; AAB untuk Play |
| Android 13+ | Izin notifikasi (`POST_NOTIFICATIONS`) baru diminta saat fitur notifikasi lokal dipakai; tidak ada izin lain di awal selain `INTERNET` |
| Penyimpanan QR | Android 10+ lewat MediaStore (tanpa izin storage); di bawahnya memakai berbagi (share sheet) |
| Predictive back, 16 KB page size | `enableOnBackInvokedCallback=true`; dependensi native dicek kompatibel 16 KB (syarat Play) |
| Bahasa | `id_ID` utama; string dikumpulkan di satu tempat agar mudah ditambah bahasa Inggris |
| Pembaruan | Dipublikasi via Play; versi minimum yang didukung dapat dipaksa nanti dengan endpoint konfigurasi (usulan opsional, belum termasuk) |

---

## 7. Rencana Pengujian

| Lapisan | Isi | Dijalankan di |
|---|---|---|
| Unit | parsing model dari `test/fixtures` (bentuk JSON diambil dari serializer backend), `ErrorMapper`, validator, format rupiah/tanggal WIB, `SessionController` (login, refresh single-flight, expire), repository dengan Dio *fake adapter* | CI tiap push |
| Widget | form login/daftar (validasi), `PlanCard`, layar QRIS (countdown & perubahan status dengan fake timer), empty/error/skeleton states, gerbang WhatsApp | CI tiap push |
| Backend | pytest untuk endpoint baru di `backend/tests/` (refresh, rotasi & pemakaian ulang, ganti sandi, hapus akun, profil, opt-in `X-Client`) memakai service MongoDB di GitHub Actions; **regresi**: tes lama (`test_*.py`) tetap harus lulus | CI pada branch, sebelum merge |
| Integrasi | `integration_test` di emulator Android (CI) terhadap **staging** (Docker Compose + Mongo uji); PayGet/Pterodactyl di-stub atau memakai akun uji | CI manual (`workflow_dispatch`) |
| Smoke produksi | Hanya **GET publik** (`/plans`, `/public/settings`) — tidak ada tulis ke production | manual |
| Manual | alur beli saldo & QRIS, deposit, power server, logout/login, rotasi layar, mode gelap, offline/airplane mode, perangkat fisik | Anda, memakai APK dari CI |

Tidak ada pengujian transaksi (menulis data) terhadap production.

---

## 8. Rencana Build via GitHub Actions

Workflow baru, **terpisah** dari `deploy.yml`:

| Workflow | Pemicu | Isi |
|---|---|---|
| `mobile-ci.yml` | push/PR dengan perubahan di `mobile/**` | setup Java 17 + Flutter (versi dikunci) → `pub get` → `dart format --set-exit-if-changed` → `flutter analyze` → `flutter test --coverage` → build APK debug (cek kompilasi) → upload laporan |
| `backend-tests.yml` | PR yang mengubah `backend/**` | Python + service MongoDB → `pytest` (tes lama + tes endpoint baru) |
| `mobile-release.yml` | tag `mobile-v*` atau `workflow_dispatch` | decode keystore dari Secrets → `flutter build apk --release --split-per-abi` + universal → `flutter build appbundle --release --obfuscate --split-debug-info` → **verifikasi**: `apksigner verify`, `aapt2 dump badging` (package `com.ciaatopup.app`, versionName/Code), `bundletool validate`, SHA-256 → upload artifact (APK, AAB, simbol debug) |

Secrets yang perlu Anda buat di GitHub (tidak pernah masuk repository/artifact):
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
Keystore dibuat **sekali** dengan `keytool` (ringan, bisa di laptop Anda; panduan di Tahap 7), lalu dicadangkan di dua tempat. Disarankan memakai **Play App Signing** (keystore Anda = upload key).
Hardening workflow: `permissions: contents: read`, action pihak ketiga dikunci ke commit SHA, artifact retensi pendek, `concurrency` per ref, tidak ada langkah yang menyentuh VPS.

### ⚠️ Risiko deploy yang harus dijaga
`deploy.yml` existing **otomatis mendeploy ke VPS pada push ke `main/master` yang mengubah `backend/**`**. Karena itu:
1. Seluruh pekerjaan di branch **`mobile-app`**; file `mobile/**` tidak memicu deploy production.
2. Perubahan backend (dokumen 03) dikirim sebagai **PR terpisah**, diuji CI, dan **baru di-merge ke `main` setelah Anda setujui**. Sebelum itu production tidak berubah.
3. Semua endpoint baru bersifat additive; rollback = revert PR.

---

## 9. Rencana Tahap Berikutnya

| Tahap | Keluaran |
|---|---|
| 3 UI/UX | Tema, komponen bersama, seluruh layar dengan data contoh, splash, ikon; CI hijau (analyze+test) |
| 4 Integrasi backend | ApiClient, sesi/token, repository nyata, patch backend (PR terpisah) + tes |
| 5 Fitur | Beli/QRIS, deposit, server, riwayat, tiket/chat, profil, hapus akun, notifikasi in-app |
| 6 Testing | Unit/widget/integrasi, laporan `TEST-REPORT.md`, perbaikan |
| 7 Release | Workflow release, APK + AAB dari CI, verifikasi, `INSTALL.md`, `API.md`, `PLAYSTORE.md` |

## 10. Yang Saya Butuhkan dari Anda Sebelum Tahap 3

1. Nama repository GitHub & konfirmasi memakai branch `mobile-app` (tidak push ke `main` sebelum disetujui).
2. Status Turnstile production (hasil `curl` di atas atau tangkapan layar Admin › Keamanan).
3. Aset brand: file logo CiaaTopUp (PNG/SVG) untuk ikon dan splash.
4. Keputusan kebijakan hapus akun (dokumen 03, bagian 4): masa tenggang, perlakuan saldo & server aktif.
5. Persetujuan rancangan ini (atau revisi).
