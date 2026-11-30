# Desain: Filter Transaksi, Laporan Kategori, Grafik, dan Unduh CSV

Tanggal: 1 Desember 2026 · Status: disetujui product owner, dieksekusi setelah offline-first, tanpa deploy production.

## Maksud
Product owner terbiasa dengan Google Sheet "Catatan Pengeluaran": daftar transaksi yang difilter per tanggal (rentang periode gajian), kategori, platform (dompet), dan payment (tunai/non-tunai), lengkap dengan total dan grafik batang per kategori. Bekara saat ini tidak punya filter. Laporan kategorinya hanya untuk bulan kalender berjalan dan hanya transaksi Keluarga. Setelah offline-first, seluruh riwayat sudah ada di HP, sehingga filter dan grafik bisa dihitung secara lokal dan instan.

## Keputusan product owner
- Laporan meniru sheet, dengan grafik **batang** dan **donat** yang bisa dipilih.
- **Tidak ada field Payment baru.** Tunai/non-tunai diambil dari jenis dompet: `CASH` = Tunai, selain itu Non-tunai.
- Unduh laporan: **CSV dulu** lewat menu Bagikan Android. PDF ditunda.
- Laporan berada di tab Cash Flow (paket susunan tab).

## Tujuan / non-tujuan
- **Tujuan**
  - Bar filter di tab Transaksi dan halaman Laporan:
    - **Rentang**: Periode ini (bawaan), Periode lalu, Bulan ini, 3 bulan, Tahun ini, Kustom.
    - **Kategori**
    - **Dompet**
    - **Jenis dompet** (Semua/Tunai/Non-tunai)
    - **Cakupan** (Pribadi & Keluarga / Pribadi / Keluarga)
  - Tombol Reset.
  - Laporan menampilkan **Total pengeluaran**, grafik batang atau donat per kategori, dan daftar kategori dengan nominal serta persentase. Mengetuk batang, potongan, atau baris membuka daftar transaksi kategori itu dengan filter yang sama.
  - Unduh CSV berisi transaksi sesuai filter. Kolom: Tanggal, Jenis, Dompet, Jenis dompet, Kategori, Keterangan, Cakupan, Nominal. Nama file `laporan-<dari>-<sampai>.csv`, dibagikan lewat `share_plus`.
- **Non-tujuan:** PDF, grafik tren per bulan, ekspor ke Google Sheets langsung, laporan pemasukan terpisah. Grafik hanya untuk pengeluaran; daftar transaksi menampilkan semua jenis.

## Pendekatan
1. **Query Drift lokal + paket grafik `fl_chart` (dipilih).** Filter berupa objek `TransactionFilter` murni. Query Drift memakai indeks `transactionDate`, `categoryId`, dan `walletId` yang dibuat offline-first. Agregasi kategori dilakukan dengan fungsi murni dari `foldForDisplay`, sehingga koreksi dan pembatalan dihitung benar.
2. Menggambar grafik sendiri dengan `CustomPaint`. Ditolak: lebih banyak kode tanpa manfaat.
3. Filter di server lewat RPC. Ditolak: bertentangan dengan offline-first.

## Detail
- **"Periode ini"**: cakupan Keluarga atau Semua memakai tanggal mulai periode keluarga (`households.reporting_start_day`). Cakupan Pribadi memakai periode pribadi pengguna (`member_period_settings.start_day`, atau tanggal keluarga sebagai cadangan). Nilai tanggal ikut tersimpan lokal saat sinkron (dashboard/konteks).
- **Transaksi `PRIVATE_SUMMARY` milik pasangan** (setelah paket privasi): ikut dihitung di total dan masuk potongan **"Pribadi pasangan"** di grafik, karena kategorinya tidak diketahui. Filter kategori dan dompet tidak bisa memilihnya.
- **Transfer** tidak dihitung sebagai pengeluaran di laporan. Di daftar transaksi tetap tampil, dan filter dompet menemukan transfer masuk maupun keluar.
- **Warna kategori**: urutan palet tetap per kategori (berdasarkan urutan id), dengan sisa digabung menjadi "Lainnya" setelah 6 kategori. Warna diambil dari palet tema aktif.
- **Test**
  - unit `TransactionFilter` (setiap kombinasi dan batas tanggal periode, termasuk tanggal 29–31 di bulan pendek);
  - agregasi kategori (koreksi dan pembatalan, transfer dikecualikan, pribadi pasangan);
  - pembentuk CSV (escape koma dan kutip, format tanggal `yyyy-MM-dd`, nominal tanpa pemisah ribuan);
  - widget bar filter dan pergantian batang/donat.
- Mockup acuan: mode rencana. Bar filter di Transaksi, `#/report`, `#/reportcat/<kategori>`, dan Unduh CSV.
