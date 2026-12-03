# Bayar sekaligus + tagihan rutin berjenis transfer — rancangan

Tanggal: 3 Desember 2026. Status: menunggu persetujuan product owner.

## Tujuan dan alasan

Saat gajian, product owner membayar beberapa pos tetap di hari yang sama (data Sheet:
tanggal 25–27 transfer ke Asqa Rp2 jt, tunai ke Ibu Rp1–1,5 jt, Mba Vinca Rp600 rb;
tanggal 10–12 Asqa membayar Mamah dan Vinca). Hari ini tiap pos harus dikonfirmasi satu per satu
di Tagihan rutin, dan transfer ke Asqa tidak bisa dibuat sebagai tagihan rutin sama sekali.
Tujuan: pos tetap dibuat sekali, lalu dibayar semuanya dengan satu ketukan.

Bukan fitur "Bagi gaji" terpisah. Ini jalan pintas di Tagihan rutin yang sudah ada.

## Tujuan / bukan tujuan

- Ya: tagihan rutin boleh berjenis Transfer (dompet sumber → dompet tujuan); lembar "Bayar sekaligus"
  untuk semua pos jatuh tempo; tidak ada transaksi ganda saat coba ulang.
- Bukan: eksekusi otomatis tanpa konfirmasi, template transaksi umum, pembayaran offline,
  pembagian gaji berbasis persentase.
- Anti-tujuan: satu pos gagal tidak boleh membatalkan pos lain; tidak ada uang tercatat dua kali.

## Pendekatan (keputusan: A)

- A (dipilih): perluas `recurring_obligations` dengan jenis + dompet tujuan; app mengonfirmasi tiap pos
  lewat RPC yang sudah ada, satu per satu, dengan referensi stabil per kemunculan.
- B: RPC batch atomik baru. Ditolak: semua-atau-tidak sama sekali merugikan (satu pos bermasalah
  menahan yang lain) dan menambah permukaan server.
- C: template transaksi terpisah. Ditolak: duplikasi jadwal dan pengingat yang sudah ada.

## Rancangan

### Server (satu migration, mis. `202612030001_obligation_transfer.sql`)

- `recurring_obligations`: tambah `kind` (`EXPENSE` default | `TRANSFER`) dan
  `destination_wallet_id uuid null`. `category_id` menjadi nullable. Check:
  EXPENSE → category wajib, tujuan null; TRANSFER → tujuan wajib dan ≠ `wallet_id`, category null.
- `upsert_recurring_obligation`: terima `kind` dan `destinationWalletId`, validasi di atas; tujuan
  dompet aktif milik household, bukan CREDIT_CARD/PAYLATER (sama dengan `post_transfer`).
- `confirm_obligation_payment`: jika `kind = TRANSFER` panggil `post_transfer`
  (sumber, tujuan, jumlah aktual, tanggal, deskripsi = nama tagihan); selain itu perilaku lama.
  Syarat sama dengan transfer biasa: pemanggil harus pemilik dompet sumber.
- `list_recurring_obligations`: kembalikan `kind`, `destinationWalletId`, nama dompet tujuan.
- Tagihan TRANSFER selalu `HOUSEHOLD`/`HOUSEHOLD_VISIBLE` (mengikuti `post_transfer`).
- pgTAP: validasi constraint, konfirmasi transfer menggerakkan dua dompet dan menandai PAID,
  coba ulang dengan referensi sama tidak menggandakan, bukan pemilik sumber → FORBIDDEN.

### App

- Form tagihan rutin: pilihan jenis (Pengeluaran | Transfer). Transfer menampilkan "Dompet tujuan"
  (termasuk dompet pasangan, mengikuti aturan transfer) dan menyembunyikan kategori.
- Daftar: baris transfer diberi tanda "→ nama dompet tujuan".
- Bagian "Jatuh tempo" di atas daftar: pos berstatus PENDING dengan jatuh tempo ≤ hari ini, semua
  tercentang. Tombol "Bayar N pos · Rp total".
- Lembar konfirmasi: tanggal (bawaan hari ini), nominal per pos (bawaan estimasi, bisa diubah),
  pos bisa dicoret. Jalankan berurutan; tampilkan hasil per pos. Yang berhasil keluar dari daftar,
  yang gagal tetap PENDING dengan pesan dan bisa dicoba lagi.
- Referensi stabil: `clientReferenceId` diturunkan dari kemunculan (disimpan di memori selama
  lembar terbuka, dan dihitung deterministik dari `occurrenceId` + tanggal + nominal), sehingga
  coba ulang tidak menggandakan. Ini juga memperbaiki ketukan per pos yang kini memakai uuid baru
  tiap panggilan.
- Hanya online; offline → tombol nonaktif dengan keterangan.
- Pos pribadi dan Keluarga berada di satu daftar dengan aturan izin yang sama seperti sekarang.
- Notifikasi 08:00 tidak berubah; teksnya tetap menyebut nama tagihan.

## Diserahkan ke pembangun

Tata letak lembar, copy teks Indonesia, nama berkas, pemetaan galat server ke pesan per pos.

## Keputusan Claude (bisa dibuka lagi)

- Transfer rutin selalu terlihat keluarga (mengikuti `post_transfer`).
- Tagihan transfer ke dompet pasangan diizinkan, karena transfer biasa sudah mengizinkannya.
- Tidak ada deploy sampai disetujui; migration menunggu backup + persetujuan seperti biasa.
