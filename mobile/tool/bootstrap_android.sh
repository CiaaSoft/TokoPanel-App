#!/usr/bin/env bash
# Membuat folder android/ (Gradle, manifest, dsb.) untuk proyek ini.
# Jalankan SEKALI dari folder mobile/ pada mesin yang sudah punya Flutter SDK
# (GitHub Actions menjalankan ini otomatis bila android/ belum ada).
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -d android ]; then
  echo "android/ sudah ada, tidak diubah."
  exit 0
fi

flutter create \
  --platforms=android \
  --org com.ciaatopup \
  --project-name ciaatopup \
  --description "Aplikasi Android native CiaaTopUp (Toko Panel)" \
  .

# Build release tidak punya izin INTERNET secara default (hanya debug/profile).
# Tanpa ini aplikasi tidak bisa memanggil API di APK release.
MANIFEST=android/app/src/main/AndroidManifest.xml
if ! grep -q 'android.permission.INTERNET' "$MANIFEST"; then
  sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$MANIFEST"
fi

# 'flutter create' membuat test contoh yang tidak cocok dengan app ini.
rm -f test/widget_test.dart

echo "Selesai. Hardening Android (signing, network config) ditambahkan di Tahap 7."
