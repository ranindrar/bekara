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

## Konfigurasi Auth production (paket akun)

Email daftar dan lupa kata sandi berisi **kode 8 digit**, bukan link. Teks email ada di repo (`supabase/templates/confirmation.html`, `recovery.html`). Desain: [spec](superpowers/specs/2026-12-01-account-package-design.md).

**Jangan pakai `npx supabase config push`.** Bagian `[auth]` di `supabase/config.toml` sengaja berbeda dari production (lokal: konfirmasi email mati, OTP 6 digit, batas email 2/jam). Push penuh akan mematikan konfirmasi email di production.

Yang diubah hanya: subjek + isi template *Confirm signup* dan *Reset password*, `site_url` (jadi `https://<ref>.supabase.co`, supaya link lama tidak berujung `localhost`), dan masa berlaku kode (`mailer_otp_exp` = 3600 detik). Panjang kode tetap 8.

1. Lihat kondisi sekarang dan simpan hasilnya:

   ```powershell
   npx supabase config diff
   ```

2. Lihat body yang akan dikirim (default, tanpa jaringan):

   ```powershell
   node tool/apply_auth_config.mjs
   ```

   Project ref dibaca dari `supabase/.temp/project-ref` (hasil `npx supabase link`), atau pakai `--project-ref <ref>`.

3. Setelah product owner setuju, terapkan:

   ```powershell
   $env:SUPABASE_ACCESS_TOKEN = "<token dari Dashboard → Account → Access Tokens>"
   node tool/apply_auth_config.mjs --apply
   Remove-Item Env:SUPABASE_ACCESS_TOKEN
   ```

   Script mengirim `PATCH /v1/projects/<ref>/config/auth` dengan enam field itu saja, lalu memeriksa nilainya. Tanpa env var, script mencoba `~/.supabase/access-token`. Token tidak pernah disimpan di repo.

4. Jalankan `npx supabase config diff` lagi dan tunjukkan perbedaannya ke product owner.

### SMTP Gmail (diisi product owner sendiri)

Dashboard Supabase → Authentication → SMTP Settings → Enable custom SMTP:

- Host `smtp.gmail.com`, port `465` (atau `587`).
- Username = alamat Gmail pengirim, password = **app password** Gmail (butuh verifikasi 2 langkah). App password tidak boleh masuk repo, `config.toml`, atau percakapan.
- Sender name `Bekara`, sender email = alamat Gmail itu.
- Rate limit email bawaan setelah SMTP aktif (30/jam) sudah cukup; Gmail sendiri membatasi sekitar 500 email/hari.

### Urutan rilis paket akun

1. Migration `202612010001_account_profile.sql` dan `202612010002_household_period_start_day.sql` (kompatibel mundur; backup dulu, lalu `npx supabase db push`).
2. Konfigurasi Auth di atas (`config diff` sebelum dan sesudah).
3. SMTP Gmail.
4. Rilis APK (`node tool/release.mjs --notes "Profil, ganti kata sandi, kode email"`).
5. Uji manual: daftar akun baru dengan email non-anggota tim → kode diterima → masuk; lupa kata sandi → kode → kata sandi baru; ganti kata sandi → keluar → masuk dengan kata sandi baru.

APK lama (0.1.0) tetap bisa masuk. Hanya alur kode yang butuh APK baru.
