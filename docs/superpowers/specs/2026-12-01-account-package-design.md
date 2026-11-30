# Desain: Paket Akun (profil, kata sandi, kode email, SMTP Gmail)

Tanggal: 1 Desember 2026 · Status: pendekatan disetujui product owner, menunggu persetujuan dokumen. Rencana saja, belum dieksekusi.

## Maksud
Asqa (pasangan) belum bisa ikut memakai Bekara dengan aman karena urusan akun belum lengkap dan sebagian rusak:
- Tidak ada halaman profil. Nama tidak bisa diubah setelah daftar.
- Tidak ada fitur ganti kata sandi.
- "Lupa kata sandi" rusak: link di email menuju `site_url` production, yaitu `http://localhost:3000`.
- Konfirmasi email saat daftar juga berakhir di `localhost`.
- Email bawaan Supabase hanya terkirim ke anggota tim organisasi Supabase, maksimal 2 email per jam. Email untuk Asqa akan ditolak dengan `email_address_not_authorized`.

Product owner menilai paket ini krusial dan memilih mengerjakannya **sebelum** offline-first.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan**
  - Halaman Profil di Pengaturan: nama bisa diubah, email ditampilkan, ditambah keluarga dan peran.
  - Ganti kata sandi dari dalam aplikasi.
  - Lupa kata sandi lewat **kode 8 digit** di email, tanpa link.
  - Konfirmasi email saat daftar **tetap ada**, juga lewat kode 8 digit.
  - Email terkirim ke alamat siapa pun lewat SMTP Gmail.
- **Non-tujuan**
  - Ganti email (butuh konfirmasi di email lama dan baru; ditunda).
  - Foto profil.
  - Login Google atau Apple.
  - Hapus akun dari aplikasi.
  - Deep link.
- **Anti-tujuan**
  - App password Gmail tersimpan di repo, di `config.toml` yang di-commit, atau di percakapan.
  - Pengguna terkunci di luar aplikasi karena kode tidak bisa dikirim ulang.
  - Pesan galat yang tidak jelas. Saat ini semua galat auth tampil sebagai "periksa koneksi".
  - Konfigurasi Auth production berubah tanpa persetujuan product owner.

## Pendekatan
1. **Kode OTP bawaan Supabase + SMTP Gmail (dipilih).** Template email "Confirm signup" dan "Reset password" menampilkan `{{ .Token }}`. Aplikasi memakai `verifyOTP(type: signup / recovery)` lalu `updateUser(password)`. Kodenya tetap bisa dipakai walaupun email dibuka di laptop.
2. Link yang membuka aplikasi (deep link, PKCE). Ditolak: gagal kalau email dibuka di perangkat lain, dan butuh pengaturan intent-filter Android serta redirect URL.
3. Email kustom lewat Send Email hook / Edge Function. Ditolak: terlalu berat untuk dua pengguna, dan tetap butuh penyedia email.

## Keputusan product owner
- Paket akun dikerjakan sebelum offline-first.
- SMTP memakai **Gmail**.
- Konfirmasi email saat daftar **tetap ada**, dengan kode.
- Profil berada di tab Pengaturan, sesuai susunan tab baru di mockup (`docs/mockup/index.html`, rute `#/profile`).
- Untuk saat ini hanya perencanaan.
- **Awal periode keluarga bisa diubah oleh kedua anggota** (Randy dan Asqa), dari halaman Profil → Keluarga. Saat ini tanggal itu hanya bisa dipilih sekali saat keluarga dibuat. Periode pribadi tetap diatur masing-masing.

## Kondisi sekarang (dicek 1 Des 2026)
- `npx supabase config diff`: remote `site_url = http://localhost:3000`, `additional_redirect_urls = []`, `auth.email.enable_confirmations = true`, `otp_length = 8`, `max_frequency = 1m0s` (jeda minimal antar email ke alamat yang sama).
- Nama tersimpan di `public.profiles.display_name`. Tabel ini diisi trigger dari `raw_user_meta_data.display_name` saat daftar. RLS `profiles_self_update` mengizinkan pengguna mengubah barisnya sendiri. `get_my_context()` mengembalikan `displayName`.
- `AuthService.signUp` mengembalikan `true` bila belum ada session (perlu konfirmasi). `AuthPage` lalu hanya menampilkan "Periksa email untuk konfirmasi akun."
- `AuthService.resetPassword` memanggil `resetPasswordForEmail` tanpa layar lanjutan.

## Desain

### Server: ubah awal periode keluarga
- `set_household_period_start_day(requested_day integer) returns jsonb`: hanya untuk anggota `ACTIVE` household pemanggil, tanggal 1–31.
- **Aturan berlaku** *(usulan asisten, bisa diubah product owner)*:
  - Periode keluarga yang sedang berjalan tidak diubah.
  - Periode keluarga yang **belum dimulai** (`start_date > current_date`) dihapus lalu dibuat ulang dengan tanggal baru.
  - Periode pertama setelah periode berjalan dimulai sehari setelah periode berjalan berakhir, dan berakhir sehari sebelum tanggal mulai baru berikutnya. Periode transisi ini bisa lebih pendek atau lebih panjang dari sebulan.
  - **Budget tidak boleh hilang.** Budget yang menempel pada periode yang dihapus dipindahkan ke periode baru yang mencakup tanggal mulai periode lama.
- Masalah yang sama sudah ada di `set_my_period_start_day` (periode pribadi masa depan dengan tanggal lama tetap tersisa). Fungsi itu diperbaiki dengan aturan yang sama.
- pgTAP:
  - Pasangan (bukan pemilik) boleh mengubah.
  - Bukan anggota ditolak.
  - Periode berjalan tetap.
  - Periode masa depan dibuat ulang tanpa tumpang tindih atau celah tanggal.
  - Budget pindah.
  - `audit_logs` tercatat.

### Supabase (konfigurasi, butuh persetujuan product owner saat dijalankan)
- **SMTP Gmail.** Product owner menyiapkan akun Gmail pengirim dengan verifikasi 2 langkah dan membuat *app password*. Product owner sendiri yang mengisi dashboard Supabase → Authentication → SMTP Settings:
  - host `smtp.gmail.com`, port `465` (SSL) atau `587` (STARTTLS);
  - user = alamat Gmail, password = app password;
  - sender name `Bekara`, sender email = alamat Gmail itu.

  Password tidak pernah melewati asisten atau repo.
- **Batas pengiriman:** halaman Rate Limits setelah custom SMTP aktif. Batas awal 30 email/jam sudah cukup dan tidak diubah. Gmail sendiri membatasi sekitar 500 email/hari.
- **Template email** (bahasa Indonesia, tanpa link, isi utamanya kode `{{ .Token }}`):
  - *Confirm signup*: "Kode konfirmasi Bekara: {{ .Token }}. Masukkan kode ini di aplikasi. Berlaku 1 jam."
  - *Reset password*: "Kode reset kata sandi Bekara: {{ .Token }}. Abaikan kalau kamu tidak memintanya."
  - Template disimpan di repo (`supabase/templates/confirmation.html`, `recovery.html`) sebagai sumber teks. Kredensial SMTP **tidak** masuk repo.
- **Cara menerapkan ke production** *(keputusan builder-check)*:
  - **Jangan memakai `npx supabase config push`.** Bagian `[auth]` di `config.toml` lokal berbeda dari production di beberapa setelan: `enable_confirmations` false vs true, `otp_length` 6 vs 8, `max_frequency` 1s vs 1m, `rate_limit.email_sent` 2 vs 30. Push penuh akan mematikan konfirmasi dan mengubah setelan lain di production.
  - Hanya field yang dibutuhkan yang diubah: template confirmation/recovery (subjek + isi), `site_url`, dan `otp_expiry`. Caranya lewat Management API (`PATCH /v1/projects/{ref}/config/auth` dengan field itu saja, memakai token login CLI) atau lewat dashboard.
  - Sebelum dan sesudah perubahan, jalankan `npx supabase config diff` dan tunjukkan hasilnya ke product owner.
  - Stack lokal **tetap tanpa konfirmasi email**, supaya `tool/seed_local_demo.mjs` dan `tool/two_account_smoke.mjs` tetap jalan. Layar kode diuji dengan widget test memakai `AuthService` palsu, dan secara manual di production.
- **`site_url`:** diganti ke URL publik yang tidak menyesatkan. Pilihan builder, misalnya URL project Supabase itu sendiri. Link tidak dipakai lagi; ini hanya supaya link lama tidak berujung `localhost`.
- **Masa berlaku kode:** `auth.email.otp_expiry` 3600 detik (1 jam). Panjang kode tetap 8.

### Aplikasi
- **Halaman Profil** (Pengaturan → kartu profil teratas; sebelum susunan tab baru dibuat, kartu ini ditaruh di tab Lainnya):
  - Bagian atas: inisial, nama, email, keluarga · peran.
  - **Nama:** lembar "Ubah nama", 2–80 karakter, disimpan lewat RPC baru `update_my_profile(display_name)` yang memvalidasi panjang. Setelah tersimpan, `get_my_context` dimuat ulang sehingga sapaan Beranda ikut berubah.
  - **Email:** hanya ditampilkan.
    - **Awal periode keluarga** (bagian Keluarga): baris "Awal periode keluarga · tanggal 25", yang **bisa diubah oleh kedua anggota aktif**, bukan hanya pemilik (keputusan product owner).
    - Membuka lembar pilihan tanggal 1–31, dengan penjelasan: "Berlaku mulai periode berikutnya. Periode yang sedang berjalan tetap sampai tanggal akhirnya." Di bawahnya tampil "Terakhir diubah oleh <nama>, <tanggal>".
    - Disimpan lewat RPC baru `set_household_period_start_day(requested_day)`, yang mengubah `households.reporting_start_day` dan mencatat `audit_logs`.
  - **Ganti kata sandi:** isi kata sandi saat ini, kata sandi baru (minimal 8, sama dengan aturan daftar), dan ulangi. Prosesnya:
    1. Verifikasi kata sandi lama dengan `signInWithPassword` (email sendiri).
    2. Lalu `updateUser(password: baru)`.
    3. Pesan galat: "Kata sandi saat ini salah", "Kata sandi minimal 8 karakter", "Ulangi kata sandi baru belum sama", "Kata sandi baru harus berbeda".
    4. Setelah berhasil, pengguna tetap masuk.
- **Daftar → konfirmasi kode:**
  1. Setelah `signUp` tanpa session, buka layar **"Masukkan kode"**: email ditampilkan, ada 8 kotak/field angka, tombol **Konfirmasi**, dan **Kirim ulang kode** (`auth.resend(type: signup)`) yang nonaktif selama 60 detik dengan hitung mundur.
  2. `verifyOTP(type: signup)` yang berhasil langsung membuat session, lalu pengguna lanjut ke onboarding household.
  3. Kalau pengguna masuk dengan akun yang belum dikonfirmasi (galat `email_not_confirmed`), layar ini juga dibuka dan kode dikirim ulang.
- **Lupa kata sandi → kode → kata sandi baru:**
  1. "Lupa kata sandi?" membuka layar dengan field email, yang terisi dari form masuk.
  2. **Kirim kode** memanggil `resetPasswordForEmail`.
  3. Layar kode yang sama, dengan **Kirim ulang**. `verifyOTP(type: recovery)` memberi session sementara.
  4. Layar **"Kata sandi baru"**: baru + ulangi, lalu `updateUser`, lalu masuk ke aplikasi.
  5. Kalau pengguna keluar dari layar ini tanpa menyimpan, session pemulihan di-`signOut` supaya tidak masuk tanpa kata sandi baru.
- **Pesan galat auth yang jelas** (pemetaan kode galat Supabase):

  | Kode galat | Pesan |
  |---|---|
  | `invalid_credentials` | "Email atau kata sandi salah" |
  | `email_not_confirmed` | buka layar kode |
  | `otp_expired` | "Kode salah atau sudah kedaluwarsa. Periksa lagi atau kirim ulang kode." *(keputusan builder-check: Supabase memakai kode galat yang sama untuk kode salah dan kode kedaluwarsa)* |
  | `over_email_send_rate_limit` | "Terlalu sering meminta kode, coba lagi beberapa menit lagi" |
  | `email_address_not_authorized` | "Pengiriman email belum diaktifkan, hubungi pemilik aplikasi" |
  | `weak_password` | "Kata sandi terlalu lemah" |
  | galat jaringan | "Tidak ada koneksi" |

  Hanya galat jaringan yang memakai pesan koneksi.

### Pengujian
- **Unit/widget:**
  - Pemetaan galat.
  - Validasi form nama dan kata sandi.
  - Layar kode: tombol kirim ulang terkunci 60 detik, dan input hanya angka 8 digit.
  - Alur lupa kata sandi dengan `AuthService` palsu: email → kode → kata sandi baru → masuk.
  - Keluar dari layar kata sandi baru memanggil `signOut`.
  - Ganti kata sandi dengan kata sandi lama yang salah tidak memanggil `updateUser`.
- **pgTAP:**
  - `update_my_profile` menolak nama < 2 atau > 80 karakter.
  - Hanya mengubah baris pemanggil.
  - `anon` tidak bisa memanggil.
- **Manual di production** setelah SMTP aktif:
  - Daftar dengan email non-anggota tim (Asqa) → kode diterima → konfirmasi berhasil.
  - Lupa kata sandi → kode → masuk dengan kata sandi baru.
  - Ganti kata sandi → keluar → masuk dengan kata sandi baru.

### Rilis
- Urutan:
  1. Migration `update_my_profile` (kompatibel mundur).
  2. Template, `site_url`, dan `otp_expiry` lewat PATCH terarah (lihat "Cara menerapkan ke production"), dengan `config diff` sebelum dan sesudahnya ditinjau product owner.
  3. SMTP diisi product owner di dashboard.
  4. Rilis APK lewat `tool/release.mjs`.
- APK lama (0.1.0) tetap bisa masuk. Hanya alur kode yang membutuhkan APK baru.

## Yang diserahkan ke builder
- Nilai `site_url` pengganti.
- Bentuk persis input kode (satu field 8 digit atau 8 kotak).
- Port SMTP 465 atau 587 (keduanya jalan dengan Gmail).
- Cara agar gerbang login tidak langsung masuk ke aplikasi begitu kode reset terverifikasi (session pemulihan aktif) sebelum kata sandi baru disimpan. Ini termasuk membersihkan session pemulihan yang tertinggal kalau aplikasi ditutup paksa.
- Kirim ulang kode reset dilakukan dengan memanggil `resetPasswordForEmail` lagi.
