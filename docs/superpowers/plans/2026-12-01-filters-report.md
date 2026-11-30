# Filter Transaksi, Laporan Kategori, Grafik, dan Unduh CSV Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tab Transaksi dan halaman Laporan punya bar filter yang sama (Rentang, Kategori, Dompet, Jenis dompet, Cakupan, Reset). Laporan dihitung dari salinan lokal: Total pengeluaran, grafik batang/donat per kategori, daftar kategori dengan persentase, ketuk → daftar transaksi kategori dengan filter yang sama, dan Unduh CSV lewat menu Bagikan Android.

**Architecture:** Semua murni di app, tanpa migration.
- `lib/features/finance/domain/transaction_filter.dart`: `TransactionFilter` (immutable), `resolveFilterRange` (rentang tanggal dari preset + tanggal mulai periode), `applyTransactionFilter` atas baris hasil `foldForDisplay`.
- Filter dilakukan **in-memory atas baris terlipat**, bukan query Drift per filter: lipatan koreksi/pembatalan butuh seluruh rantai (baris asli bisa di luar rentang tanggal), dan `localTransactionsProvider` sudah memegang semua baris terlipat. Indeks Drift tetap dipakai stream yang ada; ukuran data rumah tangga (ribuan baris) aman untuk filter linear.
- `lib/features/finance/domain/category_report.dart`: agregasi pengeluaran per kategori (hanya `EXPENSE` yang `counted`; transfer tidak masuk; ringkasan pribadi pasangan → "Pribadi pasangan") + irisan grafik (≤6 slot warna tetap menurut urutan id kategori, sisanya "Lainnya").
- `lib/features/finance/domain/report_csv.dart`: pembentuk CSV + nama file.
- `lib/features/finance/data/personal_period_store.dart`: tanggal mulai periode pribadi disimpan lokal (SharedPreferences lewat `ThemePreferences`), diambil dari periode PERSONAL aktif setiap Cash Flow dimuat. Server tidak menyinkronkan nilai ini lewat `sync_pull`; menambahkannya butuh migration, yang sengaja dihindari.
- UI: `transaction_filter_bar.dart` (chip + sheet pemilih), `report_page.dart` (Laporan + halaman kategori + Unduh CSV), warna seri grafik di `BekaraPalette.series`.

**Tech Stack:** Flutter, Riverpod 2, Drift, `fl_chart` ^1.3.2, `share_plus` ^12.0.2, `path_provider` (sudah ada).

**Spec:** `docs/superpowers/specs/2026-12-01-filters-report-design.md` · Mockup: `docs/mockup/index.html` mode rencana (`#/home/transaksi`, `#/report`, `#/reportcat/<kategori>`, `#/report~bagikan`).

## Global Constraints

- Worktree `D:\Project\Bekara-report`, branch `feat/report` dari `main`. Flutter `C:\Development\flutter\bin\flutter.bat`.
- Tidak menyentuh production, tidak push, tidak ada migration.
- Teks UI bahasa Indonesia. Commit per task, pesan diakhiri baris `Co-Authored-By`.
- Tanggal dibandingkan per hari kalender (jam diabaikan).
- Akhir: `flutter analyze` bersih, `flutter test` lulus, `flutter build apk --debug --dart-define-from-file=config/local.json` berhasil.

## Review Focus

1. **Batas periode benar.** Tanggal mulai 29–31 di bulan pendek dijepit ke hari terakhir bulan; "Periode ini" memakai tanggal keluarga untuk Keluarga/Semua dan tanggal pribadi untuk Pribadi. → `transaction_filter_test.dart`.
2. **Total laporan = uang yang benar-benar keluar.** Koreksi dihitung nilai terbarunya, pembatalan tidak dihitung, transfer tidak masuk, ringkasan pasangan masuk "Pribadi pasangan". → `category_report_test.dart`.
3. **Filter dompet/jenis dompet menemukan transfer di kedua sisi.** → `transaction_filter_test.dart`.
4. **CSV aman dibuka di spreadsheet.** Escape koma/kutip/baris baru, `yyyy-MM-dd`, nominal tanpa pemisah; sel teks yang diawali `= + - @` diberi awalan `'` (cegah formula injection). → `report_csv_test.dart`.

---

### Task 1: `TransactionFilter` dan rentang periode

**Files:** Create `lib/features/finance/domain/transaction_filter.dart`, `test/features/finance/transaction_filter_test.dart`.

**Interfaces:**
- `enum RangePreset { thisPeriod, lastPeriod, thisMonth, last3Months, thisYear, custom }`
- `enum WalletTypeFilter { all, cash, nonCash }`, `enum ScopeFilter { all, personal, household }`
- `class TransactionFilter { range, customRange, categoryId, walletId, walletType, scope; isDefault; copyWith(...) }`
- `DateRange resolveFilterRange(TransactionFilter, {today, householdStartDay, personalStartDay})`
- `String rangeLabel(TransactionFilter, DateRange)` ("Periode ini · 25 Okt – 24 Nov")
- `List<DisplayTransaction> applyTransactionFilter(items, filter, range, walletTypes)`; `isPartnerSummary(LocalTransaction)`.

- [ ] Test gagal: setiap preset; start day 31 di Februari (kabisat & bukan), 30 di Februari, periode lalu melewati tahun; Pribadi memakai personal day; kategori/dompet/jenis dompet/cakupan; transfer cocok lewat dompet lawan; ringkasan pasangan tidak cocok dengan filter kategori/dompet/jenis dompet.
- [ ] Implementasi → PASS → Commit `feat(finance): transaction filter and period range resolver`

### Task 2: Agregasi kategori + warna seri

**Files:** Create `lib/features/finance/domain/category_report.dart`, `test/features/finance/category_report_test.dart`; Modify `lib/app/theme/bekara_palette.dart` (`series`, `seriesOther`, `seriesPartner`), `test/theme/bekara_palette_test.dart`.

**Interfaces:**
- `CategoryReport buildCategoryReport(List<DisplayTransaction>)` → `total`, `count`, `rows: List<CategoryTotal{key,name,amount}>` urut nominal menurun.
- `List<ChartSlice> chartSlices(CategoryReport, {required List<String> slotOrder})` → ≤6 kategori ber-slot + "Pribadi pasangan" + "Lainnya".
- `const partnerPrivateKey`, `const otherKey`.

- [ ] Test gagal: koreksi (nilai terbaru), batal (tidak dihitung), transfer/pemasukan tidak masuk, pasangan → "Pribadi pasangan", slot per urutan id, kategori slot ≥6 → Lainnya.
- [ ] PASS → Commit `feat(finance): category expense report and chart slices`

### Task 3: Pembentuk CSV

**Files:** Create `lib/features/finance/domain/report_csv.dart`, `test/features/finance/report_csv_test.dart`.

**Interfaces:** `String buildReportCsv(items, {walletTypes})` (baris batal tidak ikut, CRLF), `String reportFileName(DateRange)` → `laporan-2026-10-25-2026-11-24.csv`.

- [ ] Test gagal → PASS → Commit `feat(finance): report CSV builder`

### Task 4: Tanggal mulai periode pribadi lokal + provider filter

**Files:** Create `lib/features/finance/data/personal_period_store.dart`, `lib/features/finance/presentation/filter_providers.dart`, `test/features/finance/personal_period_store_test.dart`; Modify `lib/features/cash_flow/presentation/cash_flow_page.dart` (simpan dari periode PERSONAL aktif).

**Interfaces:** `PersonalPeriodStore.read(userId)`, `.rememberFromPeriodStart(userId, DateTime start)`; `personalStartDayProvider`, `transactionsFilterProvider`, `reportFilterProvider` (reset saat akun berganti), `walletTypesProvider`.

- [ ] Test gagal (31 → periode mulai 28 Feb tetap 31; 25 → 25) → PASS → Commit `feat(finance): remember personal period start day locally`

### Task 5: Bar filter di tab Transaksi

**Files:** Create `lib/features/finance/presentation/transaction_filter_bar.dart`, `test/features/finance/transaction_filter_bar_test.dart`; Modify `finance_home_page.dart`, `transactions_tab.dart`.

- [ ] Widget test gagal: chip tampil, pilih kategori → daftar terfilter + "N transaksi", Reset muncul dan mengembalikan bawaan, kosong → "Tidak ada transaksi untuk filter ini."
- [ ] PASS → Commit `feat(finance): filter bar on Transaksi tab`

### Task 6: Laporan lokal, grafik, halaman kategori, Unduh CSV

**Files:** Create `lib/features/finance/presentation/report_page.dart`, `lib/features/finance/data/report_sharer.dart`, `test/features/finance/report_page_test.dart`; Modify `finance_home_page.dart` (hapus `categoryReportProvider`/`_ReportTab`, `openReport` → `ReportPage`), `pubspec.yaml`.

- [ ] Widget test gagal: Total pengeluaran, toggle batang/donat (`BarChart`/`PieChart`), ketuk baris → halaman kategori dengan filter yang sama, Unduh CSV memanggil sharer palsu dengan nama file dan isi.
- [ ] PASS → Commit `feat(finance): local Laporan with charts and CSV share`

### Task 7: Status + verifikasi akhir

- [ ] Update `docs/implementation-status.md`; `flutter analyze`, `flutter test`, debug APK. Commit `docs: filters and report status`.
