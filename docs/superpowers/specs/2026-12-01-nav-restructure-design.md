# Desain singkat: Susunan Tab Baru

Tanggal: 1 Desember 2026 · Status: disetujui product owner (lewat mockup), dieksekusi tanpa deploy production.

## Maksud
Tab Dompet jarang dibuka karena saldo sudah tampil di Beranda ("Dompet kita"). Sebaliknya, Cash Flow (budget, kunci dana, tagihan rutin, perkiraan) sering dipakai tapi letaknya terkubur di Lainnya → Cash Flow. Tab "Lainnya" juga berisi hal-hal yang sifatnya pengaturan.

## Tujuan / non-tujuan
- **Tujuan:** tab bawah menjadi **Beranda · Transaksi · Cash Flow · Kredit · Pengaturan**.
  - **Laporan** pindah ke tab Cash Flow, sebagai tombol "Laporan" di baris aksi.
  - **Pengaturan** berisi, berurutan: kartu Profil, Dompet, Kategori, Undang pasangan (hanya pemilik), Tema tampilan, Keamanan, Notifikasi (ditambahkan paket notifikasi), Backup/CSV, Tentang & pembaruan, Keluar.
  - **Backup/CSV** pindah dari Cash Flow ke Pengaturan.
  - **Dompet** menjadi halaman yang dibuka dari Pengaturan → Dompet. Isinya daftar seperti tab Dompet sekarang, ditambah tombol **+** di app bar untuk menambah dompet, tahan lama untuk rekonsiliasi, dan pengaturan visibilitas (selama paket privasi belum menghapusnya).
  - Tombol **Tagihan** di Beranda membuka tab Cash Flow.
- **Non-tujuan:** mengubah isi layar-layar itu, warna, atau tema.

## Pendekatan
1. **Ubah `FinanceHomePage` langsung (dipilih).** Ganti daftar `NavigationDestination` dan `IndexedStack`/body. `CashFlowPage` dipecah menjadi widget body yang bisa dipakai sebagai tab tanpa Scaffold sendiri. `MoreTab` diganti nama menjadi `SettingsTab`.
2. Router baru berbasis go_router per tab (ShellRoute). Ditolak: perubahan besar tanpa manfaat untuk dua pengguna.

## Detail
- Ikon: Cash Flow `insights`, Pengaturan `settings` (outlined). Beranda, Transaksi, dan Kredit tetap.
- Tombol mengambang: **Catat** di Beranda dan Transaksi. Tidak ada di Cash Flow, Kredit, dan Pengaturan.
- Banner "N perubahan menunggu sinkronisasi" (sebelum offline-first) mengarah ke tab Cash Flow.
- Test widget yang ada (`more_tab_test.dart` dan lainnya) diperbarui. Test baru:
  - 5 label tab sesuai urutan;
  - Pengaturan berisi entri sesuai urutan, termasuk "Undang pasangan" hanya untuk pemilik;
  - Pengaturan → Dompet membuka halaman Dompet dengan tombol tambah;
  - Cash Flow punya tombol Laporan dan tidak punya Backup/CSV.
- Mockup acuan: `docs/mockup/index.html` dalam mode rencana (`#/home/cashflow`, `#/home/pengaturan`, `#/wallets`).
