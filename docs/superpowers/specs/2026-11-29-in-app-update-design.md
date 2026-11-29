# Desain singkat: Update Aplikasi dari Dalam App — Bekara

Tanggal: 29 November 2026 · Status: disetujui product owner

## Maksud
Bekara masih tahap pengembangan (versi 0.x) dan dipasang lewat APK manual. Product owner sering menambah dan mencoba fitur, dan ingin versi baru sampai ke HP-nya dan HP pasangan tanpa mengirim APK secara manual. App mengecek versi terbaru di Supabase, lalu menawarkan unduh dan instal.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan:** app tahu ada versi baru, mengunduh APK, dan membuka installer Android. Versi yang terlalu lama bisa diwajibkan update. Rilis cukup satu perintah dari laptop.
- **Non-tujuan:** Play Store, code push (Shorebird), iOS, riwayat rilis di database, rilis bertahap atau beta channel.
- **Anti-tujuan:** update gagal karena tanda tangan APK beda (memaksa uninstall dan data lokal hilang); app lama rusak sinkronnya tanpa diberi tahu; script rilis menyimpan secret di repo.

## Pendekatan
1. **`latest.json` + APK di Supabase Storage (dipilih).** Tanpa perubahan schema, RLS, atau pgTAP. Cukup untuk dua pengguna.
2. Tabel `app_releases`. Ditolak: perlu migration production dan test, padahal riwayat rilis belum dibutuhkan.
3. GitHub Releases atau Firebase App Distribution. Ditolak: butuh repo publik/token, atau menambah layanan baru.

## Keputusan product owner
- Buat **keystore release** sekarang. HP product owner uninstall dan instal ulang satu kali (pastikan semua transaksi sudah tersinkron dulu). Asqa belum memasang, jadi tidak terdampak.
- Versi pindah ke skema **0.x**, mulai `0.1.0+2`. Angka build (`versionCode`) selalu naik.
- Pendekatan 1.

## Desain
- **Signing:** `keytool` membuat `bekara-release.jks` di `D:\Project\Bekara-backups\keystore\` (di luar repo). `android/key.properties` (masuk `.gitignore`) menunjuk ke file itu. `build.gradle.kts` memakai signing release bila `key.properties` ada; tanpa file itu build release gagal dengan pesan jelas (tidak diam-diam kembali ke kunci debug). Product owner menyimpan password di tempat aman dan menyalin `.jks` ke cloud/flashdisk.
- **Storage:** bucket publik `app-releases`, dibuat satu kali (dashboard atau CLI, tanpa migration). Isinya `latest.json` dan `bekara-<versi>.apk`. Isi `latest.json`: `version`, `build`, `min_build`, `apk` (nama file), `notes`, `released_at`.
- **Di app** (`lib/features/app_update/`):
  - `package_info_plus` untuk membaca build terpasang. `latest.json` diambil lewat URL publik Storage, berbasis `SUPABASE_URL` yang sudah ada.
  - Dicek saat app dibuka, tanpa mengganggu kalau offline atau gagal (diam saja, dicatat di log).
  - `build` lebih baru dari yang terpasang: dialog berisi versi dan catatan, dengan tombol **Perbarui** dan **Nanti**. "Nanti" berlaku sampai app dibuka lagi.
  - Build terpasang di bawah `min_build`: layar penuh **wajib update**, app tidak bisa dipakai.
  - Unduh dan instal memakai `ota_update` (progres unduhan ditampilkan). Manifest Android ditambah izin `REQUEST_INSTALL_PACKAGES`. Kalau izin "instal aplikasi tidak dikenal" belum diberikan, Android menanyakannya.
  - Halaman Pengaturan/Lainnya menampilkan versi terpasang dan tombol **Cek pembaruan**.
- **Script rilis** `tool/release.mjs` (Node):
  1. Membaca versi dari `pubspec.yaml`.
  2. Menjalankan `flutter build apk --release` dengan config dart-define production.
  3. Mengunggah APK lalu `latest.json` (APK dulu, supaya JSON tidak menunjuk ke file yang belum ada).
  4. Opsi `--min-build <n>` untuk mewajibkan update dan `--notes "<teks>"`.
  - Unggahan memakai `npx supabase storage cp --linked --experimental`, jadi tidak perlu service-role key di file.
- **Aturan migration ke depan:** perubahan schema harus kompatibel dengan app versi sebelumnya. Kalau tidak bisa, rilis APK dengan `--min-build` **sebelum** migration dijalankan di production. Dicatat di `docs/collaboration-and-testing-workflow.md`.

## Diserahkan ke builder
Teks dialog dan layar (bahasa Indonesia), letak tombol di Pengaturan atau Lainnya, nama file config production untuk dart-define, struktur kode fitur, dan cara bucket dibuat (dashboard atau CLI). Kalau `storage cp` CLI bermasalah, cari alternatif yang tetap tidak menyimpan secret di repo.

## Verifikasi
`flutter analyze`, `flutter test` (unit test perbandingan versi dan parsing `latest.json`, widget test dialog dan layar wajib update). Uji nyata: instal `0.1.0+2` di HP, rilis `0.1.1+3`, lalu pastikan dialog muncul, unduh berjalan, update terpasang tanpa uninstall, dan data tetap ada.
