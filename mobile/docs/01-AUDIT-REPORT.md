# CiaaTopUp Android — Tahap 1: Laporan Audit Source Code

Sumber: `TokoPanel-main.zip` (181 file, ±3,5 MB). Audit dilakukan dengan membaca kode langsung
(`backend/server.py` 10.322 baris, `pterodactyl.py`, `integrations.py`, `plans.py`, seluruh frontend React).
Tidak ada file existing yang diubah.

---

## 1. Ringkasan Eksekutif

| Hal | Temuan |
|---|---|
| Backend | FastAPI monolit (`server.py`), Motor/MongoDB, ±270 route (±100 untuk pelanggan, sisanya admin) |
| Auth | JWT HS256 (access 12 jam, refresh 7 hari) **hanya dikirim lewat cookie HttpOnly**; header `Authorization: Bearer` sudah diterima backend |
| Pembayaran | PayGet/GateAway (QRIS) + webhook `X-Secret` + poller server + SSE; pembayaran saldo atomik |
| Server panel | Pterodactyl multi-panel ("VIP 1, 2, …"), kontrol power via client key/Wings |
| Frontend | React (CRA + craco, Tailwind, shadcn/ui), 11 tab dashboard pelanggan |
| Deploy | Docker Compose (VPS) **dan** Vercel (`api/index.py`) — keduanya didukung |
| Kesiapan untuk mobile | **Sekitar 85%**: hampir semua fitur pelanggan sudah punya endpoint. Ada 4 celah yang perlu endpoint tambahan (additive) — lihat bagian 6 |

Kesimpulan: aplikasi Flutter **bisa langsung memakai backend existing** untuk hampir seluruh fitur.
Harga, saldo, dan status pembayaran semuanya ditentukan server, bukan client — sesuai syarat keamanan Anda.

---

## 2. Arsitektur Existing

```
Internet → Nginx host (HTTPS) → 127.0.0.1:3280 → Docker "web" (Nginx + React build)
                                                      ↓ /api
                                              Docker "backend" (FastAPI :8000)
                                                      ↓
                                              Docker "mongo" (MongoDB 7, jaringan internal)
Backend → Pterodactyl API (app key + client key / Wings)
Backend ⇄ PayGet (buat QRIS, cek status, webhook)
Backend → SMTP/Resend, Telegram, WhatsApp bot (outbox)
```

Konfigurasi sensitif (JWT secret, Mongo, Ptero key) hanya di env backend. Kunci PayGet/SMTP/Telegram
disimpan di koleksi `settings` MongoDB. **Tidak ditemukan credential asli di repository** (scan pola
`ptla_/ptlc_`, URI Mongo berpassword, `sk-`, private key: bersih; hanya contoh di `.env.example`).

---

## 3. Autentikasi (kritis untuk mobile)

| Endpoint | Fungsi |
|---|---|
| `POST /api/auth/register` | Daftar; bila verifikasi email aktif → `needs_verification` |
| `POST /api/auth/verify-otp`, `/resend-otp` | OTP email |
| `POST /api/auth/login` | Login; bisa membalas `twofa_required` |
| `POST /api/auth/login/verify-2fa` | Kode 2FA email |
| `POST /api/auth/forgot-password`, `/reset-password` | Reset sandi via kode email |
| `GET /api/auth/me`, `POST /api/auth/logout` | Profil sesi, logout |
| `POST /api/profile/2fa`, `/profile/webhook`, `/auth/api-key` | Pengaturan akun |
| `GET/POST /api/profile/wa`, `/wa/request`, `/wa/verify` | Verifikasi nomor WhatsApp |

Fakta penting:

1. **Token tidak ada di body JSON.** `set_auth_cookies()` hanya mengirim `Set-Cookie` (`access_token`, `refresh_token`; Secure, HttpOnly, SameSite=None).
   `get_current_user` membaca cookie **atau** `Authorization: Bearer`. Aplikasi Flutter dapat membaca header `Set-Cookie` dari respons login lalu menyimpan token di secure storage dan mengirimnya sebagai Bearer — **tanpa mengubah backend**.
2. **Refresh token diterbitkan tetapi tidak ada endpoint `/auth/refresh`.** Akibatnya sesi hanya 12 jam, lalu user harus login ulang. Untuk pengalaman setara DANA/GoPay perlu endpoint refresh tambahan.
3. **Logout hanya menghapus cookie**; tidak ada pencabutan token di server (token curian tetap berlaku sampai kedaluwarsa).
4. **Turnstile CAPTCHA** (`verify_captcha`) dapat diaktifkan admin di Pengaturan > Keamanan. Jika aktif, `register`, `login`, `forgot-password` mewajibkan token captcha. Aplikasi native perlu menampilkan widget Turnstile kecil atau backend perlu jalur khusus mobile.
5. Backend memakai header **`X-Device-Id`** (deteksi multi-akun/abuse). Aplikasi harus mengirim ID perangkat acak yang persisten.
6. **Pembelian & perpanjangan wajib WhatsApp terverifikasi** (`require_verified_wa`, default aktif). Alur verifikasi WA harus ada di app, kalau tidak pembelian akan selalu ditolak 403.
7. Rate-limit login: 5 gagal / 15 menit per IP+email dan per email; limit OTP per jam.
8. CORS hanya relevan untuk browser; aplikasi native tidak terpengaruh.

---

## 4. Pemetaan Fitur Pelanggan → Endpoint

| Fitur yang Anda minta | Endpoint existing | Status |
|---|---|---|
| Splash, login, registrasi, OTP, lupa sandi, 2FA | `/auth/*` (di atas) | ✅ Siap (catatan captcha & refresh) |
| Dashboard / ringkasan | `GET /me/summary` (saldo, tier, jumlah order, total topup/belanja), `GET /announcements` | ✅ |
| Informasi saldo | `GET /auth/me` (`balance`), `GET /transactions`, `GET /billing` | ✅ |
| Daftar produk panel | `GET /plans` (harga, RAM/disk/CPU, hari, kuota sisa, flash sale) | ✅ publik |
| Detail produk | Dari item `/plans` | ✅ |
| Preview harga + kode bonus | `POST /checkout/preview` | ✅ harga dihitung server |
| Beli panel (saldo) | `POST /checkout/balance` | ✅ langsung aktif, mengembalikan kredensial |
| Beli panel (QRIS) | `POST /checkout` → polling `GET /checkout/{ref}`; batal `POST /checkout/{ref}/cancel` | ✅ |
| Deposit saldo | `POST /topups` (min/max diatur admin), `GET /topups`, `GET /topups/{id}/state`, `POST /topups/{id}/cancel` | ✅ |
| Riwayat transaksi | `GET /transactions`, `GET /topups`, `GET /billing` | ✅ |
| Detail & status pesanan | `GET /panel/orders`, `GET /panel/orders/{id}`, `GET /checkout/{ref}` | ✅ |
| Struk/invoice | `GET /topups/{id}/receipt` (JSON), `GET /receipt/{rid}` (publik) | ✅ (invoice HTML sebaiknya dihindari) |
| Informasi server (CPU/RAM/status) | `GET /panel/orders/{id}/resources` | ✅ butuh client key terpasang |
| Kelola server | `POST /panel/orders/{id}/power` (start/stop/restart/kill), `/auto-restart`, `/auto-renew`, `PUT/DELETE /client-key` | ✅ |
| Kredensial login panel | `GET /panel/orders/{id}/credentials` | ✅ |
| Perpanjang | `GET /panel/orders/{id}/renew-quote`, `POST /renew` (saldo), `POST /renew-qris` + `GET /panel/renew-qris/{id}` | ✅ |
| Voucher | `POST /vouchers/redeem` | ✅ |
| Upgrade tier | `GET /public/tiers`, `POST /me/tier/upgrade` | ✅ |
| Referral | `GET /referral` | ✅ |
| Bantuan: tiket | `GET/POST /tickets`, `/tickets/{id}/reply`, `/rating` | ✅ |
| Bantuan: live chat | `/chat/config|mine|start|{id}|message|image|end|rate` | ✅ polling, ada upload gambar |
| Blog & komentar, FAQ, Top Global, Cek masa aktif | `/blog*`, `/public/top-customers`, `/public/masa-aktif*` | ✅ opsional |
| Profil | `GET /auth/me`, `/profile/wa`, `/profile/2fa` | ⚠️ sebagian (lihat bagian 6) |
| Pengaturan akun | 2FA, webhook URL, API key, WA | ⚠️ sebagian |
| **Notifikasi** | Hanya `GET /announcements` (in-app) | ❌ **Tidak ada push** |

Di luar cakupan app pelanggan: seluruh `/api/admin/*` (±130 route, dilindungi `require_admin` di level router), `/api/v1/*` (API reseller berbasis `x-api-key`), dan route sisa produk OTP lama (`/orders`, `/catalog/*`) yang masih dipanggil sebagian UI.

---

## 5. Integritas Transaksi (hasil audit)

Sudah benar — **client tidak bisa memanipulasi nominal**:

- Pembelian hanya menerima `plan_id`; harga diambil dari database (`plan["price"]`), dikurangi flash sale dan kode bonus di `_checkout_quote`.
- Topup divalidasi `min_amount`/`max_amount` dari pengaturan admin; nominal QRIS dibuat server ke PayGet.
- Kredit saldo atomik (`find_one_and_update credited != True`) → aman dari webhook + polling ganda.
- Webhook PayGet diverifikasi header `X-Secret` dan idempoten.
- Pembelian saldo: saldo dipotong setelah server berhasil dibuat; ada cooldown 20 detik anti spam-klik dan retry otomatis ke Pterodactyl.
- Semua query data pelanggan memfilter `user_id` milik user (`find_panel_order_or_404`, `topups`, `checkout_orders`) → tidak bisa membaca data user lain.
- Signal power divalidasi di `pterodactyl.py` (`start|stop|restart|kill`).

---

## 6. Temuan, Risiko, dan Kebutuhan Endpoint Baru

### 6.1 Perlu endpoint tambahan (additive, tidak mengubah kontrak lama) — **butuh persetujuan Anda sebelum dikerjakan**

| # | Kebutuhan | Alasan |
|---|---|---|
| E1 | `POST /api/auth/refresh` (tukar refresh token → access token baru) | Sesi 12 jam terlalu pendek untuk app; refresh token sudah diterbitkan tapi tak ada konsumennya |
| E2 | `POST /api/auth/mobile/login` atau menyertakan token di body untuk klien mobile (opsional) | Alternatif lebih bersih daripada membaca `Set-Cookie` |
| E3 | `DELETE /api/profile/account` (hapus akun) | **Google Play mewajibkan** opsi hapus akun di dalam app bila app menyediakan pendaftaran |
| E4 | `POST /api/profile/password` (ganti sandi) dan `PUT /api/profile` (ubah nama) | Tidak ada endpoint tersebut; halaman Profil/Pengaturan Akun jadi terbatas |
| E5 | `POST /api/devices` (daftar token FCM) + pengirim push | Fitur "Notifikasi" hanya bisa in-app tanpa ini |
| E6 | Jalur CAPTCHA untuk mobile | Jika Turnstile aktif, login app akan gagal tanpa widget atau bypass terkontrol |

### 6.2 Temuan keamanan di backend existing (tidak diubah, dicatat)

| Tingkat | Temuan |
|---|---|
| Sedang | `panel_password` pada koleksi `panel_orders` disimpan **plaintext** (bagian checkout memakai Fernet, bagian ini tidak) dan dikembalikan oleh `/credentials`. App tidak akan menyimpannya di perangkat; ditampilkan sesuai permintaan, idealnya setelah biometrik |
| Sedang | Tidak ada pencabutan sesi saat logout/ganti sandi (lihat bagian 3) |
| Rendah | `clean(user)` mengembalikan seluruh dokumen user selain `password_hash` (termasuk `api_key`, `register_ip`, `register_device`, `wa_number`). App memakai model dengan whitelist field |
| Rendah | `verify_captcha` *fail-open* bila Cloudflare tak terjangkau (disengaja, dilindungi rate limit) |
| Rendah | Sandi minimal hanya 6 karakter pada registrasi (checkout panel 8) |
| Rendah | `GET /receipt/{rid}` publik tanpa login (mengandalkan ID acak) |
| Hygiene | Repository berisi `__pycache__`, `.pytest_cache`, dan 6 workflow GitHub "fix/hotfix" sekali pakai yang memakai SSH ke VPS — sebaiknya dibersihkan. Penamaan campuran (`dapetotp`, KODE OTP) |

### 6.3 Catatan teknis untuk Flutter

- Gunakan **polling `GET /topups/{id}/state` dan `GET /checkout/{ref}` tiap ±3 detik** (ada pembatas ke PayGet), bukan SSE.
- Jangan memakai endpoint invoice HTML (`/…/invoice`); gunakan data JSON dan bangun UI struk native.
- Live chat memakai polling (`/chat/{id}`); upload gambar `multipart`.
- Format tanggal ISO-8601 UTC; `days_left` dihitung server per tanggal WIB.
- Pesan error backend berbahasa Indonesia dan bisa langsung ditampilkan (`detail` string atau array validasi).

---

## 7. Lingkungan Build (status jujur)

Hasil pengecekan di sandbox kerja ini:

| Kebutuhan | Status |
|---|---|
| Flutter SDK / Dart | ❌ tidak terpasang |
| Android SDK / Gradle / `sdkmanager` | ❌ tidak terpasang (hanya JRE, tanpa `javac`) |
| Akses unduh ke Google (`storage.googleapis.com`, `dl.google.com`, Maven) | ❌ tidak diizinkan oleh jaringan sandbox |
| Akses ke `tokopanel.ciaatopup.com` | ❌ tidak terjangkau dari sandbox, jadi uji API langsung ke production tidak mungkin dari sini |

**Konsekuensi:** saya bisa menulis seluruh source Flutter, dokumentasi, dan unit/widget test, tetapi
`flutter analyze`, `flutter test`, dan build **APK/AAB tidak bisa dijalankan di sandbox ini**. Sesuai instruksi Anda, saya
tidak akan mengklaim APK/AAB jadi. Dua jalur yang realistis:

1. **Build di komputer Anda** (Flutter 3.x + Android Studio) dengan skrip dan panduan yang saya siapkan.
2. **Build via GitHub Actions** (workflow baru khusus `mobile/`, tidak menyentuh workflow deploy) yang menghasilkan APK + AAB sebagai artifact, dengan keystore disimpan di GitHub Secrets.

---

## 8. Rencana Tahap Berikutnya

- **Tahap 2 (Arsitektur):** Flutter + Riverpod, `dio` + interceptor token, `flutter_secure_storage`, `go_router`, model dengan `freezed/json_serializable`, struktur `mobile/lib/{core,features,shared}`.
- Folder `mobile/` terpisah; website dan backend tidak disentuh.

## 9. Keputusan yang Saya Butuhkan

1. Setujui endpoint tambahan **E1, E3, E4** (dan E5/E6 bila mau push & captcha)? Atau app dibatasi pada endpoint existing saja (sesi 12 jam, tanpa hapus akun/ganti sandi — **hapus akun berisiko ditolak Play Store**)?
2. Apakah **Turnstile CAPTCHA aktif** di production?
3. Jalur build: komputer sendiri atau GitHub Actions?
