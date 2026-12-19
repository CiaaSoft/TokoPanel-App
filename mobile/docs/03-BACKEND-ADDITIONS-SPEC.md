# CiaaTopUp Android — Spesifikasi Penambahan Endpoint Backend

Status: **rancangan, belum ada kode**. Disetujui prinsipnya oleh pemilik proyek (refresh token, permintaan hapus akun,
ganti sandi, ubah profil). Semua bersifat **additive**: tidak ada endpoint, field, atau perilaku website yang diubah.

## 1. Prinsip

1. Memakai ulang mekanisme existing: `get_current_user`, `hash_password`/`verify_password` (bcrypt), `auth_limits`/`rate_hit`,
   `log_activity`, `SESSION_SECRET`, `now()`, `clean()`. **`get_current_user` dan `require_admin` tidak diubah.**
2. Respons dan format error sama seperti yang ada: `HTTPException(status, "pesan Indonesia")`.
3. Semua kode baru ditaruh di blok terpisah (modul `backend/mobile_api.py` yang di-`include_router` di `server.py` dengan satu baris), supaya diff kecil dan mudah di-revert.
4. Dikirim sebagai **PR terpisah** dengan tes; tidak di-merge ke `main` (yang memicu auto-deploy `deploy.yml`) tanpa persetujuan Anda.
5. Tidak ada koleksi/DB baru yang terpisah: hanya koleksi tambahan di MongoDB yang sama (`mobile_sessions`, `account_deletion_requests`).

## 2. Ringkasan Endpoint

| ID | Endpoint | Auth | Tujuan |
|---|---|---|---|
| E2 | header opt-in `X-Client: mobile` pada endpoint login existing | – | Token ikut di body untuk klien mobile |
| E1 | `POST /api/auth/refresh` | refresh token | Rotasi sesi |
| E1b | `POST /api/auth/mobile/logout` | refresh token | Cabut sesi di server |
| E4a | `PUT /api/profile` | access | Ubah nama |
| E4b | `POST /api/profile/password` | access | Ganti sandi |
| E3a | `POST /api/profile/account/delete-request` | access | Ajukan penghapusan akun |
| E3b | `POST /api/profile/account/delete-cancel` | access | Batalkan pengajuan |

## 3. Sesi Mobile (E1, E1b, E2)

### 3.1 Header opt-in `X-Client: mobile` (E2)
Lima titik yang saat ini memanggil `set_auth_cookies(...)` (register tanpa verifikasi, verify-otp, reset-password, login, login/verify-2fa) memanggil helper baru
`issue_session(request, response, uid, email)`:
- Selalu mengatur cookie seperti sekarang (perilaku web identik).
- **Jika** `X-Client: mobile` ada: menambah ke body `"tokens": {"access_token", "refresh_token", "token_type": "Bearer", "expires_in": 1800}`.
Tanpa header itu, body respons **persis sama** dengan sekarang.

### 3.2 Token
| | Access | Refresh |
|---|---|---|
| JWT | `type: "access"`, `exp` 30 menit (jenis sama → diterima `get_current_user`) | `type: "mobile_refresh"`, `jti` acak, `exp` 30 hari |
| Penyimpanan server | – (stateless, seperti sekarang) | `mobile_sessions`: `{user_id, family_id, jti_hash(sha256), device_id, created_at, expires_at, revoked, rotated_at, last_ip}` |

Refresh cookie web (`type: "refresh"`) **tidak** diterima endpoint ini, dan sebaliknya.

### 3.3 `POST /api/auth/refresh`
Request: `{"refresh_token": "<jwt>"}` + header `X-Device-Id`.
Langkah server:
1. Decode & cek `type == "mobile_refresh"`, tanda tangan, `exp` → jika gagal 401 "Sesi berakhir, masuk lagi".
2. Cari sesi dari `sha256(jti)`; tidak ada atau `revoked` → 401.
3. **Deteksi pemakaian ulang**: jika sesi sudah dirotasi (`rotated_at` terisi) tetapi token yang sama dipakai lagi → cabut **seluruh `family_id`** → 401.
4. User harus ada & tidak `suspended` (403 "Akun ditangguhkan" bila suspended); device_id harus sama dengan yang tercatat (beda → 401, cabut family).
5. Tandai sesi lama `rotated_at`, buat sesi baru di family yang sama, kembalikan `{"tokens": {...}}`.
6. Rate limit: `auth_limits(request, "refresh", email, 60, 120)` per jam.
Respons kegagalan tidak membedakan alasan (hindari enumerasi).

### 3.4 `POST /api/auth/mobile/logout`
Request `{"refresh_token": ...}`; mencabut seluruh family. Selalu `{"ok": true}` (idempoten, tidak membocorkan validitas token).
Endpoint `/auth/logout` web tidak diubah.

### 3.5 Batasan yang diterima
Access token bersifat stateless; setelah logout/ganti sandi ia masih berlaku sampai ≤30 menit (web saat ini 12 jam, jadi tetap lebih ketat).
Pencabutan instan memerlukan perubahan `get_current_user` (cek `pwd_changed_at`), **tidak dilakukan** karena menyentuh jalur autentikasi inti; bisa diusulkan terpisah.

### 3.6 Indeks
`mobile_sessions`: unik `jti_hash`; indeks `user_id`, `family_id`; TTL pada `expires_at`.
Dibuat lewat `create_index` di blok startup yang sama dengan indeks existing (idempoten, aman).

## 4. Profil & Akun

### 4.1 `PUT /api/profile` (E4a)
`{"name": "..."}` — 2–60 karakter, di-trim, tanpa karakter kontrol. Hanya field `name` (email tidak bisa diubah di sini). Mengembalikan `clean(user)`. `log_activity("profile.update")`.
Tidak memengaruhi nama server panel yang sudah ada.

### 4.2 `POST /api/profile/password` (E4b)
`{"current_password", "new_password"}`
- `new_password` 8–72 karakter (batas bcrypt 72 byte), tidak boleh sama dengan sandi lama.
- Memverifikasi sandi lama dengan `verify_password`; salah → 400 "Kata sandi saat ini salah" **dan dihitung** ke `login_attempts` (5 salah/15 menit → 429), agar endpoint ini tidak jadi jalur brute-force dengan token curian.
- `auth_limits(request, "chgpwd", email, 10, 30)`.
- Update `password_hash` + `password_changed_at`; **cabut semua `mobile_sessions` user** (perangkat lain keluar); cookie web lama tetap berlaku sampai kedaluwarsa (batasan 3.5).
- Respons: sesi baru untuk perangkat ini (jika `X-Client: mobile`) agar user tidak terlempar. `log_activity("password.change")`; email pemberitahuan lewat `send_smtp_mail/resend_send_mail` yang sudah ada (gagal kirim tidak menggagalkan aksi).

### 4.3 Penghapusan akun (E3) — kebijakan untuk keputusan Anda
Tujuan: memenuhi syarat Google Play (hapus akun di dalam app) **tanpa** penghapusan otomatis yang berisiko menghapus server berbayar secara tidak sengaja.

**Alur yang dirancang (permintaan + masa tenggang + proses oleh admin):**
1. `POST /api/profile/account/delete-request` `{"password": "...", "confirm": "HAPUS"}`
   - Verifikasi sandi (rate-limit seperti 4.2). Admin tidak bisa mengajukan (400).
   - Mengisi pada dokumen user: `deletion_requested_at`, `deletion_scheduled_for` (= sekarang + **7 hari**, dapat diubah) dan membuat dokumen di `account_deletion_requests` (`user_id, email, requested_at, scheduled_for, status: "pending", snapshot: {saldo, jumlah server aktif}`).
   - Respons memuat peringatan yang ditampilkan app: saldo (jika ada) hangus, server aktif ikut dihapus, riwayat transaksi disimpan untuk pembukuan.
   - Notifikasi ke admin lewat jalur yang sudah ada (`enqueue_wa("admin_alert", …)` dan/atau Telegram), memakai pola `notify_ticket`.
   - Sesi login tidak dicabut saat mengajukan, supaya user masih bisa membatalkan dari app.
2. `POST /api/profile/account/delete-cancel` — membersihkan field di atas dan menutup dokumen permintaan (`status: "cancelled"`). Juga terjadi otomatis bila user login dan menekan "Batalkan" di app.
3. **Pemrosesan**: setelah `scheduled_for`, admin melihat daftar permintaan dan menghapus lewat endpoint admin existing `DELETE /api/admin/users/{id}`, yang sudah menghapus server Pterodactyl (cascade) dan tidak menghapus transaksi/tiket lama (cocok untuk audit). **Tidak ada penghapusan otomatis** pada fase ini.
   - Perlu tampilan/daftar permintaan untuk admin: cukup filter `GET /api/admin/users` (field `deletion_requested_at`) atau satu endpoint admin read-only kecil `GET /api/admin/account-deletions` (usulan, ikut PR yang sama). Tidak ada perubahan UI admin website kecuali Anda minta.
4. Status terlihat di `GET /auth/me` karena `clean(user)` sudah mengembalikan seluruh field user — **tidak perlu endpoint status**.

**Keputusan yang saya butuhkan:** (a) masa tenggang 7 hari OK? (b) saldo tersisa: hangus atau harus dihabiskan dulu? (c) user dengan server aktif boleh mengajukan, atau harus menunggu server habis? Default rancangan: boleh, dengan peringatan jelas.

**Catatan Play Store:** selain opsi di dalam app, Play Console meminta **URL publik** yang menjelaskan cara menghapus akun dan data. URL ini belum ada di website. Halaman statis sederhana (mis. `/hapus-akun`) perlu ditambahkan ke frontend — itu menyentuh website, jadi **tidak saya kerjakan tanpa izin Anda**; alternatifnya memakai halaman di GitHub Pages/domain lain.

## 5. Tes Backend (pytest, di `backend/tests/`)
- E2: tanpa header → body identik dengan sebelumnya (snapshot); dengan header → ada `tokens`.
- Refresh: sukses & rotasi; token lama dipakai ulang → family dicabut; device beda; user suspended; token `refresh` web ditolak; token kedaluwarsa; logout mencabut.
- Ganti sandi: sandi lama salah (+penghitung), sandi baru lemah/sama, sesi lain dicabut, login ulang dengan sandi baru.
- Profil: validasi nama, tidak bisa ubah field lain (mass-assignment).
- Hapus akun: butuh sandi, admin ditolak, idempotensi, cancel, field muncul di `/auth/me`.
- Regresi: seluruh `backend/tests/test_*.py` yang ada tetap lulus.

## 6. Rollout & Rollback
1. PR `backend/mobile_api.py` + tes → CI hijau (service MongoDB) → review Anda.
2. Merge hanya atas persetujuan → `deploy.yml` mendeploy (satu-satunya titik production berubah).
3. Verifikasi pasca-deploy (read-only): `GET /api/version`, `POST /auth/login` tanpa header X-Client masih sama.
4. Rollback: revert PR; app jatuh ke fallback `Set-Cookie` untuk login, tetapi refresh/ganti sandi/hapus akun tidak tersedia sampai backend kembali.
5. Env baru: tidak ada. Memakai `SESSION_SECRET` yang sudah ada.

## 7. Usulan Opsional (di luar persetujuan saat ini, **tidak akan dikerjakan tanpa izin**)
- `GET /api/public/mobile-config` (versi minimum app, mode maintenance) untuk update paksa.
- `POST /api/devices` untuk token FCM (E5, ditunda sesuai keputusan Anda).
- Cek `password_changed_at` di `get_current_user` untuk pencabutan access token seketika.
- Endpoint paginasi riwayat.
