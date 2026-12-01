# Desain: Belanja dan bayar kredit dari "Catat transaksi"

Tanggal: 2 Desember 2026 · Status: pendekatan A dan mockup disetujui product owner. Tidak dideploy ke production tanpa izin.

Mockup: branch `docs/credit-unified-mockup` (16fa6ef), `docs/mockup/index.html` → Peta layar, grup "Usulan".

## Maksud
Sekarang ada dua tempat untuk mencatat:
- transaksi biasa lewat **Catat transaksi**;
- belanja dan bayar kartu kredit/PayLater lewat tab **Kredit**.

Product owner ingin semua catatan uang masuk dari satu form. Tab Kredit tetap menjadi tempat untuk memantau tagihan, cicilan, limit, refund, rekonsiliasi, dan mengelola akun. Alasan fitur kredit dibuat terpisah (pemakaian dan utang terpantau) tetap berlaku. Yang berubah hanya pintu masuknya.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan**
  1. **Pengeluaran:** pilihan "Bayar pakai" menampilkan grup *Dompet* dan grup *Kartu kredit & PayLater*.
     - Saat memilih kartu, muncul sisa limit, Cicilan (Bayar penuh, 2–36 bulan), dan Biaya/bunga (opsional).
     - Muncul juga pratinjau cicilan, atau info "masuk tagihan berikutnya" untuk bayar penuh.
     - Datanya dikirim ke `post_credit_purchase`.
  2. **Transfer:** pilihan "Ke" menampilkan grup *Bayar tagihan kredit*, berisi akun yang utangnya > 0.
     - Nominal otomatis terisi **tagihan tercetak yang belum lunas** (keputusan product owner), dan tombol utama berubah jadi "Bayar".
     - Datanya dikirim ke `pay_credit_bill`.
  3. Tombol **Belanja** dan **Bayar** di tab Kredit membuka form Catat transaksi yang sama, dengan isian awal: akun dipilih, atau tujuan bayar dipilih. Sheet belanja/bayar lama di `credit_page.dart` dihapus.
  4. Belanja kredit tetap bisa disimpan saat **offline** (sudah ada antrean `pending_mutations`). Bedanya, baris "Belum terkirim" langsung tampil di daftar Transaksi lalu diadopsi saat terkirim, sehingga tidak muncul baris ganda.
  5. Bayar tagihan **wajib online**. Saat offline, form menampilkan peringatan dan penyimpanan ditolak dengan pesan yang jelas.
- **Non-tujuan**
  - Bayar tagihan saat offline.
  - Mengubah atau menghapus belanja/bayar kredit lewat Ubah. Pembatalan tetap lewat Refund di tab Kredit, sesuai yang sudah dijaga `canEditTransaction` di `feat/edit-transaction`.
  - Impor CSV kredit (tetap di tab Kredit).
  - Pemasukan ke kartu.
  - Transfer dari kartu (tarik tunai).
  - Perubahan RPC kredit. Satu-satunya migrasi adalah perbaikan nama kartu Keluarga di `sync_pull` (lihat Rancangan).
- **Anti-tujuan**
  - Belanja kredit mengurangi saldo dompet biasa.
  - Bayar tagihan dihitung sebagai pengeluaran (belanjanya sudah dihitung).
  - Baris ganda setelah sinkron.
  - Kartu orang lain bisa dipakai padahal server akan menolak.
  - Form transaksi biasa jadi lebih lambat atau rusak saat cache kredit kosong.

## Batasan (dari kode)
- **Akun kredit tidak ada di cache dompet.** `list_wallets` tidak memuat dompet kredit (lihat `_knownWalletIds` di `finance_home_page.dart`). Sumber akun untuk form adalah tabel lokal `local_credit_accounts`, yang diisi oleh `CreditService.dashboard()`. Isinya payload `list_credit_accounts`: `id`, `walletId`, `accountType`, `scope`, `accountName`, `creditLimit`, `outstanding`, `remainingLimit`, `statementDay`, `dueDay`, `status`, `isPrimaryHolder`.
- **Cache kredit baru terisi setelah tab Kredit dibuka.** Form harus ikut menyegarkannya:
  - panggil `dashboard()` di latar saat form dibuka, kalau online;
  - kalau cache kosong, grup kartu disembunyikan tanpa error;
  - `dashboard()` mengganti cache per rumah tangga (hapus lalu isi) supaya akun yang diarsipkan atau tidak lagi bisa diakses hilang dari form (keputusan builder check).
- **Hak akses server** (`post_credit_purchase`, `pay_credit_bill`):
  - akun `PRIVATE` hanya untuk `primary_holder`;
  - akun `HOUSEHOLD` untuk semua anggota aktif;
  - `list_credit_accounts` hanya mengembalikan akun yang memenuhi aturan ini, jadi semua akun ACTIVE di cache boleh ditawarkan.
- **Cakupan terkunci:**
  - akun `HOUSEHOLD` → Keluarga (server memaksa `HOUSEHOLD`);
  - PayLater → Pribadi;
  - kartu pribadi → bebas, tapi kategori Keluarga wajib untuk cakupan Keluarga (validasi server `category scope`).
- **Sumber bayar tagihan** harus dompet non-kredit. Kalau akun kredit `PRIVATE`, hanya pemegangnya yang boleh membayar.
- Hasil `post_credit_purchase` memuat `aggregateId`, yaitu id baris pengeluaran utama. Biaya/bunga menjadi aggregate kedua (`feeAggregateId`, kategori biaya keuangan) yang masuk lewat `sync_pull`.
- `SyncEngine._serverIdOf` belum mengenal `post_credit_purchase`, sehingga baris lokal belum bisa diadopsi.

## Pendekatan
1. **A: kartu masuk pilihan dompet di form yang ada (dipilih).** Tetap tiga jenis transaksi, dengan field tambahan kontekstual. Cara pikirnya sama seperti di Sheet: pilih bayar pakai apa.
2. B: jenis keempat "Kredit". Ditolak karena tombol pilihan jenis jadi sesak dan pengguna harus ingat untuk pindah jenis.
3. C: memilih kartu lalu membuka sheet kredit lama. Ditolak karena menghasilkan dua tampilan dan dua alur.

## Rancangan
### Form (`_showTransactionDialog`, `finance_home_page.dart`)
- Nilai dompet kredit di dropdown memakai `walletId` akun kredit. Peta `walletId → akun` diambil dari cache. Pilihan kredit **hanya** muncul untuk Pengeluaran baru, tidak di Ubah/resubmit.
- Saat jenis berganti ke Pemasukan atau Transfer dan yang terpilih adalah kartu, dompet kembali ke dompet pertama.
- Field kredit (sesuai mockup):
  - kotak "Sisa limit <akun>" (`remainingLimit`);
  - peringatan non-blokir kalau nominal > sisa limit;
  - Cicilan 1–36 (1 = "Bayar penuh");
  - Biaya/bunga (default 0);
  - pratinjau cicilan memakai `_InstallmentPreview` yang dipindah ke file bersama.
- Cakupan: lihat "Cakupan terkunci". Pilihan yang tidak boleh disembunyikan, dan ada HintBox yang menjelaskan alasannya.
- Tujuan Transfer:
  - grup ketiga "Bayar tagihan kredit" berisi akun ACTIVE dengan `outstanding` > 0;
  - saat dipilih, form memanggil `CreditService.bills(accountId)` (online; bayar memang wajib online);
  - **tagihan tercetak** = jumlah `outstanding` dari tagihan berstatus `OPEN`, `PARTIALLY_PAID`, atau `OVERDUE`; jatuh tempo = `dueDate` paling awal di antaranya;
  - kotak info: "Tagihan tercetak · jatuh tempo <tanggal>" dengan nominalnya, plus baris kecil "Total utang <outstanding akun>";
  - nominal terisi tagihan tercetak; kalau nol (belum ada tagihan tercetak), nominal kosong;
  - saat memuat tagihan gagal karena offline, perlakukan sebagai offline (lihat di bawah); keterangan default "Bayar tagihan <akun>", HintBox alokasi + butuh koneksi, label tombol "Bayar";
  - kalau `connectivity` offline (pakai sinyal yang sudah dipakai sync status), muncul peringatan merah dan simpan ditolak "Bayar tagihan butuh koneksi. Coba lagi saat online.".
- Tanggal bayar mengikuti field tanggal di form. `pay_credit_bill` sudah menerima `paymentDate`, sedangkan sheet lama selalu memakai hari ini.
- Validasi lain mengikuti form sekarang: nominal > 0, kategori wajib untuk pengeluaran. Batas atas bayar dicek server (`CREDIT_OVERPAYMENT`); pesan galatnya dipetakan ke "Pembayaran melebihi sisa tagihan.". Klien tidak memakai `outstanding` cache untuk menolak.

### Penyimpanan
- **Belanja kredit:** method baru di `LocalFinanceWriter` (mis. `recordCreditPurchase`):
  - dalam satu transaksi DB, tulis baris `local_transactions` (kind `EXPENSE`, `walletId` = dompet kredit, kategori, cakupan, `PENDING_SYNC`) dan `pending_mutations` dengan operasi `post_credit_purchase`;
  - payload persis seperti `CreditService.postPurchase` sekarang, dengan `clientReferenceId` = referensi mutasi;
  - sync engine mengirimnya seperti mutasi lain;
  - `_serverIdOf('post_credit_purchase')` mengembalikan `result['aggregateId']`, sehingga baris diadopsi oleh `sync_pull`;
  - kalau server menolak, baris tampil "Gagal" dengan aksi Buang. "Ubah" untuk resubmit tidak ditawarkan untuk baris kredit, karena form resubmit tidak membawa cicilan.
- **Saldo tampilan:** dompet kredit tidak ada di daftar dompet, jadi `walletsWithPending` tidak terpengaruh. Sisa limit di form memakai nilai cache. Penyesuaian optimistis untuk pending tidak wajib.
- **Bayar tagihan:** tetap memanggil `CreditService.payBill` langsung (online), lalu memicu `requestSync()` supaya baris transfernya muncul. Tidak ada antrean.
- `CreditService.postPurchase` versi lama (fallback antrean tanpa baris lokal) dihapus. Semua belanja lewat jalur baru.

### Tab Kredit (`credit_page.dart`)
- Tombol Belanja/Bayar memanggil form Catat transaksi dengan isian awal (akun/tujuan).
- Form perlu bisa dibuka dari luar `FinanceHomePage`. Fungsi form dipindah ke widget/fungsi yang bisa dipanggil dari kedua halaman, atau `CreditPage` memanggil callback. Pilihan caranya diserahkan ke builder.
- `_showPurchase`, `_showPayment`, dan `_InstallmentPreview` di `credit_page.dart` dihapus atau dipindah.
- Setelah simpan, tab Kredit memuat ulang dashboard.

### Daftar transaksi
- Subjudul belanja kredit: nama akun + " · cicilan Nx" kalau tenor > 1. Data tenor tidak ada di baris transaksi; kalau tidak tersedia, cukup nama akun.
- Bayar tagihan: `pay_credit_bill` menulis kind `BILL_PAYMENT` tanpa baris `transfers`, jadi `counterpartWalletName` selalu null. Subjudul tetap nama dompet sumber; keterangan default "Bayar tagihan <akun>" sudah menyebut kartunya. Tanpa perubahan server.
- **Nama kartu Keluarga (migrasi baru, keputusan product owner):** `sync_pull` sekarang menyembunyikan nama dompet kredit milik orang lain sebagai "Kredit pribadi" tanpa melihat cakupan akun. Diubah: dompet kredit yang akunnya `HOUSEHOLD` tampil dengan nama dan id aslinya untuk semua anggota; akun `PRIVATE` milik orang lain tetap "Kredit pribadi". Migrasi `202612020002_credit_household_name.sql` (`create or replace` fungsi yang sama) + uji pgTAP. Deploy production hanya dengan izin product owner.
- **Antrean lama:** mutasi `post_credit_purchase` dari kode lama (tanpa baris lokal) dibiarkan; tetap terkirim seperti sebelumnya dan barisnya muncul setelah pull.
- **Gagal kirim:** `failed_transaction_sheet.dart` saat ini menawarkan Ubah untuk setiap EXPENSE gagal; baris belanja kredit hanya mendapat Buang.

## Diserahkan ke builder
- Cara memindahkan form supaya bisa dipanggil dari tab Kredit.
- Cara membaca status online untuk bayar tagihan: boleh dengan mencoba RPC lalu menampilkan pesan offline kalau `_looksOffline`, asal pesannya sesuai di atas.
- Bentuk pratinjau cicilan, cukup mengikuti `_InstallmentPreview` yang ada.

## Pengujian
- Widget test form:
  - kartu muncul hanya untuk Pengeluaran;
  - cakupan terkunci untuk PayLater dan kartu keluarga;
  - tujuan bayar tagihan mengisi nominal;
  - offline menolak bayar;
  - cache kosong tidak menampilkan grup kartu.
- Unit test writer: belanja kredit menulis baris lokal + mutasi `post_credit_purchase` dengan payload benar.
- Unit test sync engine: adopsi memakai `aggregateId`.
- Uji yang ada (credit page, transactions tab) diperbarui.
- `flutter analyze` dan seluruh `flutter test` harus lulus.
