# Kelola kategori — design

Tanggal: 2 Desember 2026 · Status: disetujui user · Ukuran: perubahan kecil (short design)

## Intent

Kategori bawaan Bekara (Makanan, Transportasi, Tagihan, Belanja, Hiburan, Tabungan)
tidak sama dengan kategori yang dipakai keluarga di Google Sheet selama Mei–Agustus 2026
(Keluarga & Anak, Makanan & Jajan, Operasional & Tagihan, Pangan & Dapur, Transport,
Self-Care & Hiburan). Saat ini kategori hanya bisa ditambah: tidak ada daftar, ubah nama,
atau sembunyikan. Paket ini membuat kategori bisa dikelola, supaya paket berikutnya
("Bagi gaji" lewat Tagihan rutin) bisa memakai kategori yang benar.

## Kondisi sekarang (temuan)

- 8 kategori bawaan di-seed per household (`seed_household_categories`), `system_category = true`, `owner_id = null`.
- `create_category` menyimpan `owner_id = actor` untuk semua scope, termasuk HOUSEHOLD.
- `archive_category(category_id, expected_version)` ada di server tetapi tidak dipakai UI. Ia hanya
  menerima kategori non-system milik pemanggil, jadi kategori bawaan dan kategori keluarga buatan pasangan
  tidak bisa disembunyikan.
- Tidak ada RPC ubah nama. Trigger `sync_category_reemit` (after update of name) sudah ada, jadi nama baru
  ikut terkirim ke cache offline transaksi.
- `credit_finance_category` mencari kategori **berdasarkan nama** `'Biaya kredit'`. Mengganti namanya
  membuat fitur Kredit diam-diam membuat kategori baru.
- `post_transaction` menolak kategori `active = false`, sehingga `confirm_obligation_payment` gagal bila
  kategori tagihan rutin disembunyikan.
- UI: Pengaturan → Kategori membuka sheet "Tambah kategori" (`finance_home_page.dart` `_showCategoryDialog`).

## Goals

- Layar Pengaturan → Kategori: daftar Pengeluaran dan Pemasukan, tombol Tambah, bagian "Tersembunyi".
- Ubah nama dan sifat (Wajib / Fleksibel / Keuangan = `necessity_type` REQUIRED / FLEXIBLE / FINANCIAL;
  sifat hanya untuk pengeluaran). Nama baru tampil juga di transaksi lama.
- Sembunyikan (`active = false`): transaksi dan laporan lama tetap utuh; kategori tidak bisa dipilih untuk
  transaksi, budget, atau tagihan rutin baru.
- Tampilkan lagi dari bagian Tersembunyi.

## Aturan

- Kategori scope HOUSEHOLD: boleh diubah / disembunyikan / ditampilkan oleh semua anggota aktif household.
- Kategori scope PRIVATE: hanya pemiliknya.
- Kategori bawaan boleh diubah dan disembunyikan, **kecuali "Gaji" dan "Biaya kredit"** yang dikunci
  (tidak bisa ganti nama, tidak bisa disembunyikan). "Biaya kredit" karena dicari berdasarkan nama;
  "Gaji" karena kemungkinan dipakai paket Bagi gaji (keputusan Claude, bisa dibuka lagi).
- Nama kembar ditolak: sama arah (INCOME/EXPENSE), sama household, tidak membedakan huruf besar/kecil,
  dibandingkan dengan kategori aktif maupun tersembunyi yang terlihat oleh user. Berlaku juga untuk Tambah.
- Sembunyikan ditolak bila kategori dipakai tagihan rutin aktif. Pesan menyebut nama tagihannya, mis.
  "Dipakai di tagihan rutin: Listrik, WiFi. Ganti kategorinya dulu."
- Budget yang memakai kategori tersembunyi tidak diblokir (tidak menghasilkan transaksi).
- Butuh internet, sama seperti Tambah kategori sekarang. Optimistic concurrency lewat `version`.

## Non-goals

- Hapus permanen.
- Gabung dua kategori / pindahkan transaksi antar kategori.
- Impor riwayat Google Sheet.
- Ikon / warna kategori, sub-kategori, urutan manual.

## Approaches

Dipertimbangkan:
1. **RPC server baru untuk ubah / sembunyikan / tampilkan + layar daftar** — dipilih. Satu sumber kebenaran,
   laporan kedua anggota sama, nama baru tersebar lewat sync yang sudah ada.
2. Nama alias lokal di HP — ditolak: laporan dan CSV kedua anggota berbeda, hilang saat reinstall.
3. Memakai `archive_category` yang ada — ditolak: aturan pemiliknya tidak cocok (kategori bawaan dan
   kategori keluarga pasangan tidak bisa disembunyikan).

## Yang diserahkan ke builder

- Bentuk RPC (satu `update_category` dengan patch `{name, necessityType, active}` atau beberapa fungsi),
  dengan `expected_version`. `archive_category` lama boleh dibiarkan atau diganti.
- `list_categories` perlu bisa mengembalikan kategori tersembunyi untuk layar kelola (mis. parameter
  `include_inactive`), sementara pemilih kategori di form tetap hanya aktif.
- Penandaan kunci "Gaji" / "Biaya kredit" (kolom baru mis. `locked`, atau cek nama + `system_category`);
  "Biaya kredit" bisa dibuat oleh `credit_finance_category` dengan `system_category = false`, jadi kunci
  tidak boleh hanya bergantung pada `system_category`.
- Pesan error dalam Bahasa Indonesia, mengikuti pola `SheetError` yang ada.
- Tes pgTAP untuk izin (household vs private, anggota lain), kunci, nama kembar, blokir tagihan rutin;
  widget test untuk layar.
- Migration baru → **tidak di-deploy ke produksi tanpa persetujuan user**.
