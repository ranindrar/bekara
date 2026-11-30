# Architecture Decision Record

## Bekara — Supabase, Offline Cache, dan Alternatif Google Spreadsheet

| Informasi | Nilai |
|---|---|
| Status | Diterima untuk implementasi awal |
| Tanggal | 4 Agustus 2026 |
| Target pengguna | Satu keluarga kecil, awalnya suami dan istri |
| Biaya operasional target | Gratis selama berada dalam batas free tier |
| Arsitektur utama | Flutter + Drift/SQLite + Supabase Free |
| Alternatif terdokumentasi | Flutter + Drift/SQLite + Google Apps Script + Google Spreadsheet |

## 1. Keputusan

Bekara menggunakan:

- Flutter untuk aplikasi mobile.
- Drift/SQLite sebagai database lokal, cache, draft, dan antrean sinkronisasi.
- Supabase Auth untuk autentikasi.
- PostgreSQL Supabase sebagai sumber kebenaran data bersama.
- Row Level Security (RLS) untuk pembatasan akses per pengguna dan household.
- PostgreSQL functions/RPC untuk operasi finansial atomik.
- Supabase Realtime hanya sebagai pemicu refresh, bukan sumber kebenaran.
- Ekspor JSON/CSV dan Google Spreadsheet sebagai backup/laporan manual.

Spring Boot, VPS, Redis, dan server aplikasi khusus tidak digunakan pada rilis pribadi awal.

## 2. Alasan

Supabase dipilih karena menyediakan database relasional, autentikasi, API, kontrol akses, dan transaksi database tanpa mengharuskan pemilik mengelola server. PostgreSQL lebih sesuai daripada spreadsheet atau database dokumen untuk ledger, transfer dua sisi, audit trail, periode terkunci, constraint, dan laporan keuangan.

Free tier adalah batas operasional, bukan jaminan permanen. Kebijakan penyedia dapat berubah. Aplikasi harus dapat mengekspor seluruh data agar migrasi tetap mungkin.

## 3. Arsitektur utama

```mermaid
flowchart TD
    APP[Flutter App] --> LOCAL[(Drift / SQLite)]
    APP --> AUTH[Supabase Auth]
    APP --> API[Supabase Data API / RPC]
    API --> PG[(Supabase PostgreSQL)]
    PG --> RLS[Row Level Security]
    PG --> FN[Financial Functions]
    PG --> RT[Realtime Change Signal]
    APP --> EXPORT[JSON / CSV / Google Sheets Export]
```

### 3.1 Tanggung jawab Flutter (offline-first, sejak 0.2.0)

- Menyimpan salinan lokal semua transaksi yang boleh dilihat pengguna (sudah dimasking server), ditambah dompet, kategori, dan ringkasan Beranda (Drift schema v5). Beranda, Transaksi, dan Dompet membaca dari salinan ini.
- Catat, transfer, koreksi, dan pembatalan ditulis dulu ke HP: baris lokal `PENDING` dan `pending_mutations` dalam satu transaksi Drift, lalu dikirim di latar belakang lewat RPC tulis yang sudah ada.
- Mengirim `client_reference_id` yang sama pada setiap percobaan ulang.
- Menggabungkan koreksi dan pembatalan untuk tampilan (fungsi murni `foldForDisplay`): baris `REVERSAL` tidak tampil, asli yang punya pengganti disembunyikan, dan pengganti tampil dengan tanda "Dikoreksi".
- Saldo Beranda = saldo server terakhir + efek transaksi yang belum terkirim. HP tidak menghitung saldo final sendiri.
- Kredit, Cash Flow, Laporan, import CSV, lampiran, rekonsiliasi, dan pembuatan dompet/kategori tetap memanggil server langsung.

### 3.2 Tanggung jawab Supabase/PostgreSQL

- Menjadi sumber kebenaran bersama.
- Memvalidasi membership dan kepemilikan data.
- Menjalankan transfer dan posting ledger dalam satu transaksi database.
- Mengirim baris transaksi yang sudah dimasking untuk salinan lokal (`sync_pull`).
- Menjaga idempotensi.
- Membentuk audit trail.
- Menghasilkan query saldo dan laporan yang konsisten.

### 3.3 Tanggung jawab Realtime

Realtime hanya memberi tahu perangkat bahwa data berubah. Setelah menerima event, perangkat tetap mengambil data kanonis dari API. Aplikasi tidak boleh menganggap event Realtime sebagai ledger final.

## 4. Model saldo yang disepakati

- Setiap wallet memiliki tepat satu pemilik pengguna.
- `personal balance` adalah total wallet aktif milik pengguna.
- `member balance` adalah saldo per masing-masing anggota.
- `shared family balance` adalah total wallet aktif dengan `is_shared = true`.
- `global household balance` adalah total seluruh wallet kas aktif milik anggota aktif.
- Semua anggota aktif dapat melihat saldo wallet anggota lain.
- Detail transaksi tetap mengikuti scope dan privacy mode.
- Transaksi pribadi dari wallet bersama mengubah personal, family, dan global balance, tetapi tidak masuk household spending.
- Household spending hanya menghitung transaksi dengan scope `HOUSEHOLD`.

Dompet kredit (`CREDIT_CARD` dan `PAYLATER`) tidak masuk saldo kas. Kewajibannya dilaporkan terpisah.

Pada Fase 3, wallet kredit merepresentasikan sisi liability pada ledger: purchase membuat balance semakin negatif dan payment membuatnya kembali menuju nol. `credit_accounts`, billing period, purchase, dan installment schedule menyediakan metadata/read model tanpa menggantikan ledger sebagai sumber kebenaran.

- PayLater selalu personal; credit card dapat personal atau household.
- Purchase pada kredit personal dapat PRIVATE atau HOUSEHOLD, tetapi account/bill tetap personal.
- Credit card household hanya menerima purchase HOUSEHOLD_VISIBLE.
- Household reserve dari kredit personal hanya membuka agregat purchase household yang belum dibayar.
- Payment mixed-scope dialokasikan pada bill/cicilan tertua lalu proporsional terhadap outstanding scope.
- PAN dan CVV tidak disimpan. Attachment berada pada private bucket dan diakses melalui signed URL singkat.

## 5. Model periode

Sistem memiliki dua konfigurasi periode:

- Periode pribadi per anggota, mengikuti siklus pendapatan anggota tersebut.
- Periode household tunggal untuk laporan bersama.

Contoh:

```text
Suami     : 25–24
Istri     : 10–9
Household : 25–24
```

Tanggal mulai periode dipakai untuk Budget dan laporan. **Review dan kunci periode dihapus** (migration `202612010004_remove_period_lock.sql`, keputusan product owner 30 Nov 2026): semua periode berstatus `OPEN`, tidak ada auto-lock, dan semua transaksi lama boleh dikoreksi kapan saja lewat reversal/pengganti. `lock_period` dan `review_period` memberi galat `FEATURE_REMOVED` untuk app lama; kolom dan enum status dibiarkan supaya app 0.1.0 tidak rusak.

## 6. Strategi offline dan sinkronisasi

### 6.1 Status lokal

- Baris `local_transactions.sync_state`: `SYNCED` (dari server), `PENDING` (belum dikonfirmasi server), `FAILED` (ditolak server; pengguna memilih **Ubah** atau **Buang**).
- Antrean `pending_mutations.sync_status`: `PENDING_SYNC` (dikirim pada sinkron berikutnya) atau `SYNC_FAILED` (ditolak). Setiap item punya `owner_user_id` dan hanya dikirim untuk akun itu.

### 6.2 Alur sinkron (`SyncEngine`)

1. Pemicu: app dibuka atau kembali ke depan, setelah setiap simpan, tarik-untuk-segarkan, tombol Muat ulang, dan koneksi kembali (`connectivity_plus`).
2. Satu sinkron berjalan pada satu waktu; pemicu yang datang saat sinkron berjalan digabung menjadi satu putaran lanjutan.
3. **Push:** antrean milik pengguna yang login, urut waktu dibuat. Galat jaringan menghentikan push (status offline, item tetap menunggu). Penolakan server menandai baris `FAILED` dengan pesan berbahasa Indonesia, lalu push lanjut ke item berikutnya. Setelah diterima, id server dari respons RPC disimpan di baris lokal.
4. **Pull:** `sync_pull` dari cursor tersimpan sampai `hasMore = false`. Cursor 0 = snapshot penuh. Baris lokal dicocokkan lewat id server, lalu `client_reference_id` milik sendiri, lalu penanda koreksi (`correction_of_id`). Dompet, kategori, dan ringkasan Beranda diganti utuh setiap halaman.

### 6.3 Keluar dan ganti akun

- Keluar ditolak selama akun punya antrean ("Ada N transaksi belum terkirim…").
- Saat akun lain login, cache dibersihkan tetapi antrean akun lama disisihkan (tidak dikirim atas nama akun baru) dan dikirim lagi saat pemiliknya login. Akun lain melihat peringatan dengan pilihan **Buang**.

### 6.4 Konflik

- Create, koreksi, dan pembatalan memakai idempotency key; pengiriman ulang setelah app ditutup paksa tidak membuat transaksi dobel.
- Payload berbeda dengan idempotency key yang sama ditolak server; karena itu **Ubah** memakai reference baru.
- Koreksi transaksi yang belum terkirim tidak diizinkan ("Tunggu sampai transaksi terkirim").
- Konflik tidak diselesaikan dengan `last write wins` untuk data finansial.

## 7. Keamanan

- Aplikasi hanya menyimpan publishable/anon key; service-role key tidak pernah ditanam di mobile.
- Semua tabel domain mengaktifkan RLS.
- Operasi finansial kritis hanya melalui RPC dengan validasi membership di database.
- Function memakai `security invoker` secara default. Function `security definer` hanya digunakan bila perlu dan wajib menetapkan `search_path` aman.
- Token disimpan melalui secure storage perangkat.
- Ekspor dan backup harus dibuat oleh pengguna yang terautentikasi.

## 8. Backup dan portability

Free tier tidak dianggap sebagai backup. Aplikasi harus menyediakan:

- Ekspor penuh JSON untuk pemulihan mesin.
- Ekspor CSV untuk pembacaan manusia.
- Manifest versi schema pada setiap backup.
- Checksum file backup.
- Restore tervalidasi dan bersifat idempotent.
- Pengingat backup manual berkala.

Google Spreadsheet boleh menerima ekspor satu arah, tetapi bukan ledger kanonis.

## 9. Alternatif: Google Apps Script + Spreadsheet

Alternatif ini dicatat jika Supabase tidak dapat digunakan.

```mermaid
flowchart TD
    A[Flutter] --> L[(Drift / SQLite)]
    A --> GAS[Google Apps Script Web App]
    GAS --> GS[(Satu Google Spreadsheet)]
```

### 9.1 Struktur alternatif

Gunakan satu file spreadsheet, bukan tiga file terpisah:

```text
households
members
wallets
categories
transactions
ledger_entries
transfers
financial_periods
audit_logs
sync_state
```

Data suami dan istri dibedakan menggunakan `owner_user_id`. Pemisahan file suami, istri, dan bersama ditolak karena transfer lintas file tidak dapat dijamin atomik.

### 9.2 Syarat minimum

- Spreadsheet tidak diedit manual.
- Apps Script menjadi satu-satunya jalur tulis.
- Semua record menggunakan UUID.
- Ledger bersifat append-only.
- `LockService` digunakan untuk mengurangi concurrent write.
- Idempotency key disimpan dan divalidasi.
- Apps Script memverifikasi allowlist akun Google.
- Backup spreadsheet dibuat berkala.

### 9.3 Keterbatasan yang diterima

- Tidak memiliki constraint dan transaksi relasional setara PostgreSQL.
- Privasi lemah jika file dibagikan langsung kepada kedua pengguna.
- Quota dan batas runtime Apps Script dapat menghentikan sinkronisasi.
- Laporan dan sinkronisasi melambat ketika baris bertambah.
- Migrasi schema dan recovery lebih manual.

Karena keterbatasan ini, opsi spreadsheet berstatus **fallback/prototype only**, bukan arsitektur utama.

## 10. Alternatif lain yang dipertimbangkan

| Alternatif | Keputusan | Alasan |
|---|---|---|
| Firebase Spark | Tidak dipilih | NoSQL membuat ledger dan laporan relasional lebih kompleks |
| Cloudflare Workers + D1 | Cadangan teknis | Gratis dan SQL, tetapi API serta autentikasi harus dibangun sendiri |
| Server rumah | Tidak dipilih | Membutuhkan perangkat aktif, jaringan, backup, dan maintenance |
| Spring Boot di VPS | Ditunda | Menambah biaya/operasional yang tidak diperlukan untuk dua pengguna |

## 11. Exit strategy

Lapisan akses data Flutter harus menggunakan interface agar Supabase dapat diganti:

```text
FinanceRepository
├── LocalFinanceRepository
├── SupabaseFinanceRepository
└── SpreadsheetFinanceRepository (opsional/fallback)
```

Model domain dan ID tidak boleh bergantung pada ID baris spreadsheet atau detail internal Supabase.

## 12. Keputusan belum final

- ~~Apakah semua detail transaksi pribadi benar-benar boleh disembunyikan, sementara saldo wallet selalu terlihat.~~ Diputuskan 28 Nov 2026: visibilitas dompet privat diatur per dompet oleh pemiliknya (`wallets.partner_visible`, default terlihat).
- Siapa yang menetapkan household reporting cycle pertama kali dan siapa yang boleh mengubahnya.
- Apakah auto-lock selalu dilakukan setelah melewati satu periode, atau hanya setelah owner menekan review.
- Apakah pasangan boleh mengedit transaksi pribadi atau hanya memberi correction note.
- Apakah aplikasi pertama hanya Android atau juga iOS.
- Frekuensi backup manual dan lokasi penyimpanannya.
- Apakah Google Sheets export satu arah dijadwalkan otomatis atau hanya saat tombol ditekan.
