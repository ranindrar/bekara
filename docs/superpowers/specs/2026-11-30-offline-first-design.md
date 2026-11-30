# Desain: Bekara Offline-First (salinan lokal + sinkron otomatis)

Tanggal: 30 November 2026 · Status: draf, menunggu persetujuan product owner

## Maksud
Product owner ingin Bekara **terasa instan**: membuka tab, berpindah filter, dan menyimpan transaksi tidak perlu menunggu internet. Sekarang setiap tab memanggil RPC setiap kali dimuat (`list_transactions` hanya 50 baris terbaru, maks 200), dan sinkron harus ditekan manual di Cash Flow. Online cukup dipakai untuk menyimpan ke server dan bertukar data dengan pasangan.

Proyek ini adalah **fondasi** untuk proyek berikutnya, yaitu filter transaksi (tanggal, kategori, dompet, cakupan) dan laporan kategori bergaya Google Sheet product owner dengan grafik batang dan donat. Filter dan grafik itu dihitung dari data lokal, jadi seluruh riwayat harus ada di HP.

Skala data kecil. Sheet product owner berisi 606 baris dalam ~100 hari (~6 transaksi/hari). Untuk dua orang, itu ~4.500 transaksi/tahun, sekitar 2 MB/tahun di SQLite.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan**
  - Semua transaksi yang boleh dilihat pengguna tersimpan di HP. Tab Beranda, Transaksi, dan Dompet membaca dari lokal.
  - Catat, transfer, dan koreksi langsung tersimpan di HP lalu dikirim di latar belakang.
  - Sinkron otomatis tanpa tombol.
  - Review/Kunci periode dan auto-lock dihapus.
- **Non-tujuan (tahap ini)**
  - Kredit, Cash Flow (budget, kunci dana, tagihan rutin), Laporan lama, import CSV, dan lampiran tetap online seperti sekarang.
  - Notifikasi real-time saat pasangan mencatat. Perubahan pasangan muncul di sinkron berikutnya.
  - Filter dan grafik, yang menjadi proyek kedua.
  - iOS.
- **Anti-tujuan**
  - Saldo di HP diam-diam berbeda dari server tanpa tanda.
  - Data privat pasangan (`PRIVATE_FULL`, atau detail `PRIVATE_SUMMARY`) tersimpan di HP pengguna lain.
  - Transaksi yang belum terkirim hilang tanpa peringatan (saat keluar akun, ganti akun, atau update app).
  - Transaksi tercatat dobel karena dikirim ulang.
  - Aturan keuangan (saldo, validasi) ditulis ulang di Dart.

## Pendekatan
1. **Salinan lokal + sinkron latar belakang (dipilih).** HP menyimpan baris transaksi persis seperti yang diizinkan server untuk dilihat (sudah dimasking). Semua tulis masuk antrean lokal lalu dikirim lewat RPC yang sudah ada. Server tetap memvalidasi dan menghitung saldo resmi. Pendekatan ini memakai fondasi yang sudah ada: `pending_mutations`, `client_reference_id` yang idempoten, dan cursor `sync_changes`.
2. Ledger lengkap di HP, dengan HP yang menghitung saldo dan validasi. Ditolak: aturan keuangan harus ditulis dua kali (Dart dan SQL), dan kalau keduanya tidak sama, saldo berbeda tanpa ketahuan.
3. Cache hasil per layar (tampilkan hasil lama lalu muat ulang). Ditolak: filter atau rentang yang belum pernah dibuka tetap menunggu server, jadi tidak memenuhi tujuan "instan".

## Keputusan product owner
- Pendekatan 1.
- **Review → Kunci periode dihapus**, termasuk auto-lock. Alasannya, desain awal mengikuti sistem akuntansi yang tidak dibutuhkan untuk pemakaian keluarga. Semua transaksi lama boleh dikoreksi kapan saja.
- Tanggal mulai periode tetap ada: dipakai untuk Budget dan sebagai pilihan cepat "Periode ini" di filter proyek kedua.
- Laporan proyek kedua mengikuti sheet product owner, dengan grafik batang dan donat.
- **Koreksi tampil sebagai satu baris dengan nilai terbaru**, diberi tanda "dikoreksi". Riwayatnya (nilai lama dan alasan) bisa dilihat dengan mengetuk baris itu, mirip mengedit sel di sheet. Di server tetap tercatat asli, pembalik, dan pengganti.
- **Data production di-reset total pada 30 Nov 2026** atas permintaan product owner, karena masih tahap pengembangan: semua tabel public dan semua akun auth dihapus. Backup ada di `D:\Project\Bekara-backups\2026-11-30-pre-reset\`. Bucket `app-releases` dipertahankan.

## Temuan yang memengaruhi desain
- **Sebelum reset, production punya 22 periode `LOCKED`** (Jan–Nov 2026, semuanya dari auto-lock). Trigger `transaction_period_guard` (`assert_period_open`) menolak insert atau update transaksi bertanggal di periode terkunci, dan mengunci sendiri periode yang `auto_lock_on`-nya sudah lewat. Setelah reset tidak ada periode tersisa, tapi trigger itu akan mengunci lagi. Tanpa migration ini, **riwayat sheet (Mei–Agu 2026) tidak bisa diimpor**, dan transaksi offline bertanggal lama akan ditolak.
- Pembalik dan koreksi terhubung ke transaksi asli lewat `transaction_aggregates.reversal_of_id` / `correction_of_id`. `list_transactions` saat ini menampilkan asli (`REVERSED`), pembalik, dan pengganti sebagai baris terpisah.
- `list_transactions` hanya mengembalikan sisi pengirim (DEBIT) dari transfer, sehingga dompet penerima tidak terlihat.
- `sync_changes` hanya berisi penanda (entity, id, operasi). Isinya tidak ada. Trigger perubahan hanya ada di tabel induk (`transaction_aggregates`, `wallets`, `categories`, …), tidak di `ledger_entries`.
- `sync_changes(...)` menyaring transaksi yang tidak boleh dilihat, tapi **tidak mengirim TOMBSTONE** untuk transaksi yang kemudian menjadi tidak terlihat. Saat ini aman karena isi tidak disimpan. Dengan salinan lokal, ini harus ditangani.
- Tampilan transaksi pasangan bergantung pada visibilitas dompet (`wallet_visible_to_me`). Kalau visibilitas dompet diubah, baris lama ikut berubah tampilannya padahal transaksinya sendiri tidak berubah.
- Saat ganti akun, `claimLocalData` menghapus cache dan antrean milik akun sebelumnya. Transaksi yang belum terkirim hilang tanpa peringatan.
- Drift sekarang ada di schema v4. Tabel `local_wallets` sudah ada, tapi belum dipakai sebagai sumber tampilan.

## Desain

### Server (satu migration baru)
- **Hapus kunci periode:** drop trigger `transaction_period_guard`. Buka semua periode `LOCKED` (`status = 'OPEN'`, `locked_at/locked_by` dikosongkan, `version + 1`). Fungsi `review_period`, `lock_period`, dan `auto_lock_due_periods` dihapus atau dibuat tanpa efek, dan pemeriksaan `PERIOD_LOCKED` lain (mis. di cash-flow planning) ikut dihapus. Kolom dan enum dibiarkan supaya app versi lama tidak rusak. pgTAP yang menguji kunci periode diganti dengan tes "transaksi bertanggal lama diterima".
- **RPC tarik isi:** `sync_pull(cursor_value, result_limit)` mengembalikan halaman perubahan berikut **isinya**:
  - TRANSACTION: satu baris per transaksi, dengan **aturan masking yang sama** dengan `list_transactions` (siapa boleh melihat field apa). Isinya ditambah `client_reference_id` (untuk pemilik), `wallet_id`/`category_id` bila terlihat, `privacy`, `owner_id`, `status`, `reversal_of_id`, `correction_of_id`, `updated_at`, dan `version`. **Transfer membawa dompet asal dan dompet tujuan** (id dan nama, masing-masing dimasking sesuai visibilitas dompet), supaya filter dompet di proyek kedua menemukan transfer masuk.
  - WALLET dan CATEGORY: baris seperti `list_wallets`/`list_categories`, termasuk saldo dompet.
  - `TOMBSTONE` untuk entitas yang dinonaktifkan, **atau yang tidak lagi boleh dilihat pengguna ini**. Transaksi `REVERSED` **bukan** TOMBSTONE. Asli, pembalik, dan pengganti semuanya dikirim apa adanya, dan HP yang menggabungkannya untuk tampilan (lihat "Koreksi dan pembatalan").
  - Halaman berikutnya ditandai `nextCursor` dan `hasMore`.
- **Perubahan yang mengubah tampilan baris lain** (visibilitas dompet, nama dompet atau kategori) harus membuat baris transaksi terdampak terkirim ulang. Cara yang disarankan: trigger pada `wallets`/`categories` mencatat ulang `sync_changes` untuk transaksi terkait. Alternatif yang boleh dipilih builder: server menandai "full resync" dan app mengunduh ulang semuanya.
- **Unduhan awal:** `sync_pull` dengan cursor 0 harus mengembalikan seluruh riwayat yang terlihat, bukan hanya baris yang punya entri `sync_changes`. Data production lama mungkin dibuat sebelum trigger ada. Pilihan builder: snapshot di halaman pertama, atau RPC `sync_snapshot` terpisah yang mengembalikan cursor saat ini.
- Saldo dan `dashboard_summary` tetap dihitung server dan ikut diambil saat sinkron.
- RPC tulis yang ada (`post_transaction`, `post_transfer`, `correct_transaction`, `reverse_transaction`, `create_wallet`, `create_category`, …) **tidak berubah**. Semuanya sudah idempoten lewat `client_reference_id`.

### HP (Drift schema v5)
- Tabel baru `local_transactions`: id server (nullable selama belum terkirim), `client_reference_id`, tanggal, jenis, cakupan, privasi, nominal, arah, wallet/kategori (id dan nama tampilan, sesuai masking server), deskripsi, `is_owner`, status (`POSTED`/`REVERSED`), `sync_state` (`SYNCED` / `PENDING` / `FAILED`), pesan galat, `server_version`. Diberi indeks pada tanggal, kategori, dan dompet untuk filter proyek kedua.
- `local_wallets` dan `local_categories` diisi dari `sync_pull`. Tabel `local_dashboard` (satu baris) menyimpan ringkasan Beranda dan waktu sinkron terakhir.
- **Tulis (optimistic):** form Catat menulis baris `local_transactions` (`PENDING`) dan `pending_mutations` dalam satu transaksi Drift, lalu memicu sinkron. Koreksi atau pembatalan transaksi yang sudah `SYNCED` juga masuk antrean. Koreksi untuk baris yang masih `PENDING` tidak diizinkan; pengguna diminta menunggu sampai terkirim. (Catatan: bug tanggal koreksi yang sudah diketahui tidak termasuk proyek ini.)
- **Koreksi dan pembatalan** (keputusan product owner: satu baris, nilai terbaru):
  - Semua baris server disimpan di lokal. Tampilan daftar, total, dan grafik membaca **view lokal yang menggabungkan** baris-baris itu:
    - Baris pembalik (`kind = REVERSAL`) tidak pernah tampil.
    - Baris asli yang `REVERSED` dan punya pengganti (`correction_of_id` menunjuk ke asli) tidak tampil. Penggantinya tampil di tempatnya dengan tanda "dikoreksi".
    - Baris asli yang `REVERSED` tanpa pengganti (pembatalan murni) tampil dicoret dengan label "dibatalkan" dan tidak dihitung di total. *(keputusan builder-check, bisa diubah product owner)*
  - Dengan aturan ini, total dihitung dari baris yang tampil, sehingga pembalik tidak terhitung dua kali.
  - Mengetuk baris "dikoreksi" membuka riwayatnya: rantai asli → pengganti, beserta nilai lama dan alasan.
  - **Koreksi optimistic:** saat koreksi dikirim, baris asli lokal langsung ditandai "sedang dikoreksi" dengan nilai baru (`PENDING`). Pengganti dari server dicocokkan lewat `correction_of_id` = id asli, bukan lewat `client_reference_id`, karena server membuat reference pengganti sendiri.
- **Sinkron otomatis** (`SyncService` diperluas):
  - Pemicu: app dibuka atau kembali ke depan, setelah setiap simpan, tarik-untuk-segarkan di Transaksi dan Beranda, dan koneksi kembali.
  - Urutan: push antrean, lalu pull sampai `hasMore = false`.
  - Satu sinkron berjalan pada satu waktu. Pemicu yang datang saat sinkron berjalan digabung menjadi satu putaran berikutnya.
  - Push ditolak server (galat validasi, bukan jaringan): baris menjadi `FAILED` dengan pesan berbahasa Indonesia, dan pengguna bisa **Ubah** atau **Buang**. Galat jaringan: tetap `PENDING`, dicoba lagi pada pemicu berikutnya.
  - Pull menerima baris yang `client_reference_id`-nya cocok dengan baris lokal `PENDING`: baris lokal diganti versi server dan menjadi `SYNCED`.
- **Tampilan**
  - Beranda, Transaksi, dan Dompet membaca dari Drift (stream), jadi daftar ikut berubah saat sinkron selesai.
  - Baris `PENDING` diberi tanda "belum terkirim", dan baris `FAILED` diberi tanda peringatan beserta aksinya.
  - Beranda menampilkan saldo server terakhir ditambah efek transaksi `PENDING`, dengan keterangan "diperbarui X lalu" atau "offline".
  - Tombol **Sinkronkan** di Cash Flow diganti indikator status sinkron.
  - Kredit, Cash Flow, dan Laporan tetap memanggil RPC langsung.
- **Keluar dan ganti akun:**
  - Keluar ditolak selama ada `PENDING`/`FAILED`, dengan pesan "Ada N transaksi belum terkirim…" dan pilihan untuk melihat daftarnya.
  - Sesi bisa juga berakhir tanpa keluar normal, misalnya token kedaluwarsa atau password diganti di HP lain. *(keputusan builder-check)* Antrean milik akun lama **disisihkan**, tidak dihapus: data yang bisa ditampilkan (cache) milik akun lama dibersihkan, tapi `pending_mutations` yang ditandai `owner_user_id` lama dibiarkan dan tidak pernah dikirim atas nama akun lain. Saat akun lama login lagi, antrean itu dikirim. Akun lain yang login melihat peringatan "Ada N transaksi akun lain yang belum terkirim di HP ini", dengan opsi buang setelah konfirmasi.
- **Migrasi dari app lama:** saat upgrade ke schema v5, isi `pending_mutations` yang lama tetap dikirim. Unduhan awal penuh dijalankan sekali.

### Pengujian
- **pgTAP:**
  - `sync_pull` menerapkan aturan masking yang sama dengan `list_transactions` untuk pemilik dan pasangan: field yang tersembunyi di sana juga tersembunyi di sini, termasuk kedua sisi transfer.
  - Koreksi: asli `REVERSED`, pembalik, dan pengganti terkirim dengan tautan `reversal_of_id`/`correction_of_id` yang benar.
  - `PRIVATE_FULL` milik pasangan tidak pernah muncul.
  - Transaksi yang menjadi tidak terlihat menghasilkan TOMBSTONE.
  - Mengubah visibilitas dompet mengirim ulang transaksi terkait.
  - Transaksi bertanggal di periode yang dulu `LOCKED` diterima.
- **Flutter:**
  - Simpan offline lalu online: tepat satu transaksi di server, dan baris lokal menjadi `SYNCED`.
  - Penolakan server menghasilkan `FAILED` dengan pesan.
  - Keluar diblokir saat ada antrean.
  - Pull berhalaman.
  - Beranda menghitung saldo plus pending dengan benar.
- **Manual:** dua akun di dua HP, mode pesawat, catat, nyalakan, dan pasangan melihat transaksi setelah sinkron.

### Rilis
- Migration ini **kompatibel mundur**. App lama tetap berjalan karena RPC lama tidak berubah dan hanya penguncian yang hilang. Jadi urutannya: deploy migration, lalu rilis APK lewat `tool/release.mjs`.
- Backup production (`db dump`) sebelum migration, sesuai kebiasaan proyek.

### Catatan untuk proyek kedua
- Transaksi `PRIVATE_SUMMARY` milik pasangan disimpan lokal hanya dengan nominal, jenis, tanggal, cakupan, dan pemilik, tanpa kategori, dompet, atau deskripsi. Proyek kedua yang memutuskan cara menampilkannya di laporan (mis. potongan "Pribadi pasangan"). Untuk tahap ini, field yang dikirim server sudah cukup.

## Yang diserahkan ke builder
- Bentuk persis respons `sync_pull` dan cara snapshot awal.
- Cara mengirim ulang transaksi terdampak saat dompet atau kategori berubah (trigger atau full resync).
- Detail paket deteksi koneksi (mis. `connectivity_plus`) dan penundaan percobaan ulang.
- Cara menghitung "saldo + pending" untuk transfer antar dompet sendiri.
