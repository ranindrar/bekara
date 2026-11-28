# Desain: Tampilan "Hangat" dengan Tema Warna — Bekara

Tanggal: 28 November 2026 · Status: siap disetujui product owner

## 1. Maksud dan alasan

Product owner menilai tampilan sekarang **terlalu kaku**. Contohnya form "Tambah akun kredit": dialog sempit dengan tumpukan kotak bergaris, label terpotong ("Jatuh tempo…"), tanpa pengelompokan, dan istilah teknis tanpa penjelasan. Tampilan baru harus **lebih menarik dan ringan**. Arahnya mengikuti brand identity Bekara ("Bekal untuk Keluarga"; nilai *Tenang, Bersama, Sederhana*; tone *hangat dan bersahabat*).

Keputusan product owner (melalui mockup visual, `.superpowers/brainstorm/`):

- Gaya visual **B · Hangat**: latar krem, kartu putih membulat, aksen hangat, sapaan personal, tombol aksi cepat, dan form berbentuk lembar dari bawah (bottom sheet) dengan kartu pilihan serta petunjuk singkat.
- **Beberapa tema warna**: Jingga Senja, Hijau Daun, Biru Laut, Merah Berry, dan Malam Hangat (gelap).
- **Tema bawaan: Jingga Senja.**
- Cara membangun: **sistem desain sendiri** (lihat Pendekatan), bukan template GitHub.

## 2. Tujuan, non-tujuan, anti-tujuan

**Tujuan**
- Semua layar memakai satu bahasa visual Hangat yang konsisten.
- Pengguna bisa memilih tema warna dan mode gelap; pilihannya tersimpan di HP itu dan bertahan setelah aplikasi ditutup.
- Form panjang terasa ringan: terkelompok, label tidak terpotong, ada pilihan visual untuk opsi sedikit, dan ada petunjuk untuk istilah sulit.
- Aplikasi tetap ringan: tanpa paket animasi atau UI kit besar.

**Non-tujuan**
- Tidak mengubah logika bisnis, RPC, validasi server, privasi, atau alur data.
- Tidak menambah fitur baru selain pemilihan tema. Angka anggaran di kartu Beranda hanya ditampilkan bila datanya sudah tersedia dari RPC yang ada.
- Tidak mendesain ulang ikon aplikasi dan logo.
- Tidak menyinkronkan tema antar perangkat atau antar anggota household.

**Anti-tujuan** (gagal walaupun "jalan")
- Tampilan terlihat seperti template generik atau tidak konsisten antar layar.
- Ada perilaku yang berubah atau rusak (simpan transaksi, validasi, privasi dompet) akibat restyle.
- Kontras teks buruk di salah satu tema, terutama mode gelap.
- APK membengkak karena aset besar atau banyak paket.

## 3. Batasan

- Flutter 3.44.8 / Dart 3.12.2, Material 3, Riverpod 2, go_router. Ikuti pola proyek.
- UI ada di 9 file presentasi (sekitar 3.900 baris). Terbesar: `finance_home_page.dart` (1.240), `credit_page.dart` (1.191), `cash_flow_page.dart` (872). Ada 24 `showDialog` dan 0 bottom sheet.
- Fungsi `_money` diduplikasi di 3 file.
- Tema saat ini: `lib/app/theme.dart` (seed `#236A62`), dipasang di `lib/app/bekara_app.dart` (`MaterialApp.router`, hanya `theme`).
- Teks UI berbahasa Indonesia; locale `id_ID` sudah diinisialisasi.
- Test widget yang ada (`test/widget_test.dart`) harus tetap lulus. Teks yang dicari test hanya boleh berubah bila test-nya ikut diperbarui.

## 4. Pendekatan (dipilih: 1)

1. **Sistem desain sendiri** — DIPILIH. Token warna per tema, `ThemeData` lengkap, dan komponen yang dipakai ulang, dipasang ke layar yang ada tanpa menyentuh logika. Dependensi tambahan minimal (font dan penyimpanan preferensi). Ringan, kode milik sendiri, bisa bertahap.
2. **Paket tema `flex_color_scheme`.** Multi-tema cepat jadi, tapi menambah paket cukup besar, dan komponen khas Hangat (kartu hero, sheet, sapaan) tetap harus dibuat sendiri. Ditolak karena hematnya kecil.
3. **Template atau UI kit GitHub.** Menulis ulang layar yang sudah tersambung ke data, cenderung berat, dan lisensinya perlu dicek. Ditolak.

## 5. Desain

### 5.1 Token tema

Satu kelas `BekaraPalette` (dibuat sebagai `ThemeExtension` agar bisa diakses dengan `Theme.of(context).extension<BekaraPalette>()`) berisi:

| Token | Jingga Senja | Hijau Daun | Biru Laut | Merah Berry | Malam Hangat |
|---|---|---|---|---|---|
| background | #FFF8EF | #F5F8EE | #F2F7FB | #FDF4F6 | #1B1A1F |
| card | #FFFFFF | #FFFFFF | #FFFFFF | #FFFFFF | #26252C |
| ink (teks) | #3A2A1E | #26331F | #1C2B3A | #3A1E28 | #F3EEE8 |
| muted | #8A6F5B | #6E7D63 | #667A8C | #8C6874 | #A39B92 |
| soft (latar ikon/chip) | #FFE6CC | #E1EDCF | #D9E9F7 | #F8DCE4 | #3A3138 |
| track (garis/progress) | #F3E6D6 | #E6ECDC | #E1EAF2 | #F1E2E7 | #34323A |
| accent | #E07A3F | #5E8B3E | #2F6FB0 | #C2456B | #F2A541 |
| accent2 (gradien) | #F2A541 | #A3C26B | #5BB3D9 | #EE8FA8 | #E07A3F |
| accentInk | #B5651D | #4A7030 | #245A91 | #9E3355 | #F7C27A |
| number (angka saldo) | #2D6A5F | #3E6B2A | #1F5C96 | #8A2E4C | #F7C27A |

Warna semantik tetap untuk semua tema: pemasukan hijau, pengeluaran jingga/merah, error merah. Mode gelap memakai varian yang kontrasnya cukup.

Nilai heksadesimal di atas diambil dari mockup yang disetujui. Builder boleh menyesuaikan sedikit demi kontras (WCAG AA untuk teks normal) dengan tetap mempertahankan karakter warnanya.

**Mode gelap:** "Malam Hangat" adalah palet gelap tersendiri. Di layar Tema ada dua pengaturan: *Mode gelap* dan *Ikuti pengaturan HP*. Bila mode gelap aktif, aplikasi memakai Malam Hangat apa pun tema terangnya (lihat 7.1).

### 5.2 `ThemeData`

`buildAppTheme(BekaraThemeId id)` menghasilkan `ThemeData` Material 3 dari palet:
- `colorScheme` diturunkan dari palet: primary = accent, surface = card, dan seterusnya.
- Tipografi: **Plus Jakarta Sans** dibundel sebagai aset. Hanya bobot 400, 600, 700, dan 800, dengan target total di bawah 400 KB. Judul memakai 800, angka saldo 800.
- Bentuk: radius kartu 22, sheet 28 (atas), tombol 16, isian 14.
- Kolom isian: **filled** (latar putih/card, garis tipis `track`, garis aksen saat fokus), bukan outline tebal. Label melayang di atas kolom, bukan di dalam garis.
- `NavigationBar`: latar card, sudut atas membulat, indikator `soft`, label aktif berwarna accent.
- FAB: accent, radius 16, label tebal.
- Default bottom sheet: latar background, radius 28, handle tampil.

### 5.3 Komponen dipakai ulang (`lib/ui/`)

| Komponen | Fungsi |
|---|---|
| `BekaraSheet.show(context, title, subtitle, children, primaryLabel, onPrimary)` | Pengganti dialog form: bottom sheet scrollable, aman dari keyboard, handle, judul, subjudul ramah, tombol utama lebar di bawah, dan "Batal" sebagai teks. Mengembalikan hasil seperti `showDialog` sekarang agar logika pemanggil tidak berubah |
| `ChoiceCards<T>` | Pilihan 2–4 opsi berbentuk kartu (ikon + label). Pengganti dropdown untuk enum pendek (Jenis, Kepemilikan, Pemasukan/Pengeluaran, Pribadi/Bersama) |
| `FormSection(label)` | Judul kecil pengelompok isian ("Detail kartu", "Siklus tagihan") |
| `HintBox` | Kotak petunjuk lembut berikon lampu |
| `HeroBalanceCard` | Kartu saldo besar di Beranda (judul, angka, baris info opsional, progress opsional) |
| `QuickActionChips` | Baris tombol aksi cepat (Catat, Transfer, Tagihan) |
| `IconTile` | Ikon Material di dalam kotak membulat berwarna `soft` (pengganti emoji di mockup) |
| `MoneyText` + `formatRupiah()` | Satu formatter rupiah bersama, menggantikan 3 duplikat `_money`. Mendukung bentuk ringkas ("4,53 jt") untuk daftar padat |
| `EmptyState` | Ilustrasi ringan (ikon besar di lingkaran soft) + kalimat ramah |
| `SectionHeader` | Judul bagian dengan aksi opsional |

### 5.4 Pemilihan dan penyimpanan tema

- `themeControllerProvider` (Riverpod `Notifier`) memegang `BekaraThemeId` dan `ThemeMode`.
- Disimpan dengan **`shared_preferences`** (paket kecil resmi Flutter). Drift tidak dipakai agar tidak perlu migrasi skema untuk preferensi lokal.
- `BekaraApp` membaca provider dan mengisi `theme`, `darkTheme` (Malam Hangat), dan `themeMode`.
- Tema hanya lokal di perangkat. Tidak dikirim ke Supabase dan tidak ikut backup/export.

### 5.5 Navigasi

Bar bawah sekarang punya 6 tujuan (Beranda, Transaksi, Dompet, Laporan, Kredit, Cash Flow) sehingga sempit. Desain baru memakai **5 tujuan: Beranda, Transaksi, Dompet, Kredit, Lainnya** (diputuskan product owner). Tab **Lainnya** berisi Cash Flow, Laporan, Kategori, Tema tampilan, dan Keluar. Cash Flow, Laporan, dan Tema dibuka sebagai halaman turunan (push route atau `Navigator.push`) dengan tombol kembali. Kategori dan Keluar dipindahkan dari menu ⋮; menu ⋮ dihapus bila kosong.

Catatan implementasi: `finance_home_page.dart` saat ini memakai `IndexedStack` berbasis indeks (Cash Flow = indeks 5; banner pending-sync melompat ke sana; logika FAB memakai indeks 1 dan 2). Semua rujukan indeks harus disesuaikan. Banner pending-sync kini membuka halaman Cash Flow dari Lainnya.

**Tombol cepat Beranda** (diputuskan product owner):
- **Catat**: membuka sheet transaksi (pemasukan/pengeluaran).
- **Transfer**: membuka sheet transaksi dalam mode transfer.
- **Tagihan**: membuka halaman Cash Flow di bagian **tagihan rutin** (bukan tagihan kartu kredit).

### 5.6 Penerapan per layar

| Layar | Perubahan |
|---|---|
| Login/Daftar (`auth_page`) | Latar background, logo dalam IconTile besar, sapaan hangat, isian filled, tombol penuh |
| Onboarding household | Kartu pilihan "Buat household" / "Gabung dengan kode", HintBox |
| Beranda | Sapaan "Halo, {nama}!" + nama household, HeroBalanceCard ("Bekal keluarga saat ini"), QuickActionChips, daftar "Dompet kita" dengan IconTile per jenis dompet |
| Transaksi | Daftar berkelompok per tanggal, IconTile per kategori/jenis, nominal berwarna semantik, EmptyState |
| Dompet | Kartu dompet dengan IconTile, saldo, toggle visibilitas (ikon mata tetap), label "disembunyikan dari pasangan" |
| Kredit | Kartu akun dan tagihan bergaya hero kecil; form akun/pembelian/pembayaran memakai BekaraSheet + ChoiceCards + FormSection + HintBox (cutoff/jatuh tempo) |
| Cash Flow | Kartu forecast/batas aman harian bergaya hero; form budget/dana terkunci/tagihan rutin memakai BekaraSheet |
| Laporan | Daftar kategori dengan bar progress berwarna accent |
| Bootstrap/error | Disesuaikan dengan palet, tanpa perubahan logika |
| Tema (baru) | Grid 4 tema terang (titik warna + nama), switch Mode gelap dan Ikuti pengaturan HP |

Semua 24 `showDialog` form dipindahkan ke BekaraSheet. Dialog konfirmasi singkat (ya/tidak) boleh tetap memakai dialog, dengan gaya dari tema.

## 6. Verifikasi

- `flutter analyze` bersih, semua test lulus. Tambah test widget untuk: ThemeController (simpan/muat), BekaraSheet (mengembalikan nilai, aman dari keyboard), `formatRupiah` (penuh dan ringkas).
- Smoke test di emulator dengan Supabase lokal dan akun demo: login, Beranda, catat transaksi lewat sheet, tambah akun kredit, ganti 5 tema, mode gelap, dan restart aplikasi untuk memastikan tema tersimpan.
- Cek kontras teks utama di setiap tema.
- Bandingkan ukuran APK release sebelum dan sesudah; kenaikan di atas 1 MB harus dijelaskan.

## 7. Diserahkan ke builder

- Urutan pengerjaan layar. Usulan: fondasi tema → komponen → Beranda dan form kredit (contoh yang dikeluhkan) → layar lain.
- Pemilihan ikon Material per jenis dompet dan kategori.
- Penyesuaian kecil warna demi kontras (dalam karakter tema).
- Rincian animasi: hanya transisi bawaan Material, tanpa paket animasi.

### 7.1 Keputusan yang sudah dikonfirmasi

Diputuskan product owner (28 Nov 2026):
1. Navigasi 5 tab dengan "Lainnya" (Cash Flow dan Laporan pindah ke sana).
2. Mode gelap = satu palet Malam Hangat untuk semua tema (bukan versi gelap per tema).
3. Tombol cepat "Tagihan" membuka tagihan rutin di Cash Flow.

Keputusan builder (tidak ada keberatan dari product owner):
4. Ikon Material dalam kotak warna menggantikan emoji.
5. Tema disimpan per HP, tidak ikut akun.
