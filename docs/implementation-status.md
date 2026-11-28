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

Branch `feat/warm-theme`: gaya "Hangat & Ramah" (Plus Jakarta Sans, kartu membulat), navigasi lima tab (Beranda, Transaksi, Dompet, Kredit, Lainnya), form keuangan sebagai bottom sheet, empat tema terang (Jingga Senja, Hijau Daun, Biru Laut, Merah Berry) + mode gelap Malam Hangat yang tersimpan per HP, serta kunci aplikasi (sidik jari/wajah/kunci layar HP, jeda Langsung/1 menit/5 menit, penutup cuplikan multitasking tanpa `FLAG_SECURE`). Tidak ada perubahan service/RPC. Nilai palet tidak diubah dari spec §5.1.

| Area | Status | Hasil |
|---|---|---|
| Analyzer dan test | PASS | `flutter analyze` tanpa issue; `flutter test` 107 test lulus |
| Ukuran APK release | PASS | 65.002.147 byte vs baseline 64.015.376 (+986.771 byte, < 1 MB): font Plus Jakarta Sans, `shared_preferences`, `local_auth` + AppCompat |
| Smoke emulator: login, Beranda, sheet | PASS | Pixel_9 + Supabase lokal + seed demo: sapaan, hero Rp 28.080.000, aksi cepat; catat transaksi lewat sheet tersimpan (hero jadi Rp 28.055.000); tambah PayLater lewat sheet; Tagihan membuka Cash Flow di "Tagihan rutin" |
| Smoke emulator: tema | PASS dengan catatan | Keempat tema dan Mode gelap berganti langsung; akun istri login di tema Hijau Daun. Tema tersimpan di HP (`theme.id`, `theme.dark`) dan dipakai lagi setelah restart, tetapi pada sebagian cold start kembali ke bawaan, lihat temuan 1 |
| Smoke emulator: kunci aplikasi | PASS dengan catatan | Kunci aktif lewat PIN layar kunci HP (fallback; sidik jari tidak didaftarkan). Cold start langsung ke "Bekara terkunci" tanpa konten (LockGate di bawah GoRouter asli); latar belakang 70 detik dengan jeda 1 menit, lalu terkunci; "Langsung" terkunci seketika; screenshot aplikasi tetap bisa. Cuplikan multitasking tertutup 3 dari 4 kali, lihat temuan 2 |

Temuan smoke test (belum diperbaiki):

1. **Tema tersimpan tidak selalu dipakai saat cold start.** Bootstrap menunggu `load()` tema paling lama 300 ms lalu memakai bawaan. Di emulator, akses DataStore pertama sering melewati batas itu: 9 dari 15 cold start tampil Jingga Senja/terang meskipun tersimpan `berry`/`dark=true` (debug 6 dari 12, release 3 dari 3); sisanya memuat tema yang benar, jadi masalahnya waktu, bukan penyimpanan. Setelah fallback, layar Tema menampilkan pilihan bawaan dan perubahan berikutnya hanya menulis satu key, sehingga isi penyimpanan dan tampilan bisa tidak sinkron. Perlu dicek di HP fisik; usulan: pakai nilai yang terlambat datang (load ulang setelah frame pertama) atau satu baca gabungan.
2. **Cuplikan multitasking bisa memperlihatkan konten.** Satu kali (latar belakang pertama tepat setelah mengaktifkan kunci, dari halaman Keamanan) cuplikan Recents menampilkan halaman, bukan penutup. Tiga percobaan lain dari Beranda tertutup. Kemungkinan race antara frame penutup dan snapshot Android.
3. **Ketersediaan kunci hanya dicek saat bootstrap.** Setelah PIN layar kunci dipasang saat aplikasi terbuka, menu Keamanan tetap menampilkan "Atur kunci layar HP terlebih dahulu" sampai aplikasi di-restart.
4. **Data akun sebelumnya terlihat setelah ganti akun (sudah ada sebelum branch ini).** Keluar dari suami lalu masuk sebagai istri: Beranda masih menampilkan data suami, termasuk dompet tersembunyinya, sampai di-refresh, dan sapaan tetap "Halo, suami!" sampai cold start. `householdContextProvider` dan `financeDataProvider` tidak di-invalidate saat logout/login.

## Kategori otomatis dari riwayat — 29 November 2026

Branch `feat/auto-category` (di atas `feat/warm-theme`). Saat mengetik keterangan transaksi, muncul chip saran "Saran: kategori · dompet · Keluarga/Pribadi" dari riwayat **milik pengguna sendiri**; baru diterapkan bila diketuk. Riwayat disimpan di Drift (schema v4, tabel `local_description_hints`), bertambah setiap transaksi disimpan (juga saat offline), dan di-seed paling sering sekali sehari per pengguna dari RPC `my_description_hints`. Import CSV memberi kategori per baris dari riwayat yang sama (bisa diubah per baris). Rancangan: `docs/superpowers/specs/2026-11-29-auto-category-from-history-design.md`.

| Area | Status | Hasil |
|---|---|---|
| Logika saran (normalisasi, peringkat, validasi) | DONE | `description_hints.dart`; kategori diarsip/beda cakupan dilewati, dompet pasangan tidak disarankan |
| Drift v4 + penyimpanan hint | DONE | Ikut terhapus oleh `clearUserScopedData` saat ganti akun; tidak termasuk backup |
| RPC `my_description_hints` | DONE (lokal) | Migration `202611290001`; pgTAP 10 assertion (hanya transaksi sendiri; transaksi pasangan, reversed, transfer, tanpa keterangan tidak ikut) |
| Chip saran di form | DONE | Widget test: muncul tanpa mengubah field, ketuk mengisi, tidak ada di mode Transfer/< 3 huruf, kegagalan simpan hint tidak menggagalkan transaksi |
| Import CSV per baris | DONE CODE | Payload per baris teruji; UI preview belum diuji di perangkat |
| Analyzer | PASS* | *Satu info lama `app_lock_controller.dart:153` (curly braces) berasal dari `feat/warm-theme` |
| Flutter test | PASS | 153 test |
| PostgreSQL | PASS | 146 assertion pgTAP (7 file) pada Supabase lokal, lint bersih. Migration diterapkan tambahan tanpa `db reset` karena stack lokal dipakai bersama worktree `feat/warm-theme` |
| Debug APK | PASS | Build dengan `config/local.json` berhasil |
| Smoke emulator | PENDING | Emulator bersama tidak merender UI (layar hitam, frame 1–4 detik); belum diuji: saran setelah catat, mode pesawat, preview import, ganti akun |
| Deploy remote `202611290001` | PENDING | Menunggu persetujuan pengguna |
