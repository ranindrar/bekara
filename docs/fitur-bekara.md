# Fitur Bekara — Gambaran Lengkap

> *Bekal keuangan untuk masa depan keluarga.*
> Versi aplikasi: **0.2.0+3** · Platform: Android · Disusun dari kode di `main` per 1 Desember 2026.

Bekara adalah aplikasi pencatatan keuangan untuk **suami–istri dalam satu keluarga**. Setiap pasangan punya dompet dan catatan sendiri, lalu Bekara menggabungkannya menjadi gambaran keuangan keluarga. Aplikasi tetap bisa dipakai tanpa internet: data disimpan di HP, lalu disinkronkan otomatis ke server begitu tersambung.

---

## Daftar isi

1. [Akun & masuk](#1-akun--masuk)
2. [Keluarga & pasangan](#2-keluarga--pasangan)
3. [Navigasi aplikasi](#3-navigasi-aplikasi)
4. [Beranda](#4-beranda)
5. [Transaksi](#5-transaksi)
6. [Dompet](#6-dompet)
7. [Kategori & saran otomatis](#7-kategori--saran-otomatis)
8. [Privasi antar pasangan](#8-privasi-antar-pasangan)
9. [Cash Flow: periode, budget, dana terkunci, tagihan rutin](#9-cash-flow)
10. [Laporan, grafik & unduh CSV](#10-laporan-grafik--unduh-csv)
11. [Kredit: kartu kredit & PayLater](#11-kredit-kartu-kredit--paylater)
12. [Impor CSV](#12-impor-csv)
13. [Lampiran nota](#13-lampiran-nota)
14. [Offline & sinkronisasi](#14-offline--sinkronisasi)
15. [Notifikasi](#15-notifikasi)
16. [Pengaturan](#16-pengaturan)
17. [Keamanan & kunci aplikasi](#17-keamanan--kunci-aplikasi)
18. [Tema & tampilan](#18-tema--tampilan)
19. [Backup & ekspor](#19-backup--ekspor)
20. [Pembaruan aplikasi](#20-pembaruan-aplikasi)
21. [Di balik layar (teknis)](#21-di-balik-layar-teknis)
22. [Keterbatasan & hal yang belum beres](#22-keterbatasan--hal-yang-belum-beres)

---

## 1. Akun & masuk

| Fitur | Keterangan |
|---|---|
| **Daftar** | Nama (min. 2 huruf), email, kata sandi (min. 8 karakter). |
| **Konfirmasi email dengan kode** | Setelah daftar, kode OTP **8 digit** dikirim ke email. Kode bisa dibuka di perangkat lain lalu diketik di HP. Ada tombol "Kirim ulang kode" dengan hitung mundur. |
| **Masuk** | Email + kata sandi. |
| **Lupa kata sandi** | Masukkan email → terima kode 8 digit → buat kata sandi baru (diulang dua kali, ada tombol tampil/sembunyikan). Membatalkan di tahap ini mengeluarkan pengguna dan kata sandi lama tetap berlaku. |
| **Profil** | Ubah nama (tampil di Beranda dan terlihat pasangan); email hanya ditampilkan; terlihat nama keluarga dan peran (pemilik/anggota). |
| **Ganti kata sandi** | Wajib isi kata sandi saat ini; kata sandi baru min. 8 karakter dan diulang. Tetap masuk di HP ini setelah diganti. |
| **Keluar** | Ditolak bila masih ada transaksi yang belum terkirim ke server, supaya tidak ada data yang hilang. |
| **Ganti akun di HP yang sama** | Data lokal akun sebelumnya disisihkan, sehingga akun baru tidak melihat atau mengirim data milik akun lain. |

## 2. Keluarga & pasangan

- **Onboarding**: pengguna baru memilih **Buat keluarga** atau **Gabung dengan kode undangan**.
- **Buat keluarga**: isi nama keluarga dan **tanggal awal periode laporan** (biasanya tanggal gajian, mis. 25 → periode 25 Okt – 24 Nov).
- **Undang pasangan** (Pengaturan → Undang pasangan): masukkan email pasangan → aplikasi membuat **kode undangan** untuk dibagikan.
  - Kode sekali pakai, terikat ke email pasangan, berlaku 7 hari.
- **Satu keluarga = dua orang** (pemilik + pasangan).
- **Tanggal gajian (awal periode) keluarga** bisa diubah oleh **kedua** pasangan lewat **Pengaturan → Periode & tanggal gajian** (juga bisa dibuka dari pemilih periode di Cash Flow). Perubahan berlaku mulai periode berikutnya; periode berjalan tidak diubah dan budget tetap. Halaman Profil mencatat siapa yang terakhir mengubah dan kapan.

## 3. Navigasi aplikasi

Lima tab di bagian bawah:

| Tab | Isi |
|---|---|
| **Beranda** | Sapaan, total saldo, ringkasan Keluar/Masuk per rentang, aksi cepat, dompet (dengan tombol tambah), transaksi terakhir. |
| **Transaksi** | Riwayat transaksi dengan filter. |
| **Cash Flow** | Pemilih periode, budget, dana terkunci, tagihan rutin, jatuh tempo, proyeksi, dan **Laporan**. |
| **Kredit** | Kartu kredit/PayLater, tagihan, cicilan, pengingat, impor CSV. |
| **Pengaturan** | Dikelompokkan: Keuangan (dompet, kategori, periode & tanggal gajian, notifikasi), Keluarga, Tampilan & keamanan, Data, Lainnya (pembaruan, keluar). |

Form pencatatan muncul sebagai *bottom sheet*. Sheet tidak bisa ditutup saat data sedang disimpan.

## 4. Beranda

- Sapaan **"Halo, <nama>!"**
- **Total saldo**: semua dompet yang terlihat oleh pengguna (dompet sendiri, dompet pasangan, dan dompet bersama), sudah memperhitungkan transaksi yang belum terkirim. Pil selisih muncul hanya untuk **Periode ini** dan hanya bila periode sebelumnya punya pengeluaran/pemasukan.
- **Rentang ringkasan**: Periode ini, Periode lalu, 3 bulan, Tahun ini. Angka **Keluar** dan **Masuk** dihitung dari data di HP (transaksi dibatalkan, transfer, dan yang ditolak server tidak dihitung). Bila data di HP belum ada, dipakai angka bulan ini dari server.
- **Aksi cepat**: Catat, Transfer, Tagihan (membuka Cash Flow di bagian Tagihan rutin).
- **Dompet kita**: baris dompet yang bisa digeser, dengan label *Pribadi* / *Bersama* / *Milik pasangan*. Tombol **Tambah** di judul dan kartu putus-putus **Tambah dompet** di ujung baris sama-sama membuka form tambah dompet.
- **Transaksi terakhir**: 5 transaksi terbaru, dengan tautan **Lihat semua** ke tab Transaksi.

## 5. Transaksi

### Mencatat
- **Jenis**: Pemasukan atau Pengeluaran.
- **Isian**: nominal (format Indonesia, mis. `1.250.000`), dompet, kategori, keterangan, dan **tanggal transaksi** (boleh tanggal lampau).
- **Cakupan** (siapa yang boleh melihat): **Keluarga** (bawaan) atau **Pribadi**. Lihat [Privasi](#8-privasi-antar-pasangan).
- Bisa disimpan saat offline; transaksi diberi tanda "Belum terkirim" sampai tersinkron.

### Transfer
- Transfer antar dompet sendiri.
- **Transfer ke dompet pasangan**: dompet tujuan dikelompokkan *Dompetku* / *Dompet pasangan*. Transfer ini selalu terlihat oleh kalian berdua, dan penerima melihat "Masuk dari <nama> · <keterangan>".
- Transfer tidak dihitung sebagai pengeluaran.

### Riwayat & filter
- Bawaannya hanya menampilkan **periode ini**, dikelompokkan per tanggal.
- **Bar filter**:
  - **Rentang**: Periode ini, Periode lalu, Bulan ini, 3 bulan terakhir, Tahun ini, Kustom.
  - **Kategori** dan **Dompet**.
  - **Cakupan**: Semua, Keluarga, Pribadi.
  - **Jenis dompet**: Tunai = dompet bertipe Tunai, selebihnya Non-tunai.
  - **Reset**.
- **Tanda status per baris**: *Belum terkirim*, *Gagal: <alasan>*, *Dikoreksi*, *Dibatalkan*.

### Ubah & hapus transaksi (ketuk transaksi)
- Ketuk transaksi untuk membuka menu **Ubah · Lampiran · Lihat riwayat · Hapus transaksi**. Tekan lama langsung membuka Ubah.
- **Ubah** membuka form yang sama dengan Catat, terisi nilai lama. Yang bisa diubah: **nominal, tanggal, kategori, dompet, keterangan**. Jenis dan cakupan (Keluarga/Pribadi) tetap. **Alasan opsional**.
- Pindah tanggal ikut memindah laporan, anggaran, dan periode ke tanggal baru.
- **Hapus transaksi** meminta konfirmasi (alasan opsional). Transaksi tetap tampil dicoret dan tidak dihitung.
- Transaksi asli **tidak dihapus**. Server membalik transaksi lama di tanggal aslinya dan membuat pengganti, jadi riwayatnya tetap ada. Daftar hanya menampilkan **satu baris** berlabel *Dikoreksi*; nilai lama ada di **Lihat riwayat**.
- **Lampiran ikut pindah** ke transaksi yang sudah diubah.
- **Siapa yang boleh mengubah**: pemilik transaksi, atau siapa saja untuk transaksi Keluarga. Pemilik tidak berpindah. Pasangan tidak bisa mengganti dompet transaksi milik orang lain.
- **Yang bisa diubah**: pemasukan dan pengeluaran. Transfer, pembayaran tagihan kredit, dan pembelian dengan kartu kredit/paylater tidak bisa (ubah lewat menu Kredit).
- **Syarat**: transaksi sudah tersinkron ke server.

### Transaksi gagal
Transaksi yang ditolak server bisa diketuk, lalu dipilih **Ubah & kirim ulang** atau **Buang**.

## 6. Dompet

- **Tipe dompet**: Bank, Tunai, E-wallet, Tabungan.
- **Kepemilikan**: Pribadi, atau *Dipakai berdua (mis. uang tunai di rumah)*.
- **Saldo awal** diisi saat membuat dompet.
- **Rekonsiliasi** (tekan lama pada dompet): masukkan saldo aktual, lalu Bekara membuat transaksi penyesuaian.
- **Visibilitas**: semua dompet selalu terlihat oleh pasangan (transparan). Dompet pasangan diberi label *Milik pasangan*.
- **Pembatasan**: pasangan tidak bisa mengeluarkan uang dari dompet pribadi Anda. Transfer keluar hanya bisa dilakukan oleh pemilik dompet.

## 7. Kategori & saran otomatis

- **Kategori bawaan keluarga**:
  - Pemasukan: Gaji, Pendapatan lain.
  - Pengeluaran: Makanan, Transportasi, Tagihan, Belanja, Hiburan, Tabungan.
- **Kategori kustom**: bisa ditambah per jenis (pemasukan/pengeluaran) dan per cakupan (keluarga/pribadi). Kategori pribadi hanya terlihat oleh pemiliknya.
- **Saran otomatis dari riwayat**:
  - Saat mengetik keterangan (≥ 3 huruf), muncul chip **"Saran: kategori · dompet · Keluarga/Pribadi"** yang diambil dari riwayat Anda sendiri.
  - Saran baru diterapkan bila chip diketuk.
  - Saran tetap berfungsi saat offline.
  - Dompet pasangan dan kategori yang sudah diarsip tidak ikut disarankan.

## 8. Privasi antar pasangan

Prinsipnya **transparan**:

| Cakupan | Yang dilihat pasangan |
|---|---|
| **Keluarga** | Semua: nominal, tanggal, keterangan, kategori, dompet. |
| **Pribadi** | Hanya **nominal dan tanggal**. Keterangan, kategori, dan dompet disembunyikan. |

Aturan tambahan:
- Saldo semua dompet selalu terlihat oleh kedua pasangan.
- Transfer antar pasangan selalu terlihat penuh oleh keduanya.
- Tagihan kredit pribadi tetap tersembunyi dari pasangan. Bila belanja keluarga dibayar dengan kartu pribadi, pasangan hanya melihat jumlah cadangan (*reserve*) keluarga secara agregat.
- Semua aturan privasi ditegakkan di server (Row Level Security), bukan hanya di tampilan aplikasi.

## 9. Cash Flow

### Periode
- Periode keluarga mengikuti tanggal awal keluarga, 1–31. Tanggal 29–31 menyesuaikan di bulan yang lebih pendek.
- **Awal periode pribadi** bisa diatur sendiri. Perubahan berlaku mulai periode berikutnya.
- Bagian ini memakai **pemilih periode**: pil melayang di bawah halaman menampilkan periode terpilih. Ketuk untuk membuka sheet **Pilih periode** (cakupan Keluarga/Pribadi; periode ini dan tiga periode lalu dengan Keluar dan Masuk). Memilih periode mengganti ringkasan, budget, dan hero halaman.
- Hero: untuk Keluarga periode berjalan tampil **Batas aman harian**; untuk periode lalu atau cakupan Pribadi tampil **Selisih periode** (Masuk dikurangi Keluar).
- Kartu periode menampilkan bar kemajuan hari dan persen budget terpakai. Persen perubahan terhadap periode sebelumnya hanya muncul bila periode sebelumnya ada.
- Tanggal gajian diubah di **Pengaturan → Periode & tanggal gajian** (tombol di sheet Pilih periode membukanya). Halaman itu punya pratinjau periode berikutnya dan butuh internet untuk menyimpan.

### Proyeksi & kesehatan keuangan
- **Rumus**: **Saldo kas** − dana terkunci − kebutuhan rutin = **Saldo bebas**.
- **Batas aman harian** = saldo bebas ÷ sisa hari dalam periode.
- **Status**: *Aman*, *Perlu kendali* (saldo bebas < 20% saldo kas), atau *Risiko defisit* (saldo bebas negatif).

### Budget
- Batas belanja per periode, bisa untuk keluarga, pribadi, atau per kategori.
- Progres dan sisa budget ditampilkan sebagai **cincin** per budget; bila sudah 100% atau lebih, cincin merah dan tertulis **Lewat <nominal>**.
- **Status budget**: aman, waspada (≥ 75%), kritis (≥ 90%), terlampaui.
- Ada proyeksi, dan pengeluaran tidak dihitung dua kali.

### Dana terkunci (*soft lock*)
- Menyisihkan sebagian saldo dompet untuk tujuan tertentu.
- Dana tetap ada di rekening (tidak memblokir bank), tetapi dikeluarkan dari saldo yang tersedia.
- Untuk memakai dana itu, alokasinya harus **dilepas** dulu. Setiap pelepasan tercatat di audit.

### Tagihan rutin
- **Isian**: nama tagihan, nominal, frekuensi **Mingguan/Bulanan**, jatuh tempo pertama, kategori, dompet pembayar, cakupan.
- Fungsinya pengingat. Pengeluaran baru tercatat saat tagihan dikonfirmasi **Sudah dibayar**, dengan nominal aktual.
- Tagihan juga bisa dilewati (**Lewati**) atau dijadwalkan ulang (**Jadwal ulang**).
- Untuk tagihan bulanan, tanggal akhir bulan menyesuaikan otomatis.

### Laporan
Tombol menuju [Laporan](#10-laporan-grafik--unduh-csv) ada di tab ini.

## 10. Laporan, grafik & unduh CSV

- Laporan dihitung langsung dari data di HP, jadi tetap jalan saat offline.
- Memakai bar filter yang sama dengan tab Transaksi, tetapi dengan pilihan filternya sendiri.
- **Total pengeluaran**: hanya pengeluaran yang tidak dibatalkan, memakai nilai koreksi terbaru. Transfer, pemasukan, dan pembayaran tagihan tidak dihitung.
- **Grafik**: bisa beralih antara **batang** dan **donat**.
  - Ketuk batang, irisan, atau baris untuk melihat transaksinya.
  - Enam kategori terbesar diberi warna tema, sisanya digabung menjadi *Lainnya*.
- **Daftar kategori**: nominal dan persentase. Pengeluaran pribadi pasangan muncul sebagai satu baris *Pribadi pasangan*.
- **Unduh CSV** lewat menu Bagikan Android:
  - Nama file `laporan-<dari>-<sampai>.csv`, UTF-8 dengan BOM, siap dibuka di Excel/Google Sheets.
  - Transaksi yang dibatalkan tidak ikut.
  - Teks yang diawali `= + - @` diberi tanda `'` supaya aman dari formula injection.

## 11. Kredit: kartu kredit & PayLater

### Akun kredit
- **Jenis**: **Kartu kredit** (pribadi atau keluarga) dan **PayLater** (selalu pribadi).
- **Isian**: nama, penyedia, limit, tanggal tutup tagihan, tanggal jatuh tempo, kewajiban awal.
- **Kelola** akun:
  - Ubah data akun.
  - **Rekonsiliasi**: isi kewajiban aktual.
  - **Arsipkan**: hanya bisa bila kewajiban sudah nol.
- **Tampilan per akun**: sisa limit, tagihan saat ini, total kewajiban, dan peringatan *Limit terlampaui*.

### Belanja & cicilan
- **Catat belanja**: nominal, kategori, keterangan, tanggal, cakupan Keluarga/Pribadi.
- **Cicilan**:
  - Tenor 1–36 bulan.
  - Biaya pembiayaan bisa dicatat terpisah dari pokok.
  - Pembulatan nominal ditampung di cicilan terakhir.
- **Siklus tagihan**: tanggal tutup bersifat inklusif, dan jatuh tempo pertama jatuh setelah tanggal tutup.
- Belanja bisa dicatat saat offline dan menunggu sinkronisasi.

### Pembayaran & refund
- **Bayar tagihan** dari dompet kas (wajib online).
  - Pembayaran dialokasikan ke **tagihan tertua dulu**, lalu dibagi **proporsional** antara porsi keluarga dan pribadi.
- **Refund**: mengurangi pengeluaran dan kewajiban, dan tercatat di audit.
- Pembayaran kartu tidak dihitung dua kali sebagai pengeluaran (pengeluaran sudah tercatat saat belanja).

### Pengingat in-app
- **Jenis pengingat**: tagihan terbit, H-7, H-3, H-1, jatuh tempo, terlambat.
- Bisa **Tandai dibaca** atau **Abaikan**.
- Ketuk pengingat untuk membuka tagihan terkait.

## 12. Impor CSV

Ada di tab Kredit → **Impor CSV**.

- **Batas file**: maksimal 5 MB dan 1.000 baris.
- **Kolom wajib**: `tanggal`, `nominal`, `jenis`, `deskripsi`.
  - Nama kolom dalam bahasa Inggris juga diterima: `date`, `amount`, `type`, `description`.
- **Format tanggal**: `yyyy-MM-dd`, `dd/MM/yyyy`, `dd-MM-yyyy`.
- **Jenis**: `pemasukan`/`income`/`credit` atau `pengeluaran`/`expense`/`debit`.
- Pemisah kolom (koma/titik koma) dikenali otomatis.
- **Pratinjau** sebelum disimpan:
  - Baris bermasalah ditandai.
  - Baris duplikat dalam file dideteksi.
  - Kategori tiap baris disarankan dari riwayat dan bisa diubah per baris.
- Pilih dompet, kategori pemasukan/pengeluaran bawaan, dan cakupan untuk seluruh baris.
- **Commit atomik**: semua baris tersimpan, atau tidak ada sama sekali. File yang sama tidak bisa diimpor dua kali.

## 13. Lampiran nota

- Ketuk transaksi yang sudah tersinkron untuk menambah lampiran.
- File disimpan di penyimpanan privat. Tipe dan ukuran file divalidasi.
- **Lihat** lampiran: aplikasi membuat tautan aman yang hanya berlaku **5 menit**.
- **Hapus** lampiran: tercatat di audit.
- Lampiran hanya bisa ditambahkan saat online, setelah transaksinya terkirim.

## 14. Offline & sinkronisasi

- **Offline-first**:
  - Beranda, Transaksi, Dompet, dan Laporan membaca data yang tersimpan di HP.
  - Mencatat, mentransfer, mengoreksi, dan membatalkan bisa dilakukan tanpa internet.
- **Sinkron otomatis**:
  - Urutannya: kirim antrean dulu, lalu ambil perubahan dari server.
  - Berjalan saat koneksi kembali, saat aplikasi dibuka, dan setelah mencatat.
  - Tidak ada tombol "Sinkronkan" manual. Status sinkron tampil di layar.
- Data pasangan ikut terunduh sesuai aturan privasi. Untuk transaksi Pribadi, yang diunduh hanya nominal dan tanggal.
- **Aman dikirim ulang**: setiap transaksi punya kunci unik, sehingga transaksi tidak tercatat dua kali walau koneksi putus-sambung.
- **Penanganan gagal**:
  - Error sementara (mis. jaringan) dicoba lagi otomatis.
  - Perubahan yang ditolak server ditandai *Gagal* dan bisa diperbaiki atau dibuang.
- **Sinkron pertama**: HP baru memerlukan internet untuk mengunduh data awal.

## 15. Notifikasi

Notifikasi dijadwalkan langsung oleh HP, tidak lewat server push.

| Notifikasi | Waktu | Ketuk membuka |
|---|---|---|
| **Tagihan kredit H-1** | Sehari sebelum jatuh tempo kartu kredit/PayLater, 08:00 | Tab Kredit |
| **Tagihan rutin jatuh tempo** | Pada hari tagihan jatuh tempo, 08:00 | Cash Flow |
| **Pengingat catat harian** — *"Sudah catat pengeluaran hari ini?"* | Jam bisa diatur (bawaan 20:00); hanya muncul bila hari itu belum ada transaksi tercatat | Form catat |

- Setiap jenis notifikasi bisa dinyalakan atau dimatikan sendiri-sendiri.
- Ada tombol **Kirim contoh notifikasi**.
- Bila izin notifikasi belum diberikan, aplikasi menampilkan peringatan beserta tombol **Buka pengaturan**.
- Jadwal dihitung dari data terakhir yang tersinkron, untuk 30 hari ke depan.

## 16. Pengaturan

| Menu | Isi |
|---|---|
| **Profil** | Nama, email, keluarga & peran, anggota, ganti kata sandi, dan pintasan ke Periode & tanggal gajian. |
| **Periode & tanggal gajian** | Atur tanggal gajian keluarga (kedua pasangan) atau pribadi, dengan pratinjau periode berikutnya. |
| **Dompet** | Tambah dompet dan rekonsiliasi. |
| **Kategori** | Daftar terkelompok (Pengeluaran, Pemasukan, Tersembunyi) dengan label sifat; tambah, ubah, sembunyikan. |
| **Undang pasangan** | Buat kode undangan. |
| **Tema tampilan** | Warna tema dan mode gelap. |
| **Keamanan** | Kunci aplikasi. |
| **Notifikasi** | Pengingat tagihan kredit, tagihan rutin, dan pengingat catat. |
| **Backup/CSV** | Salin JSON dan salin CSV. |
| **Tentang & pembaruan** | Versi aplikasi dan tombol cek pembaruan. |
| **Keluar** | Keluar dari akun (ditolak bila masih ada antrean belum terkirim). |

## 17. Keamanan & kunci aplikasi

- **Kunci aplikasi** (opsional): buka dengan sidik jari, wajah, atau kunci layar HP. Kunci layar HP harus sudah diatur.
- **Kunci setelah**: Langsung, 1 menit, atau 5 menit di latar belakang.
- Saat aplikasi dibuka dari nol (*cold start*), aplikasi langsung terkunci tanpa menampilkan konten.
- **Penutup privasi**: cuplikan aplikasi di layar multitasking (Recents) ditutupi.
- Membuka pemilih file (lampiran/CSV) tidak langsung memicu kunci.
- Pengatur waktu kunci tahan terhadap jam HP yang dimundurkan.
- **Keluar dari akun** bisa dilakukan dari layar kunci, tetapi ditolak bila masih ada transaksi yang belum terkirim.

**Keamanan server:**
- Semua tabel dilindungi Row Level Security.
- Mutasi data dilakukan lewat RPC yang memeriksa izin.
- Ada audit log.
- Log aplikasi tidak mencatat nominal transaksi maupun kredensial.

## 18. Tema & tampilan

- Gaya **"Hangat & Ramah"**: font Plus Jakarta Sans dan kartu bersudut membulat.
- **Empat warna tema**: Jingga Senja (bawaan), Hijau Daun, Biru Laut, Merah Berry.
- **Mode gelap** "Malam Hangat", atau **Ikuti pengaturan HP**. Pilihan disimpan per HP.
- Kontras warna diuji agar memenuhi standar keterbacaan (≥ 4,5:1).
- **Logo Bekara** (rumah + "B" + keluarga) dipakai di ikon launcher (adaptive dan themed icon), splash screen, layar masuk, dan layar kunci.

## 19. Backup & ekspor

- **Backup JSON**:
  - Dilengkapi checksum dan versi schema.
  - Bisa dipulihkan (**Restore cache**) dengan aman berkali-kali; hasilnya tidak berubah meski diulang.
- **Ekspor CSV**: menghormati privasi; deskripsi transaksi pribadi tidak ikut.
- **CSV Laporan** (lewat menu Bagikan): lihat [bagian 10](#10-laporan-grafik--unduh-csv).

## 20. Pembaruan aplikasi

- APK dibagikan langsung, bukan lewat Play Store. Aplikasi mengecek versi terbaru dari server.
- **Pembaruan opsional**: tampil dialog *"Versi X tersedia"* dengan pilihan **Perbarui** atau **Nanti**.
- **Pembaruan wajib**: bila versi terpasang sudah tidak didukung, aplikasi memblokir pemakaian sampai diperbarui.
- **Proses**: unduhan dengan persentase progres, lalu Android menampilkan dialog pemasangan.
- Pemeriksaan manual: Pengaturan → Tentang & pembaruan → **Cek pembaruan**.

## 21. Di balik layar (teknis)

| Lapisan | Teknologi |
|---|---|
| **Aplikasi** | Flutter (Dart), Riverpod, GoRouter |
| **Penyimpanan lokal** | Drift/SQLite: data lokal, antrean perubahan, riwayat saran |
| **Server** | Supabase: PostgreSQL, Auth, Storage, RPC |
| **Ledger** | Saldo dihitung dari ledger. Transaksi tidak pernah dihapus, hanya dibalik (*reversal*). Setiap mutasi aman dikirim ulang (kunci idempotensi + hash payload). |
| **Grafik** | `fl_chart` |
| **Notifikasi** | `flutter_local_notifications` (zona waktu WIB) |
| **Kunci aplikasi** | `local_auth` |
| **Pengujian** | ±478 test Flutter dan 272 assertion pgTAP (database). CI GitHub Actions menjalankan analyzer, test, dan build APK. |

## 22. Keterbatasan & hal yang belum beres

- **Ubah transaksi**: transfer dan pembayaran tagihan kredit belum bisa diubah; pindah Keluarga ↔ Pribadi juga belum bisa.
- **Pesan dan label teknis**: beberapa status masih tampil dalam bahasa Inggris (mis. `SAFE`, `WARNING`, `ISSUED`) di Cash Flow dan Kredit.
- **Sisa fitur kunci periode yang sudah dihapus**: masih ada teks seperti "Belum ditutup" dan "Laporan setelah penutupan".
- **Aksi tanpa umpan balik**: beberapa aksi berhasil tanpa pesan konfirmasi (salin CSV/JSON, lepas dana, lewati tagihan rutin, Bayar).
- **Konfigurasi email production belum diterapkan**: Gmail SMTP belum dipasang dan `site_url` server masih default. Akibatnya email kode OTP ke alamat selain anggota tim Supabase bisa gagal terkirim.
- **Belum ada notifikasi push** untuk aktivitas pasangan (rencana: FCM).
- **Belum ada ekspor PDF**.
- **Hanya Android**: aplikasi belum dirilis untuk iOS.
- **Uji yang belum dilakukan**: uji manual di HP fisik untuk mode offline, OTP, notifikasi, dan berbagi CSV.
