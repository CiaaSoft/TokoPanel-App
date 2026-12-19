# CiaaTopUp — Aplikasi Android (Flutter)

Aplikasi Android **native** untuk Toko Panel CiaaTopUp. Memakai backend FastAPI/MongoDB/Pterodactyl
yang sudah ada (`https://tokopanel.ciaatopup.com/api`). Bukan WebView. Tidak ada secret di aplikasi.

Folder ini berdiri sendiri; website (`frontend/`) dan backend (`backend/`) tidak diubah.

## Status (Tahap 3 dari 7)

| Area | Status |
|---|---|
| Fondasi: tema gelap/terang, komponen bersama, skeleton, empty/error state, router + bottom navigation | ✅ selesai |
| Splash, Login, Daftar, Verifikasi email (OTP), 2FA, Lupa/reset sandi | ✅ terhubung ke backend nyata |
| Beranda (saldo, ringkasan, server, pengumuman), Produk (`/plans`), Daftar & detail server, Riwayat (`/billing`), Notifikasi (pengumuman), Akun (tema, keluar) | ✅ terhubung ke backend nyata (baca saja) |
| Penyimpanan token aman (Android Keystore), ID perangkat, penanganan 401/offline | ✅ |
| CAPTCHA Turnstile | ⏳ Tahap 4 (bila aktif di server, tombol masuk/daftar dinonaktifkan dengan pesan jelas) |
| Refresh token, ganti sandi, ubah profil, hapus akun | ⏳ Tahap 4 (butuh endpoint backend baru, lihat `docs/03-BACKEND-ADDITIONS-SPEC.md`) |
| Checkout & bayar (saldo/QRIS), deposit, voucher, kontrol server, perpanjang, kredensial, tiket/chat | ⏳ Tahap 5 (tombolnya menampilkan layar "belum tersedia", bukan berpura-pura berfungsi) |
| APK/AAB release, penandatanganan | ⏳ Tahap 7 (lewat GitHub Actions) |

Belum ada APK/AAB. Kode ini **belum pernah dikompilasi oleh Flutter** (lingkungan penulisnya tidak memiliki Flutter SDK);
kompilasi pertama terjadi di GitHub Actions. Hasil `flutter analyze` dan `flutter test` di sana adalah bukti yang sah.

## Struktur

```
lib/core/       config, network (Dio), storage (Keystore), error, theme, router, utils
lib/shared/     widget bersama
lib/features/   auth, home, store, servers, history, notifications, account, common
test/           unit, widget, dan tes jaringan (fake adapter)
tool/           bootstrap_android.sh (membuat folder android/ lewat `flutter create`)
docs/           audit, arsitektur, spesifikasi endpoint tambahan
```

## Menjalankan CI

1. Salin folder `mobile/` dan `.github/workflows/mobile-ci.yml` ke akar proyek Toko Panel.
2. Push ke **branch `mobile-app`** (bukan `main`, karena `main` memicu deploy production).
3. Buka tab **Actions → Mobile CI**. Workflow menjalankan: `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.
4. Bila ada error, kirim log langkah yang merah.

## Build lokal (opsional)

Butuh Flutter SDK stabil dan Android SDK.

```bash
cd mobile
./tool/bootstrap_android.sh      # sekali saja, membuat android/
flutter pub get
flutter test
flutter run --dart-define=API_BASE_URL=https://tokopanel.ciaatopup.com
```

`--dart-define=API_BASE_URL=` mengganti alamat server (mis. staging). Nilai ini bukan rahasia.
