# Rilis APK dan Update dari Dalam App

Bekara memeriksa `latest.json` di bucket Supabase Storage `app-releases` (publik) setiap kali dibuka. Kalau ada build yang lebih baru, app menawarkan **Perbarui / Nanti**. Kalau build terpasang di bawah `min_build`, app terkunci di layar **Perlu pembaruan** sampai diperbarui. Pengguna juga bisa memeriksa sendiri lewat **Lainnya → Tentang & pembaruan**.

Desain: [spec](superpowers/specs/2026-11-29-in-app-update-design.md).

## Keystore (wajib dijaga)

- File: `D:\Project\Bekara-backups\keystore\bekara-release.jks`, alias `bekara`. Password dan fingerprint SHA-256 ada di `README.txt` di folder yang sama.
- Repo memakai keystore lewat `android/key.properties` (tidak di-commit; salinannya `key.properties.copy` di folder keystore).
- **Salin folder keystore ke cloud atau flashdisk.** Kalau keystore hilang, APK baru tidak bisa dipasang di atas versi lama: semua pengguna harus uninstall dulu, dan data lokal yang belum tersinkron ikut hilang.
- Tanpa `android/key.properties`, `flutter build apk --release` sengaja gagal (tidak memakai kunci debug).

## Merilis versi baru

1. Naikkan `version` di `pubspec.yaml`, misalnya `0.1.0+2` → `0.2.0+3`. Angka setelah `+` (build) **wajib naik**.
2. Commit semua perubahan (script menolak working tree yang belum bersih).
3. Dari `D:\Project\Bekara` (butuh `config/dev.json` production dan `npx supabase` yang sudah login dan ter-link):

   ```powershell
   node tool/release.mjs --notes "Edit transaksi dan perbaikan kecil"
   ```

   Script ini:
   - memastikan build lebih tinggi dari yang live;
   - build APK release (arm64; tambah `--universal` untuk semua arsitektur);
   - mengunggah `bekara-<versi>-b<build>.apk`, lalu `latest.json` (cache 60 detik);
   - memverifikasi `latest.json` live;
   - menghapus APK lama (menyimpan 3 terbaru; ubah dengan `--keep`).
4. `--dry-run` hanya menampilkan isi `latest.json` tanpa build atau unggah.

## Mewajibkan update (`--min-build`)

Pakai `--min-build <build>` kalau versi lama tidak boleh dipakai lagi, misalnya karena perubahan database yang tidak kompatibel:

```powershell
node tool/release.mjs --notes "Wajib: format data baru" --min-build 5
```

Tanpa `--min-build`, nilai `min_build` yang sedang live dipertahankan.

## Aturan migration (penting)

App versi lama tetap berjalan sampai penggunanya memperbarui. Karena itu:

- Migration harus **kompatibel ke belakang**: tambah kolom nullable atau ber-default, jangan langsung hapus atau ganti nama kolom/RPC yang dipakai app lama.
- Kalau perubahan tidak bisa kompatibel: **rilis APK dengan `--min-build` dulu**, pastikan semua HP sudah update, **baru** jalankan migration di production.

## Membuat bucket (sekali saja)

Dashboard Supabase → Storage → New bucket → nama `app-releases`, centang **Public bucket**. Tanpa migration database.

## Memasang pertama kali di HP baru

Buka `https://<project>.supabase.co/storage/v1/object/public/app-releases/bekara-<versi>-b<build>.apk` di browser HP, unduh, lalu instal (izinkan "instal aplikasi tidak dikenal" untuk browser). Setelah itu update berikutnya berjalan dari dalam app.
