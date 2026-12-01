# Desain: Ubah Transaksi

Tanggal: 1 Desember 2026 · Status: pendekatan A dipilih product owner; dokumen menunggu persetujuan. Tidak dideploy ke production tanpa izin.

## Maksud
Product owner dan Asqa mencatat transaksi tiap hari. Kesalahan yang paling sering terjadi:
- **nominal** salah;
- **tanggal** salah, biasanya karena transaksi baru dicatat esok harinya dan tanggal "hari ini" lupa diganti.

Saat ini perbaikannya hanya bisa lewat "Koreksi transaksi", dan alurnya punya beberapa masalah:
- tersembunyi di tekan-lama;
- hanya bisa mengubah nominal dan keterangan;
- alasan wajib diisi, dan kalau kosong, sheet tertutup diam-diam tanpa menyimpan;
- membatalkan transaksi caranya mengetik nominal 0.

Product owner memilih "ubah transaksi penuh": transaksi yang sudah tercatat bisa diubah seperti saat mencatat.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan**
  1. Ketuk transaksi Pemasukan/Pengeluaran lalu pilih **Ubah**. Yang bisa diubah: nominal, tanggal, kategori, dompet, keterangan.
  2. Transaksi bisa dipindah ke tanggal lain, dan laporan, anggaran, serta periode ikut pindah ke tanggal baru.
  3. Alasan perubahan **opsional**.
  4. Ada aksi terpisah **Hapus transaksi**, menggantikan "nominal 0".
  5. Tetap jalan offline lewat antrean yang sama, dan pasangan melihat hasilnya setelah sinkron.
  6. Riwayat nilai lama tetap bisa dilihat. Sheet riwayat "Dikoreksi" yang sudah ada tetap dipakai.
- **Non-tujuan**
  - Mengubah transfer.
  - Memindah Pribadi ↔ Keluarga.
  - Mengubah pembayaran tagihan kredit (lihat Batasan).
  - Mengubah transaksi yang belum terkirim. Untuk ini sudah ada alur Ubah/Buang untuk transaksi gagal, dan transaksi yang masih menunggu kirim tetap mendapat pesan "tunggu terkirim".
- **Anti-tujuan**
  - Saldo dompet salah setelah ubah, misalnya pindah dompet tapi saldo lama tidak kembali.
  - Muncul baris ganda di daftar.
  - Transaksi pasangan bisa diubah padahal pemanggil tidak berhak.
  - App 0.1.0 yang sudah terpasang rusak.

## Pendekatan
1. **Ganti di belakang layar: reversal + pengganti (dipilih product owner).** `correct_transaction` yang sudah ada diperluas.
   - Transaksi asli dibalik (REVERSAL) di **tanggal aslinya**.
   - Pengganti dibuat dengan nilai baru di **tanggal baru**.
   - Daftar sudah melipat rantai ini menjadi satu baris "Dikoreksi" (`foldForDisplay`).
   - Antrean offline, sinkron, dan riwayat tidak perlu desain baru.
2. Timpa langsung, dengan nilai lama hanya di audit log. **Ditolak**: sinkron offline, saldo, dan HP pasangan harus dirombak, ada risiko bentrok kalau dua orang mengubah transaksi yang sama, dan manfaatnya tidak terlihat oleh pengguna.

## Desain

### Server: migration `202612010007_edit_transaction.sql`
`create or replace function public.correct_transaction(payload jsonb)`. Payload tetap kompatibel.

- **Field baru (opsional)**
  - `transactionDate`: tanggal pengganti. Bawaan: `correctionDate` kalau ada, kalau tidak, tanggal asli.
- **Field lama yang tetap berlaku**
  - `correctedAmount`: 0 artinya hapus.
  - `description`: kosong artinya pakai yang lama.
  - `walletId` / `categoryId`: kosong artinya pakai yang lama.
  - `correctionDate`: masih diterima dari app lama.
  - `reason`: sekarang **opsional**. Kalau kosong, disimpan `null` atau teks bawaan. Pilihan builder; yang tampil di riwayat harus tetap terbaca.
- **Tanggal REVERSAL selalu `original.transaction_date`.** Membalik di tanggal lain membuat total periode lama salah. Kunci periode sudah dihapus (`202612010004`), jadi tidak perlu ditolak.
- **Jenis yang diizinkan hanya `INCOME`/`EXPENSE`.** `BILL_PAYMENT` ditolak `VALIDATION_ERROR`.
  - Bug yang sudah ada: transaksi ini punya dua ledger entry (debit dompet kas, kredit dompet kartu) dan terkait `credit_payments` serta alokasi cicilan.
  - Fungsi sekarang hanya membalik `limit 1` entry, jadi saldo dan tagihan jadi salah.
  - Memperbaiki pembayaran tagihan harus lewat menu Kredit dan di luar lingkup ini.
- **Validasi dompet/kategori baru** memakai aturan yang sama dengan `post_transaction`. Ini **belum ada sama sekali** di versi sekarang.
  - Dompet harus satu household, aktif, bukan `CREDIT_CARD`/`PAYLATER`, dan milik pemanggil atau dompet bersama.
  - Kategori harus satu household, aktif, `direction` sama dengan jenis transaksi, cocok dengan cakupan, dan bukan milik pribadi orang lain.
  - Dompet/kategori yang **tidak diubah** (sama dengan yang lama) boleh dipakai meski sudah nonaktif, supaya mengubah nominal transaksi lama tidak gagal.
- **Hak akses tetap.** Pemilik transaksi, atau siapa pun anggota kalau cakupannya `HOUSEHOLD`. Status asli harus `POSTED`.
- **Pemilik tidak berpindah** (keputusan builder/Claude).
  - Pengganti memakai `owner_id = original.owner_id`, dan `created_by = actor` mencatat siapa yang mengubah. Versi sekarang memindah kepemilikan ke pengubah. Kalau Ubah dipakai harian, transaksi suami bisa diam-diam menjadi milik istri, lalu pengecekan khusus pemilik (`reverse_transaction`, unggah lampiran) ikut berpindah.
  - Validasi "dompet milik ... atau dompet bersama" dicek terhadap **pemilik asli**. Jadi pasangan yang memperbaiki transaksi keluarga hanya bisa memindahkannya ke dompet pemilik atau dompet bersama, bukan ke dompet pasangan itu sendiri.
  - Semua dompet sudah selalu terlihat pasangan (`202612010003`), jadi form selalu bisa menampilkan dompet yang terisi.
  - Di lokal, baris pengganti memakai `ownerUserId` milik pengguna yang sedang masuk (pemilik antrean), tapi `isOwner` mengikuti baris asli.
- **Lampiran ikut pindah** (keputusan builder/Claude).
  - Dalam transaksi yang sama, `correct_transaction` mengarahkan ulang `transaction_attachments.transaction_id` dari asli ke pengganti. Path objek storage tidak perlu dipindah, cukup baris lampirannya, asalkan RLS storage membaca lewat baris lampiran. Kalau RLS storage memakai path, builder memilih cara aman lain dengan hasil yang sama: "Lampiran" pada transaksi yang sudah diubah tetap menampilkan semua bukti lamanya.
  - Kalau Hapus (nominal 0), lampiran tetap di transaksi asli.
  - Tes pgTAP: lampiran terlihat di pengganti setelah ubah.
- **Aturan yang tidak berubah**
  - Idempotensi tetap (`CORRECT_TRANSACTION` + `clientReferenceId` + hash payload).
  - Audit log tetap, ditambah `before_value` berisi nilai lama (nominal, tanggal, dompet, kategori, keterangan).
  - Kunci dana (`LOCKED_FUNDS_IN_USE`) tetap berlaku lewat trigger yang ada.
- **Tes pgTAP baru** `supabase/tests/edit_transaction.sql`:
  - ubah nominal, tanggal, dompet, kategori;
  - REVERSAL ada di tanggal lama dan pengganti di tanggal baru;
  - saldo kedua dompet benar setelah pindah dompet;
  - hapus (nominal 0);
  - alasan kosong diterima;
  - `BILL_PAYMENT` ditolak;
  - dompet/kategori asing ditolak;
  - pasangan tidak bisa mengubah transaksi pribadi;
  - idempotensi;
  - payload app lama (hanya `correctionDate`) masih jalan.

### App
- **`LocalFinanceWriter.recordCorrection`** diperluas menjadi `recordEdit`.
  - Nama boleh tetap. Pilihan builder.
  - Parameter: `amount`, `transactionDate`, `walletId`, `categoryId`, `description`, `reason` (opsional).
  - Baris pengganti lokal memakai nilai baru, termasuk tanggal, dompet, dan kategori beserta nama tampilannya, supaya daftar dan saldo tertunda langsung benar.
  - `pendingBalanceDelta` harus mengurangi dompet lama dan menambah dompet baru.
  - Payload dikirim lengkap.
- **`recordDelete`** (nominal 0) membuat penanda REVERSAL seperti sekarang. Alasan opsional.
- **UI** di `finance_home_page.dart`:
  - Ketuk transaksi normal atau "Dikoreksi" yang boleh diubah membuka **sheet aksi**: **Ubah**, **Lampiran**, dan untuk "Dikoreksi" **Lihat riwayat**, lalu **Hapus transaksi**.
  - Tekan-lama dibiarkan sebagai jalan pintas ke Ubah.
  - Transaksi yang tidak boleh diubah (transfer, pembayaran tagihan, pribadi pasangan) tetap langsung ke lampiran/riwayat seperti sekarang.
  - **Ubah** membuka form yang sama dengan "Tambah transaksi", diisi nilai lama.
    - Pilihan jenis (Pemasukan/Pengeluaran) dan cakupan (Pribadi/Keluarga) tidak bisa diubah: dikunci atau disembunyikan.
    - Ada kolom "Alasan (opsional)".
    - Judul "Ubah transaksi", tombol "Simpan perubahan", snackbar "Perubahan disimpan."
  - **Hapus transaksi** membuka dialog konfirmasi "Hapus transaksi?" dengan kolom alasan opsional. Snackbar "Transaksi dihapus." Di daftar tetap tampil dicoret seperti "dibatalkan" sekarang.
  - Kalau transaksi belum terkirim: pesan `waitForSync` seperti sekarang.
  - HintBox lama ("reversal dan pengganti yang dapat diaudit") diganti kalimat sederhana: "Nilai lama tetap tersimpan di riwayat."
- **`foldForDisplay`**
  - Pengganti dengan tanggal baru harus muncul di posisi tanggal baru dan dihitung di periode tanggal baru.
  - REVERSAL tetap tidak tampil.
  - Perlu tes untuk pindah tanggal lintas periode/bulan.
- **Tes Flutter**
  - writer: nilai baru, saldo tertunda dua dompet, payload;
  - sheet aksi;
  - form Ubah terisi nilai lama;
  - alasan kosong tersimpan;
  - Hapus;
  - tidak ada tombol Ubah untuk transfer/pembayaran tagihan;
  - folding lintas tanggal.

## Batasan
- Satu set perubahan = satu migrasi baru. **Tidak dideploy ke production** sebelum product owner menyetujui.
- Berkas CRLF: edit dengan Edit tool atau skrip yang menormalkan `\r\n`.
- App 0.1.0 tetap harus bisa memanggil `correct_transaction` dengan payload lamanya. Satu-satunya perubahan perilaku: koreksi `BILL_PAYMENT` ditolak, karena memang merusak data.

## Diserahkan ke builder
- Teks `reason` saat kosong (`null` atau teks bawaan).
- Nama method writer.
- Cara mengunci jenis/cakupan di form (disembunyikan atau dinonaktifkan).
- Struktur `before_value` di audit log.
