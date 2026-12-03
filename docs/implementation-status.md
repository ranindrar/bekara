# Implementation Status

Terakhir diverifikasi: 28 November 2026.

## Foundation — 4 Agustus 2026

| Item | Status | Catatan |
|---|---|---|
| Flutter SDK stable | DONE | 3.44.8 / Dart 3.12.2 |
| Flutter Android scaffold | DONE | Package `id.bekara.app` / Dart package `bekara` |
| Git repository | DONE | Branch `main` memiliki baseline commit dan working tree diaudit |
| Riverpod dan GoRouter | DONE | Bootstrap dan route awal |
| Drift/SQLite | DONE | Wallet cache dan pending mutation queue awal |
| Supabase bootstrap | DONE | Aman dijalankan tanpa credential |
| Supabase connection | PASS | Auth health endpoint terverifikasi; config lokal diabaikan Git |
| Supabase migration P0 | DONE | Migration 001 dan privacy/auth hardening 002 diterapkan ke cloud |
| Auth UI | DONE | Register, login, reset password, session gate, logout |
| Error handling | DONE | Flutter, platform, zone, dan bootstrap error ditangkap tanpa menampilkan detail sensitif ke pengguna |
| Logging dasar | DONE | Log terstruktur berdasarkan area; payload finansial dan credential tidak dicatat |
| CI | DONE | GitHub Actions menjalankan code generation, analyzer, test coverage, dan debug APK build |
| Analyzer | PASS | Tidak ada issue |
| Automated test | PASS | 5 test: environment, bootstrap failure, bootstrap UI, dan auth validation |
| Android Studio dan SDK | DONE | Android Platform 36, Platform Tools, dan CMake tersedia |
| APK build | PASS | Debug APK berhasil dibuat |
| Supabase remote project | DONE | Auth dan REST aktif; anonymous profile read menghasilkan data kosong melalui RLS |

## Verifikasi operasional yang tertunda

Fondasi kode selesai. Item berikut memerlukan akses/tool eksternal dan harus dijalankan sebelum distribusi kepada tester:

| Item | Status | Blocker / tindakan |
|---|---|---|
| Deploy migration branding `202608050001` | DONE | Diterapkan ke remote Supabase pada 5 Agustus 2026 |
| Integration test RLS/RPC remote | PENDING OPS | RPC household belum termasuk Fase 0; audit read-policy awal sudah dilakukan, suite end-to-end dilanjutkan bersama slice household |
| Auth test pada Android nyata | PENDING OPS | Emulator sudah aktif dan smoke test lulus; perangkat fisik tetap perlu diuji |
| Android toolchain health | DONE | Android SDK, emulator Pixel 9, build, install, dan launch APK terverifikasi |

Status `PENDING OPS` bukan implementasi aplikasi yang belum dibuat, tetapi gate verifikasi lingkungan sebelum rilis internal.

## Next implementation slice

1. Selesaikan gate operasional Fase 2–3: authenticated mutation, two-account/two-device, perangkat Android fisik (termasuk picker CSV/attachment), dan latihan restore pada project uji.
2. Setelah seluruh gate lulus, siapkan distribusi tester internal.

## Offline-first — kode selesai 1 Desember 2026 (branch `feat/offline-first`, versi 0.2.0+3)

- **Server:** kunci periode dan auto-lock dihapus (`202612010004`); RPC `sync_pull` dengan baris dimasking, tombstone, dan kirim ulang saat nama berubah (`202612010005`). pgTAP `period_unlock.sql` dan `sync_pull.sql`.
- **HP:** Drift v5 (`local_transactions`, `local_wallets`, `local_categories`, `local_dashboard`); `LocalFinanceWriter` (catat, transfer, koreksi, pembatalan, buang, ubah); `SyncEngine` (push lalu pull, pemicu digabung, `connectivity_plus`); Beranda, Transaksi, dan Dompet membaca data lokal dengan tanda "Belum terkirim", "Gagal: …", "Dikoreksi", "Dibatalkan", dan status sinkron; tombol Sinkronkan dan menu review/kunci di Cash Flow dihapus; keluar diblokir saat ada antrean, antrean akun lain disisihkan.
- **Belum dilakukan (butuh product owner):** merge ke `main`, backup lalu `db push` production, rilis APK 0.2.0, dan uji manual di HP (mode pesawat → catat 2 transaksi → nyalakan → tersinkron otomatis; koreksi → satu baris "Dikoreksi"; keluar saat ada antrean ditolak; pasangan melihat transaksi Keluarga).

## Filter, laporan, grafik, unduh CSV — kode selesai 1 Desember 2026 (branch `feat/report`)

- **Tanpa migration.** Rencana `docs/superpowers/plans/2026-12-01-filters-report.md`.
- **Bar filter** (Rentang: Periode ini/Periode lalu/Bulan ini/3 bulan terakhir/Tahun ini/Kustom; Kategori; Dompet; Cakupan; Jenis dompet Tunai = `CASH`, selain itu Non-tunai; Reset) di tab Transaksi dan Laporan, masing-masing dengan filternya sendiri. Filter berjalan di memori atas baris hasil `foldForDisplay` (rantai koreksi butuh semua baris). Tab Transaksi kini bawaannya hanya menampilkan periode ini.
- **"Periode ini":** Keluarga/Semua memakai `reportingStartDay`; Pribadi memakai tanggal periode pribadi yang disimpan lokal setiap Cash Flow dimuat (`sync_pull` tidak membawa `member_period_settings`), dengan cadangan tanggal keluarga.
- **Laporan** dihitung lokal: Total pengeluaran (hanya `EXPENSE` yang tidak dibatalkan, nilai koreksi terbaru; transfer, pemasukan, dan bayar tagihan tidak dihitung), grafik batang/donat (`fl_chart`), daftar kategori dengan persentase, ringkasan pribadi pasangan sebagai "Pribadi pasangan". Warna: 6 slot palet tema per urutan id kategori pengeluaran, sisanya "Lainnya". RPC `report_category` tidak dipakai lagi oleh app.
- **Unduh CSV** (`share_plus`): `laporan-<dari>-<sampai>.csv`, UTF-8 dengan BOM, CRLF, baris dibatalkan tidak ikut, teks diawali `= + - @` diberi awalan `'`.
- **Belum dilakukan:** uji manual di HP (menu Bagikan, buka CSV di Google Sheets), merge ke `main`.

## Paket pekerjaan berikutnya (dicatat 1 Desember 2026)

Urutan final diputuskan product owner. Mockup klik `docs/mockup/index.html` kini mengikuti aplikasi di `main` (sakelar "Tampilkan fitur rencana" dihapus).

1. **Offline-first.** Spec `docs/superpowers/specs/2026-11-30-offline-first-design.md` sudah disetujui, dan rencananya ada di `docs/superpowers/plans/2026-11-30-offline-first.md`. Cara eksekusi (per tugas dengan reviewer, atau langsung) belum dipilih.
2. **Susunan tab baru.** Beranda · Transaksi · Cash Flow · Kredit · Pengaturan. Laporan masuk tab Cash Flow. Pengaturan berisi Dompet, Kategori, Undang pasangan, Tema, Keamanan, Backup/CSV, Tentang & pembaruan, Keluar. Disetujui product owner; akan ditambahkan sebagai tugas setelah Task 8 rencana offline-first.
3. **Akun: profil, kata sandi, email.** Dinilai krusial oleh product owner, dan sebaiknya selesai sebelum Asqa mulai memakai aplikasi. Belum ada spec.
   - **Profil** di Pengaturan: nama bisa diubah, email hanya ditampilkan, ditambah info keluarga dan peran.
   - **Ganti kata sandi**: kata sandi saat ini, kata sandi baru (minimal 8), dan ulangi.
   - **Lupa kata sandi**: sekarang rusak. Rencananya diganti dengan kode OTP 8 digit di email (`verifyOTP` type `recovery`), bukan link.
   - **Konfirmasi email saat daftar**: sekarang link-nya berujung ke `localhost`. Rencananya juga memakai kode OTP, atau konfirmasi dimatikan (keputusan product owner).
   - **Kondisi Auth production (dicek 1 Des 2026 dengan `npx supabase config diff`):** `site_url = http://localhost:3000`, `additional_redirect_urls = []`, `enable_confirmations = true`, `otp_length = 8`. `site_url` perlu diganti.
   - **Email bawaan Supabase:** maksimal **2 email per jam** untuk seluruh project, dan **hanya terkirim ke anggota tim** organisasi Supabase. Alamat lain ditolak dengan `email_address_not_authorized` (berlaku sejak 26 Sep 2024). Asqa kemungkinan tidak akan menerima email. Perlu custom SMTP (batas awal 30 email/jam, bisa diatur di halaman Rate Limits) atau Send Email hook.
4. **Filter, laporan, dan grafik** (proyek 2 setelah offline-first). Filter tanggal, kategori, dompet, dan cakupan. Laporan bergaya Google Sheet dengan grafik batang dan donat. Opsional: unduh laporan CSV lewat menu Bagikan, lalu PDF belakangan. Masih terbuka: perlu atau tidaknya kolom "Payment" (Tunai/Non-tunai) dari sheet.
5. **Privasi transparan dan transfer ke dompet pasangan.** Usulan, masih dibicarakan product owner dengan Asqa. Sudah ada di mockup klik.
   - **Privasi**
     - Hapus "Detail pribadi" (`PRIVATE_FULL`). Satu-satunya pilihan privat adalah Ringkasan: nominal dan tanggal tetap terlihat pasangan.
     - Hapus sakelar sembunyikan dompet, sehingga semua saldo selalu terlihat.
     - Cakupan bawaan saat mencatat: Keluarga.
   - **Transfer ke dompet pasangan** (dicatat 1 Des 2026)
     - **Kondisi sekarang:** `post_transfer` hanya menerima tujuan milik sendiri atau dompet dengan `accepts_household_transfer` (diisi `true` hanya untuk dompet bersama). Transfer tercatat Pribadi milik pengirim, sehingga penerima melihat saldonya naik tanpa transaksi.
     - **Rencana:**
       - Semua dompet pasangan bisa menerima transfer.
       - Di form Transfer, tujuan dikelompokkan "Dompetku" / "Dompet pasangan".
       - Transfer antar pasangan selalu terlihat penuh oleh keduanya. Penerima melihat "Masuk dari <nama> · <keterangan>".
       - Transfer antar dompet sendiri tidak berubah.
   - **Dompet bersama:** product owner tidak punya uang yang benar-benar dipakai berdua. Product owner mengira "dompet bersama" berarti total uang pasangan digabung. Yang dimaksud itu sebenarnya total "Bekal keluarga" di Beranda.
     - Usulan: ubah label pilihan saat menambah dompet menjadi "Dipakai berdua (mis. uang tunai di rumah)", atau sembunyikan pilihan itu di balik "Lainnya", supaya tidak membingungkan.
     - Aturan siapa yang boleh mengambil dari dompet bersama ditunda sampai ada kebutuhan nyata.
6. **Notifikasi lokal.** Tagihan jatuh tempo, tagihan rutin, dan pengingat harian untuk mencatat. Push dari server (FCM, gratis) untuk aktivitas pasangan ditunda.

## Fase 1 — sedang dikerjakan

| Item | Status | Catatan |
|---|---|---|
| Household context RPC | DONE CODE | Mengembalikan profil, membership, dan household aktif |
| Create household | DONE CODE | RPC atomik membuat household, owner membership, dan audit log |
| Invitation pasangan | DONE CODE | Token sekali pakai, terikat email, kedaluwarsa 7 hari |
| Household onboarding UI | DONE CODE | Pengguna dapat membuat household atau memasukkan kode undangan |
| Deploy migration household | DONE | Migration `202608050002_household_onboarding.sql` diterapkan ke remote Supabase |
| Wallet dan kategori | DONE | Create/list wallet, saldo kanonis, kategori bawaan/kustom, update dan arsip RPC |
| Income dan expense | DONE | Posting ledger atomik, idempotensi transaksi, scope dan privacy |
| Transfer internal | DONE | Debit/kredit atomik dan tidak dihitung sebagai expense |
| Dashboard sederhana | DONE | Total saldo serta pemasukan/pengeluaran bulan berjalan |
| Laporan kategori | DONE | Agregasi pengeluaran bulan berjalan |
| Reversal dan rekonsiliasi | DONE | Koreksi immutable dan adjustment saldo tersedia |
| Navigation/UI Fase 1 | DONE | Beranda, transaksi, dompet, laporan, form pencatatan dan transfer |
| Migration ledger remote | DONE | Migration `003`, `004`, dan hardening permission `005` diterapkan ke remote Supabase |
| Integration test dua akun | PENDING OPS | Membutuhkan dua akun auth yang sudah dikonfirmasi |
| Android real-device test | PENDING OPS | Emulator smoke test lulus; perangkat fisik belum diuji |

## Verifikasi Fase 1 — 5 Agustus 2026

- `flutter analyze`: PASS, tanpa issue.
- `flutter test`: PASS, 7 test.
- `flutter build apk --debug`: PASS.
- Supabase migration: remote up-to-date setelah migration Fase 1.
- Implementasi kode Fase 1 selesai; gate operasional dua akun dan perangkat nyata tetap wajib sebelum rilis tester.

## Hardening Fase 1 — 6 Agustus 2026

| Area | Status | Hasil |
|---|---|---|
| Privasi transaksi | DONE | `PRIVATE_FULL` disembunyikan; `PRIVATE_SUMMARY` hanya nominal/tanggal; detail household tetap terlihat |
| Privasi kategori | DONE | Kategori pribadi hanya terlihat pemilik; policy lama yang terlalu luas dihapus |
| Otorisasi dompet | DONE | Mutation hanya pada dompet sendiri atau shared; transfer keluar tetap hanya pemilik |
| Dashboard dan laporan | DONE | Cash-flow keluarga hanya menghitung transaksi scope `HOUSEHOLD` |
| Idempotensi | DONE | Transaksi, transfer, dan reversal memvalidasi hash payload saat retry |
| Audit transfer | DONE | Transfer membuat audit log; reversal mengisi `transfers.reversed_at` |
| Validasi UI | DONE | Normalisasi nominal Indonesia, input wajib, pesan error aman, pilihan mode privasi |
| PostgreSQL regression test | PASS | 10 assertion permission/policy melalui pgTAP |
| Flutter analyzer/test | PASS | Analyzer diverifikasi; 11 test lulus setelah hardening |
| Two-account behavioral test | READY | Checklist tersedia; masih membutuhkan dua akun remote terkonfirmasi |

Migration hardening `202608060001_phase1_security_hardening.sql` sudah diterapkan ke remote Supabase.

## Fase 2 — implementasi kode selesai 6 Agustus 2026

| Area | Status | Hasil |
|---|---|---|
| Periode personal/household | DONE | Cycle 1–31, leap year, review, manual lock, dan auto-lock dua siklus |
| Koreksi setelah lock | DONE | Reversal/pengganti otomatis; laporan mempertahankan total saat tutup dan daftar koreksi |
| Budget | DONE | Personal/household/category, progress, threshold, proyeksi, dan anti-double-count |
| Dana terkunci | DONE | Soft lock per wallet, available balance, release, audit, dan mutation guard |
| Forecast | DONE | Saldo kas, dana terkunci, kebutuhan rutin, saldo bebas, batas aman harian, dan health status |
| Tagihan rutin | DONE | Weekly/monthly, month-end clamp, konfirmasi pembayaran, skip, dan reschedule |
| Backdate transaksi | DONE | Tanggal transaksi lampau dapat dipilih selama periodenya terbuka |
| Offline/sync | DONE CODE | Drift v2, pending queue, cursor, tombstone, retry, conflict, dan metrik aman |
| Backup/export | DONE CODE | Export remote, JSON checksum, restore cache idempotent, dan CSV privacy-aware |
| Migration remote | DONE | Migration `202608060002` sampai `202608060007` diterapkan dan remote up-to-date |
| Flutter verification | PASS | Analyzer tanpa issue, 25 test lulus, debug APK berhasil dibangun |
| PostgreSQL verification | PASS | Database lint bersih dan 32 assertion pgTAP lulus pada remote |
| Android emulator smoke test | PASS | APK terkonfigurasi terpasang; Ringkasan, Cash Flow, form transaksi, locale tanggal Indonesia, dan validasi Simpan berhasil diuji pada Pixel 9 API emulator |
| Two-account/two-device test | PENDING OPS | Memerlukan dua akun terkonfirmasi dan dua perangkat/emulator aktif |
| Full restore project uji | PENDING OPS | Export/checksum/restore cache teruji; restore end-to-end perlu project uji terpisah |

Implementasi Fase 2 selesai secara kode. Distribusi tester tetap menunggu behavioral test dua akun, dua perangkat, dan latihan restore pada project uji. Detail per task ada di [phase-2 tracker](phase-2-tracker.md).

## Stabilisasi transaksi - 6 Agustus 2026

| Area | Status | Hasil |
|---|---|---|
| Crash form transaksi | FIXED / PASS | `LocaleDataException` diperbaiki dengan inisialisasi locale `id_ID` saat bootstrap |
| Pemilihan wallet | FIXED / PASS | Hanya wallet aktif milik pengguna atau shared yang dapat dipakai; sumber/tujuan transfer mengikuti aturan server |
| Pemilihan kategori | FIXED / PASS | Jenis dan scope kategori selalu diselaraskan dengan payload transaksi |
| Validasi Simpan | FIXED / PASS | Dialog tidak ditutup untuk nominal, wallet, kategori, atau tujuan transfer yang belum valid |
| Status offline | FIXED / PASS | Mutation mengembalikan status committed/queued dan pending sync ditampilkan di UI |
| Pesan error aman | FIXED / PASS | Sesi, wallet, kategori, periode, dan dana terkunci memiliki pesan spesifik tanpa membocorkan detail backend |
| Emulator form smoke test | PASS | Form tampil dengan tanggal Indonesia dan validasi nominal bekerja tanpa exception runtime |
| Authenticated transaction mutation | READY FOR USER RETEST | Tidak membuat transaksi palsu pada ledger pengguna saat smoke test |
| Regression verification | PASS | `flutter analyze`, 25 Flutter test, debug APK build, install, dan launch emulator lulus |

## Fase 3 — implementasi kode selesai 8 Agustus 2026

| Area | Status | Hasil / langkah berikutnya |
|---|---|---|
| Account PayLater/credit card | DONE CODE | PayLater personal; kartu personal/household; primary holder, limit, cutoff/due, opening liability, update/archive/version |
| Billing dan cicilan | DONE CODE | Cutoff inklusif, day 29–31 clamp, due pertama setelah cutoff, tenor 1–36, financing cost terpisah, rounding installment akhir |
| Ledger dan pembayaran | DONE CODE | Purchase/fee/liability, online payment, oldest-first + proportional scope, refund, reconciliation, anti-double-count |
| Privacy dan household reserve | DONE CODE | Bill personal tersembunyi; household purchase dari kredit personal hanya membuka reserve agregat |
| Notification | DONE CODE | Issued, H-7/H-3/H-1, due, overdue, read/dismiss, dan link ke bill berizin |
| Import CSV | DONE CODE | Maksimum 5 MB/1000 row, delimiter/locale, preview, duplicate row/source hash, mapping, atomic commit |
| Attachment | DONE CODE | Private bucket, MIME/size/path/metadata validation, signed URL 5 menit, cleanup dan audited delete |
| Offline/sync/backup | DONE CODE | Purchase queue; payment/attachment online-only; Drift dan backup schema v3 kompatibel backup v2 |
| Migration lokal | PASS | Lima migration Phase 3 diterapkan dari nol dengan `db reset` |
| PostgreSQL verification | PASS | Database lint tanpa temuan; 114 assertion pgTAP lulus pada 5 file |
| Flutter verification | PASS | Analyzer tanpa issue; 33 test lulus; debug APK berhasil dibuat |
| Remote deployment | DONE | 28 Nov 2026: lima migration diterapkan setelah dump skema/data/role; remote up-to-date, lint bersih, 114 assertion pgTAP lulus pada remote |
| Two-account/two-device test | PENDING OPS | Memerlukan dua akun terkonfirmasi dan dua device/emulator aktif |
| Physical Android test | PENDING OPS | Picker CSV/attachment dan lifecycle perlu diuji pada perangkat fisik |
| Full restore project uji | PENDING OPS | Restore cache idempotent teruji; latihan remote + Storage memerlukan project terpisah |

Implementasi Phase 3 selesai secara kode dan otomatisasi lokal. Status release-ready tetap menunggu tiga gate operasional di atas.

### Deploy remote Fase 3 — 28 November 2026

- Backup sebelum deploy: `supabase db dump --remote` (skema, data, role) disimpan di luar repo pada `D:\Project\Bekara-backups\2026-11-28-pre-phase3\`. File data memuat data `auth`; jangan di-commit atau dibagikan.
- `supabase db push --remote`: migration `202608080001` sampai `202608080005` diterapkan; dry-run ulang melaporkan remote up-to-date.
- `supabase db lint --linked`: tidak ada temuan.
- `supabase test db --linked`: 5 file, 114 assertion lulus.
- Perbaikan test: fixture notifikasi H-7 di `supabase/tests/phase3_tools_behavior.sql` kini juga menggeser `period_start`/`period_end`, sehingga `due_date > period_end` terpenuhi pada tanggal berapa pun (sebelumnya gagal kira-kira dari tanggal 9 sampai awal bulan berikutnya).
- Supabase CLI dijalankan melalui `npx supabase` (v3.4.0); mutasi pada project production memerlukan flag `--yes`.

## Uji dua akun, restore, dan visibilitas dompet — 28 November 2026

| Area | Status | Hasil |
|---|---|---|
| Uji dua akun (lokal) | PASS | `tool/two_account_smoke.mjs` memakai anon key + JWT user asli: 34/34 check (privasi transaksi, otorisasi dompet/kategori, idempotensi, transfer/reversal, PayLater privat, kartu household, sync, export, baca REST langsung) |
| Uji dua akun (remote) | PENDING OPS | Butuh dua akun QA terkonfirmasi di `config/qa.env` (diabaikan Git) |
| Latihan restore (database) | PASS | Backup production dimuat ke database lokal yang dibuat dari nol; 14/14 tabel cocok, saldo terhitung, pgTAP lulus. Storage belum termasuk |
| Visibilitas dompet privat | DONE CODE | Migration `202611280001_wallet_partner_visibility.sql`: `wallets.partner_visible` (default `true`), diatur pemilik lewat `create_wallet`/`update_wallet`. Dompet tersembunyi tidak terlihat partner di RLS `wallets`/`wallet_balances`, `list_wallets`, total saldo dashboard, forecast, export, dan sync (tombstone); nama dompet di transaksi household/transfer disamarkan "Dompet pribadi". Dompet shared selalu terlihat |
| Verifikasi | PASS (lokal) | 136 assertion pgTAP (termasuk `wallet_visibility.sql`), lint bersih, analyzer bersih, 33 test Flutter |
| Deploy remote visibilitas | PENDING | Migration `202611280001` belum diterapkan ke production |

Catatan perilaku: total saldo dashboard dan forecast kini dihitung per penonton; pasangan tidak menghitung dompet tersembunyi milik pemilik. Detail task dan keputusan final ada di [phase-3 tracker](phase-3-tracker.md); threat model/forward-fix ada di [security and release plan](phase-3-security-and-release.md).

## Tampilan Hangat, tema & kunci aplikasi — 29 November 2026

Branch `feat/warm-theme`: gaya "Hangat & Ramah" (Plus Jakarta Sans, kartu membulat), navigasi lima tab (Beranda, Transaksi, Dompet, Kredit, Lainnya), form keuangan sebagai bottom sheet, empat tema terang (Jingga Senja, Hijau Daun, Biru Laut, Merah Berry) + mode gelap Malam Hangat yang tersimpan per HP, serta kunci aplikasi (sidik jari/wajah/kunci layar HP, jeda Langsung/1 menit/5 menit, penutup cuplikan multitasking tanpa `FLAG_SECURE`). Tidak ada perubahan service/RPC/migration. Palet spec §5.1 disesuaikan sedikit demi kontras (lihat gelombang perbaikan).

| Area | Status | Hasil |
|---|---|---|
| Analyzer dan test | PASS | Setelah gelombang perbaikan: `flutter analyze` tanpa issue; `flutter test` 137 test lulus; `flutter build apk --debug` berhasil |
| Ukuran APK release | PASS | 65.002.147 byte vs baseline 64.015.376 (+986.771 byte, < 1 MB). Kenaikan kemungkinan dari font Plus Jakarta Sans, `shared_preferences`, `local_auth` + AppCompat (tidak diukur per paket) |
| Kontras warna | PASS (test palet) | Bukti = `test/theme/bekara_palette_test.dart`: teks ink, tombol isi/FAB/`primary` (≥ 4,5:1), container tonal secondary/tertiary/primary (≥ 4,5:1) di semua palet. Belum diukur dari screenshot |
| Smoke emulator: login, Beranda, sheet | PASS | Pixel_9 + Supabase lokal + seed demo: sapaan, hero Rp 28.080.000, aksi cepat; catat transaksi lewat sheet tersimpan; tambah PayLater lewat sheet; Tagihan membuka Cash Flow di "Tagihan rutin" |
| Smoke emulator: tema tersimpan | PASS | Setelah perbaikan: Biru Laut + Mode gelap, 5 dari 5 cold start (force-stop + buka ulang) memakai pilihan tersimpan |
| Smoke emulator: kunci aplikasi (PIN HP) | PASS | Lewat PIN layar kunci HP. Cold start langsung terkunci tanpa konten; jeda 1 menit dan "Langsung" mengunci; screenshot aplikasi tetap bisa |
| Kunci aplikasi via sidik jari/wajah | Belum diuji | Sidik jari tidak didaftarkan di emulator; jalur biometrik belum pernah dijalankan |
| Ganti akun dari layar kunci | PASS | Setelah perbaikan: suami → kunci → "Keluar dari akun" → login istri: langsung "Halo, istri!", saldo istri, tanpa dompet tersembunyi suami, tanpa refresh |
| Pemilih file dengan "Langsung" | PASS | Setelah perbaikan: buka pemilih lampiran lalu batal → tidak terkunci, sheet lampiran tetap terbuka |
| Cuplikan multitasking | PASS dengan catatan | Setelah perbaikan, tepat setelah mengaktifkan kunci: 2 dari 2 tertutup (+1 percobaan sebelumnya juga tertutup). Di Android 13+ aplikasi juga meminta `setRecentsScreenshotEnabled(false)`; percobaan terakhir memakai APK yang dipasang sesi lain di emulator yang sama, jadi bagian native tidak bisa dipastikan dari screenshot. Perlu dicek di HP fisik |

Gelombang perbaikan (review akhir branch):

1. **Ganti akun (kritis):** `currentUserIdProvider` dari event auth; `AuthGate` memakai `HouseholdGate` ber-key user id dan menutup rute yang terbuka; `householdContextProvider`, `financeDataProvider`, `cashFlowDataProvider` ikut user. Cache Drift lokal dan antrean mutasi dihapus saat akun lain login (pemilik dicatat di preferensi HP), jadi tidak tampil atau terkirim atas nama akun lain. Akun yang sama login lagi tetap menyimpan antreannya.
2. **Tema saat cold start:** batas 300 ms dihapus; tema dan kunci dimuat bersamaan tanpa batas waktu; kegagalan dicatat ke log dan memakai tema bawaan.
3. **Relock tahan ubah jam:** memakai yang lebih besar antara waktu dinding dan waktu monotonik; jam yang mundur dianggap kedaluwarsa.
4. **Pemilih file:** `AppLockController.runExternal` membungkus pemilih lampiran dan CSV; jeda karena pemilih baru mengunci setelah 5 menit.
5. **Kontras:** container secondary/tertiary didefinisikan; tombol isi, FAB dan `primary` memakai `accentStrong` (Jingga `#BC581E`, Daun `#578039`, lainnya = accent); `accentInk` Jingga `#B5651D` → `#9B5619`.
6. **Lainnya:** sheet tidak bisa ditutup (Batal/back/seret) saat menyimpan; "Mode gelap" nonaktif saat "Ikuti pengaturan HP"; dompet pasangan di Beranda berlabel "Milik pasangan"; keluar dari layar kunci hanya membuka kunci bila sesi benar-benar hilang; gagal menyimpan pengaturan kunci mengembalikan nilai dan menampilkan SnackBar; ketersediaan kunci layar dicek ulang saat Keamanan dibuka dan saat kembali ke aplikasi; cuplikan Recents dimatikan (API 33+) selama kunci aktif.

## Logo & ikon aplikasi — 29 November 2026

Branch `feat/brand-logo` (dari `feat/warm-theme`): logo rumah + "B" + keluarga (teal `#2A9D8F`, oranye `#E07A3F`) menggantikan ikon bawaan Flutter dan ikon dompet generik. Tema dan palet tidak berubah. Spec: `docs/superpowers/specs/2026-11-29-brand-logo-design.md`.

| Item | Status | Catatan |
|---|---|---|
| Pipeline aset logo | DONE CODE | `tool/brand/make_brand_assets.ps1` (PowerShell + WIC, tanpa Python) dari `tool/brand/source/bekara_logo_source.webp`; warna dikunci, test `test/brand/brand_assets_test.dart` |
| `BekaraLogo` di aplikasi | DONE CODE | Login, layar kunci, penutup privasi, error bootstrap, header onboarding household |
| Ikon launcher Android | DONE CODE | Adaptive (latar `#FFF8EF`) + monokrom (themed icon) via `flutter_launcher_icons` |
| Splash Android | DONE CODE | Latar `#FFF8EF` / gelap `#1B1A1F` + logo; Android 12+ memakai `splash_icon` 240dp |
| Smoke emulator (Pixel 9, API 35) | PASS dengan catatan | Ikon di home utuh (tidak terpotong masker bulat), splash tajam, layar kunci dan penutup privasi berlogo. Catatan: Pixel Launcher menampilkan cincin peach di sekeliling ikon walau aset/APK benar (adaptive XML terpasang) — perlu dicek di HP fisik. Themed icon belum dicek (perlu mengaktifkan "Ikon bertema" di pengaturan wallpaper) |

## Kategori otomatis dari riwayat — 29 November 2026

Branch `feat/auto-category` (di atas `feat/warm-theme`). Saat mengetik keterangan transaksi, muncul chip saran "Saran: kategori · dompet · Keluarga/Pribadi" dari riwayat **milik pengguna sendiri**; baru diterapkan bila diketuk. Riwayat disimpan di Drift (schema v4, tabel `local_description_hints`), bertambah setiap transaksi disimpan (juga saat offline), dan di-seed paling sering sekali sehari per pengguna dari RPC `my_description_hints`. Import CSV memberi kategori per baris dari riwayat yang sama (bisa diubah per baris). Rancangan: `docs/superpowers/specs/2026-11-29-auto-category-from-history-design.md`.

| Area | Status | Hasil |
|---|---|---|
| Logika saran (normalisasi, peringkat, validasi) | DONE | `description_hints.dart`; kategori diarsip/beda cakupan dilewati, dompet pasangan tidak disarankan |
| Drift v4 + penyimpanan hint | DONE | Ikut terhapus oleh `clearUserScopedData` saat ganti akun; tidak termasuk backup |
| RPC `my_description_hints` | DONE (lokal) | Migration `202611290001`; pgTAP 10 assertion (hanya transaksi sendiri; transaksi pasangan, reversed, transfer, tanpa keterangan tidak ikut) |
| Chip saran di form | DONE | Widget test: muncul tanpa mengubah field, ketuk mengisi, tidak ada di mode Transfer/< 3 huruf, kegagalan simpan hint tidak menggagalkan transaksi |
| Import CSV per baris | DONE CODE | Payload per baris teruji; UI preview belum diuji di perangkat |
| Analyzer | PASS | Bersih setelah merge ke `main` |
| Flutter test | PASS | 180 test setelah merge ke `main` |
| PostgreSQL | PASS | 146 assertion pgTAP (7 file) pada Supabase lokal, lint bersih. Migration diterapkan tambahan tanpa `db reset` karena stack lokal dipakai bersama worktree `feat/warm-theme` |
| Debug APK | PASS | Build dengan `config/local.json` berhasil |
| Smoke emulator | PENDING | Emulator bersama tidak merender UI (layar hitam, frame 1–4 detik); belum diuji: saran setelah catat, mode pesawat, preview import, ganti akun |
| Deploy remote `202611290001` | PENDING | Menunggu persetujuan pengguna |

## Anggota keluarga & tinggalkan keluarga kosong — 1 Desember 2026 (branch `feat/household-members`)

- Profil → Keluarga menampilkan anggota aktif (nama, peran, tanggal bergabung, penanda "kamu") dan undangan yang masih menunggu, lewat RPC `list_household_members`.
- "Tinggalkan keluarga ini" hanya muncul selama keluarga belum punya transaksi, dan pemilik tidak bisa meninggalkan pasangan yang masih bergabung (`leave_household`, aturan yang sama dicek di server). Tujuannya agar pasangan yang tidak sengaja membuat keluarga sendiri bisa keluar lalu memasukkan kode undangan.
- Sebelum keluar, aplikasi menolak bila ada transaksi akun ini yang belum terkirim. Setelah keluar, cache lokal dihapus; antrean akun lain di HP tetap disimpan.
- `accept_invitation` kini mengaktifkan lagi keanggotaan lama bila orang yang pernah keluar diundang kembali ke keluarga yang sama.
- Migration `202612010006_household_members.sql` dideploy ke production 2 Desember 2026 (backup `Bekara-backups/2026-12-02-pre-members-edit`).
- Verifikasi: 484 flutter test, 294 pgTAP (14 file) lokal, `flutter analyze` bersih.

## Perapian sebelum dipakai berdua — 1 Desember 2026 (branch `fix/polish`)

- "Keluar dari akun" di layar kunci kini memakai pengecekan antrean yang sama dengan Keluar di Pengaturan.
- Pesan "Belum bisa keluar" membedakan transaksi yang belum terkirim (sambungkan internet) dari perubahan yang ditolak server (ubah atau buang di tab Transaksi).
- Koreksi transaksi memakai tanggal transaksi asli, bukan tanggal hari ini.
- Status dari server (SAFE, OVERDUE, ISSUED, MONTHLY, PRIVATE, dll.) tampil dalam Bahasa Indonesia lewat `statusLabel`.
- Menu periode "Lihat laporan koreksi" (sisa fitur kunci periode) dihapus, termasuk "Restore cache dari JSON" yang hanya bisa dibuka dari sana.
- Subtitle Dompet di Pengaturan tidak lagi menyebut visibilitas.
- Konfirmasi untuk aksi yang tadinya diam: Bayar tagihan, lewati/jadwal ulang tagihan rutin, lepas dana, salin CSV/JSON.
- Verifikasi: 491 flutter test, `flutter analyze` bersih.

## Ubah transaksi — 2 Desember 2026 (branch `feat/edit-transaction`)

- Ketuk transaksi Pemasukan/Pengeluaran membuka menu Ubah · Lampiran · Lihat riwayat · Hapus transaksi; tekan lama langsung ke Ubah. Menggantikan "Koreksi transaksi".
- Ubah memakai form Catat: nominal, tanggal, kategori, dompet, keterangan; alasan opsional. Hapus = nominal 0 dengan konfirmasi.
- Server (`correct_transaction` v2, migration `202612010007_edit_transaction.sql`): reversal di tanggal asli, pengganti di tanggal baru, pemilik tetap (`created_by` = pengubah), dompet/kategori baru divalidasi seperti `post_transaction`, lampiran dipindah ke pengganti, `before_value` di audit log, `BILL_PAYMENT` ditolak (dulu hanya membalik satu sisi), begitu juga pembelian kartu kredit/paylater dan biaya kreditnya (`VALIDATION_ERROR: credit`; cicilan dan tagihannya tidak ikut berubah). App menyembunyikan Ubah/Hapus untuk transaksi di dompet kredit.
- Payload app 0.1.0 tetap diterima. **Urutan rilis: migration dulu, baru APK** — alasan kosong ditolak server lama.
- Migration `202612010007` dideploy ke production 2 Desember 2026 bersama `202612010006`.
- Verifikasi: 506 flutter test, 318 pgTAP (15 file) lokal, `flutter analyze` bersih.

## Kelola kategori — 2 Desember 2026 (branch `feat/category-management`)

- **Server:** migration `202612020001_category_management.sql` menambah RPC `update_category` (ganti nama, ubah sifat, sembunyikan, tampilkan lagi; concurrency lewat `version`), `list_all_categories` (aktif dan tersembunyi), serta kategori terkunci "Gaji" dan "Biaya kredit". Sembunyikan ditolak bila kategori masih dipakai tagihan rutin aktif. `list_categories` tidak diubah.
- **HP:** Pengaturan → Kategori kini membuka layar "Kategori" (bagian Pengeluaran, Pemasukan, dan Tersembunyi bila ada). Ketuk kategori → sheet "Ubah kategori" (Nama, Sifat untuk pengeluaran, Simpan, Sembunyikan dengan konfirmasi). Ketuk kategori tersembunyi → "Tampilkan lagi". Kategori terkunci bergembok dengan keterangan "Dipakai fitur lain". Tombol "+" membuka sheet "Tambah kategori" yang sama seperti sebelumnya. Layar ini membaca server langsung; tanpa internet tampil "Daftar kategori butuh internet." dengan tombol "Coba lagi". Setelah berhasil, daftar dimuat ulang dan sinkronisasi diminta.
- Migration `202612020001_category_management.sql` **belum dideploy** ke production.
- Akhir review: kategori tersembunyi tetap muncul di filter Transaksi ("(tersembunyi)") dan punya slot sendiri di grafik Laporan; `archive_category` lama dicabut dari `authenticated`.
- Verifikasi setelah merge dengan Ubah transaksi: lihat commit merge.

## Kredit di Catat transaksi — 2 Desember 2026 (branch `feat/credit-input`)

- Belanja kartu kredit/PayLater dicatat dari Catat transaksi (Pengeluaran → "Bayar pakai"), dengan cicilan dan biaya; bisa offline (antre, diadopsi lewat `aggregateId`).
- Bayar tagihan lewat Transfer → "Bayar tagihan kredit"; wajib online; nominal terisi tagihan tercetak.
- Tombol Belanja/Bayar di tab Kredit membuka form yang sama; sheet lama dihapus.
- Migrasi `202612020002_credit_household_name.sql` (nama kartu Keluarga tampil untuk kedua anggota) **belum dideploy** ke production.
- Spec: `docs/superpowers/specs/2026-12-02-credit-input-design.md`; plan: `docs/superpowers/plans/2026-12-02-credit-input.md`.

## Bayar sekaligus + tagihan rutin transfer — kode selesai 3 Desember 2026 (branch `feat/bayar-sekaligus`)

- **Server:** migration `202612030001_obligation_transfer.sql` — tagihan rutin boleh bertipe transfer (dompet sumber ke dompet tujuan, mis. ke Asqa) dan konfirmasi pembayaran tetap per tagihan (RPC `confirm_obligation_payment` menerima tipe transfer). Bayar sekaligus dijalankan di HP: konfirmasi per tagihan, berurutan, idempoten lewat `clientReferenceId` yang stabil (pendekatan A di spec; tidak ada RPC batch). Test: `supabase/tests/obligation_transfer.sql` (20 assertion).
- **HP:** form tagihan rutin punya jenis Transfer (sumber hanya dompet milik pengguna, tujuan tidak boleh sama dengan sumber, otomatis direset saat sumber berganti). Halaman Arus kas punya bagian "Jatuh tempo" dengan tombol "Bayar sekaligus" yang membuka sheet centang tagihan, nominal bisa diubah per tagihan; kegagalan satu tagihan tidak membatalkan yang lain dan bisa dicoba ulang. Tombol butuh internet.
- Migration `202612030001` dan `202612030002` (forecast tidak menghitung tagihan transfer sebagai uang keluar; test `forecast_transfer_obligation.sql`) **belum dideploy** ke production. **Belum ada APK rilis.**
- Verifikasi lokal: 580 flutter test lulus, `flutter analyze` bersih, `flutter build apk --debug` berhasil; pgTAP (dibungkus rollback, DB lokal tidak diubah) obligation_transfer 20, phase2_cashflow 22, privacy_transfer 19, category_management 49, credit_household_name 2.
- Bug nominal (C1): nominal estimasi dari server berbentuk `2000000.00`; `normalizeAmount` membuang titik sehingga nominal yang tidak diedit menjadi 100x lipat. Bug ini sudah ada di sheet satu tagihan di production (aplikasi 0.2.1) dan diperbaiki di branch ini (`editableAmount`).
- Spec: `docs/superpowers/specs/2026-12-03-bayar-sekaligus-design.md`.
- **Sisa pekerjaan:**
  - Merge ke `main`.
  - Backup, `db push --remote --dry-run`, lalu push atas persetujuan pemilik.
  - Rilis APK.
  - Uji manual di HP: buat tagihan transfer ke Asqa, tagihan tunai Ibu, Bayar sekaligus; coba ulang setelah gagal.
- **Minor yang ditunda:**
  - Server: cek ownership dilakukan setelah replay; perbandingan uuid case-sensitive; TRANSFER ke EXPENSE mengabaikan scope; belum ada test EXPENSE ke TRANSFER, update non-owner, dan bentuk JSON replay.
  - Form: bila belum ada dompet milik sendiri, sumber non-milik bisa terkirim; pindah ke Transfer menimpa pilihan scope (PRIVATE hilang); subtitle terlalu padat.
  - Sheet Bayar sekaligus: `_unchecked` menyimpan id usang; konektivitas hanya dicek di tombol kartu (tanpa event dianggap online).

## UI modern + penjaga tanggal koreksi — kode selesai 4 Desember 2026 (branch `feat/modern-ui`)

- **UI:** design system baru (`lib/ui`, `lib/app/theme/bekara_tokens.dart`) dan tema global (tombol kapsul, navigasi pil, kartu radius 20, sheet radius 30). Layar yang disesuaikan: Beranda (rentang Keluar/Masuk lokal, kartu dompet, tambah dompet, transaksi terakhir), Transaksi (strip ringkasan, chip filter kapsul, nada kategori), Cash Flow (pemilih periode, cincin budget), Kredit (kartu bergradien), Laporan, Pengaturan berkelompok, halaman baru Periode & tanggal gajian, Kategori, Profil, Tema, Keamanan, Notifikasi.
- **Server:** migration `202612030003_correct_transaction_date_guard.sql` — `correct_transaction` menolak tanggal pengganti lebih dari hari ini + 1 (`VALIDATION_ERROR: date`); hapus (nominal 0) tidak diperiksa. Klien menolak lebih awal dengan pesan Indonesia. **Belum dideploy** ke production.
- **Test:** pgTAP lokal (dibungkus rollback; DB lokal tidak diubah) `edit_transaction` 31, `period_unlock` 9, `sync_pull` 50. Flutter: 737 test lulus (termasuk matriks tema x lebar x skala teks dan pedoman aksesibilitas), `flutter analyze` bersih.
- **Belum dilakukan:** build APK, pemeriksaan visual di emulator/HP (kontras hero per tema, pil periode terhadap navigasi bawah, lebar sempit), merge ke `main`, deploy migration.
- Spec: `docs/superpowers/specs/2026-12-03-modern-ui-design.md`; plan dan progres: `docs/superpowers/plans/2026-12-03-modern-ui.md`, `...-progress.md`.
