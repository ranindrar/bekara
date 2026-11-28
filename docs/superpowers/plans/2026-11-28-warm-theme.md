# Tampilan "Hangat" dengan Tema Warna — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mengganti tampilan Bekara yang kaku dengan sistem desain "Hangat" yang punya 5 tema (bawaan Jingga Senja), form berupa bottom sheet, dan navigasi 5 tab, serta kunci aplikasi opsional (biometrik/PIN HP), tanpa mengubah logika bisnis.

**Architecture:** Token warna per tema disimpan sebagai `ThemeExtension<BekaraPalette>`, lalu `buildAppTheme()` membangun `ThemeData` Material 3 dari token itu. Pilihan tema dipegang Riverpod `Notifier` dan disimpan lewat abstraksi `ThemePreferences` (implementasi `shared_preferences`). Komponen bersama ada di `lib/ui/`. Layar lama dipindah ke komponen itu tanpa menyentuh service atau RPC.

**Tech Stack:** Flutter 3.44.8 / Dart 3.12.2, Material 3, flutter_riverpod 2, go_router, intl, shared_preferences (baru), font Plus Jakarta Sans (aset, OFL).

**Spec:** `docs/superpowers/specs/2026-11-28-warm-theme-design.md` dan `docs/superpowers/specs/2026-11-28-app-lock-design.md` (Task 10–11)

## Global Constraints

- Tidak mengubah service, RPC, validasi, privasi, maupun alur data. Hanya layer presentasi, tema, dan preferensi lokal.
- Paket baru hanya `shared_preferences` dan `local_auth` (Task 10). Tanpa paket animasi atau UI kit.
- Font Plus Jakarta Sans bobot 400, 600, 700, 800 saja; total aset font < 400 KB.
- Radius: kartu 22, sheet 28 (atas), tombol 16, isian 14.
- Kolom isian filled (latar card, garis tipis `track`, garis accent saat fokus).
- Tema bawaan **Jingga Senja**, `ThemeMode.light`. Mode gelap = palet **Malam Hangat** untuk semua tema.
- Navigasi 5 tab: Beranda, Transaksi, Dompet, Kredit, Lainnya. Lainnya berisi Cash Flow, Laporan, Kategori, Tema tampilan, Keluar.
- Tombol cepat Beranda: Catat → sheet transaksi; Transfer → sheet transaksi mode transfer; Tagihan → halaman Cash Flow di bagian "Tagihan rutin".
- Ikon Material di dalam kotak `soft`, bukan emoji. Tema disimpan per HP, tidak dikirim ke Supabase/backup.
- Semua 24 form `showDialog` dipindah ke `BekaraSheet`. Dialog konfirmasi ya/tidak boleh tetap berupa dialog.
- Teks UI berbahasa Indonesia. Kontras teks utama minimal WCAG AA (4.5:1) di setiap tema.
- Setiap task diakhiri `flutter analyze` bersih dan `flutter test` lulus (pakai `C:\Development\flutter\bin\flutter.bat`).

## Review Focus

1. **Keyboard menutupi isian di sheet** pada layar kecil. Isian terbawah dan tombol Simpan harus tetap bisa dijangkau saat keyboard terbuka. Test di Task 3 (`BekaraSheet keeps primary button visible with keyboard`).
2. **Nominal sangat besar atau nama dompet panjang** (Rp 1.234.567.890, nama 40 karakter) tidak boleh overflow di kartu hero dan daftar. Test di Task 3 (`formatRupiah compact`) dan Task 5 (`HeroBalanceCard does not overflow with long amount`).
3. **Preferensi tema rusak atau id tidak dikenal** (mis. versi lama menyimpan "ungu") harus kembali ke Jingga Senja tanpa crash. Test di Task 2 (`unknown stored theme falls back to jingga`).
4. **Banner pending-sync** dulu melompat ke tab indeks 5. Setelah navigasi berubah, banner harus membuka halaman Cash Flow. Test di Task 4 (`pending sync banner opens cash flow page`).
5. **Warna semantik di mode gelap** (pemasukan/pengeluaran/error) harus tetap terbaca di latar Malam Hangat. Test di Task 1 (`semantic colors meet contrast on every palette`).

## Precondition

Working tree saat ini berisi perubahan fitur visibilitas dompet yang belum di-commit. Commit itu dulu terpisah (atas izin product owner), lalu kerjakan rencana ini di branch baru `feat/warm-theme`.

---

### Task 1: Palet, font, dan `buildAppTheme`

**Files:**
- Create: `lib/app/theme/bekara_palette.dart`
- Modify: `lib/app/theme.dart` (ganti seluruh isi)
- Create: `assets/fonts/PlusJakartaSans-{Regular,SemiBold,Bold,ExtraBold}.ttf`, `assets/fonts/OFL.txt`
- Modify: `pubspec.yaml` (blok `fonts:`)
- Test: `test/theme/bekara_palette_test.dart`

**Interfaces:**
- Produces:
  - `enum BekaraThemeId { jingga, daun, laut, berry }` (tema terang yang bisa dipilih) dan `String get label` → "Jingga Senja", "Hijau Daun", "Biru Laut", "Merah Berry".
  - `class BekaraPalette extends ThemeExtension<BekaraPalette>` dengan field `Color background, card, ink, muted, soft, track, accent, accent2, accentInk, number, income, expense, error` serta `Brightness brightness`; `copyWith`, `lerp`.
  - `BekaraPalette paletteFor(BekaraThemeId id)` dan `const BekaraPalette malamHangat`.
  - `ThemeData buildAppTheme(BekaraPalette palette)`.
  - `extension BekaraThemeX on BuildContext { BekaraPalette get palette; }`.

- [ ] **Step 1: Catat ukuran APK release sebelum perubahan** — `flutter.bat build apk --release --dart-define-from-file=config/dev.json`, simpan ukuran `build/app/outputs/flutter-apk/app-release.apk` di catatan task (dipakai di Task 10).
- [ ] **Step 2: Tulis test gagal**

```dart
test('jingga palette matches approved mockup', () {
  final p = paletteFor(BekaraThemeId.jingga);
  expect(p.background, const Color(0xFFFFF8EF));
  expect(p.accent, const Color(0xFFE07A3F));
  expect(p.number, const Color(0xFF2D6A5F));
});
test('ink text meets AA contrast on every palette', () {
  for (final p in [...BekaraThemeId.values.map(paletteFor), malamHangat]) {
    expect(contrastRatio(p.ink, p.background), greaterThanOrEqualTo(4.5));
    expect(contrastRatio(p.ink, p.card), greaterThanOrEqualTo(4.5));
  }
});
test('semantic colors meet contrast on every palette', () {
  for (final p in [...BekaraThemeId.values.map(paletteFor), malamHangat]) {
    for (final c in [p.income, p.expense, p.error]) {
      expect(contrastRatio(c, p.card), greaterThanOrEqualTo(3.0)); // teks tebal/angka
    }
  }
});
test('buildAppTheme exposes palette and font', () {
  final t = buildAppTheme(paletteFor(BekaraThemeId.laut));
  expect(t.extension<BekaraPalette>()!.accent, const Color(0xFF2F6FB0));
  expect(t.textTheme.bodyMedium!.fontFamily, 'PlusJakartaSans');
  expect(t.useMaterial3, isTrue);
});
```

`contrastRatio(Color a, Color b) -> double` dibuat di `bekara_palette.dart` (rumus luminansi relatif WCAG 2.1).

- [ ] **Step 3: Jalankan test** — `flutter.bat test test/theme/bekara_palette_test.dart`. Expected: FAIL (file/simbol belum ada).
- [ ] **Step 4: Implementasi.** Nilai warna diambil persis dari tabel spec §5.1. Warna semantik terang: income `#2E7D5B`, expense `#C2571A`, error `#B3261E`; Malam Hangat: income `#7FD1A8`, expense `#F4A36B`, error `#F2B8B5`. Bila test kontras gagal, gelapkan/terangkan sedikit (tetap dalam karakter) lalu catat nilai akhirnya di spec. `buildAppTheme` mengatur `colorScheme` (primary=accent, onPrimary=putih untuk terang / `#1B1A1F` untuk gelap, surface=card, onSurface=ink), `scaffoldBackgroundColor`, `fontFamily: 'PlusJakartaSans'`, `cardTheme` (radius 22, elevasi 0, warna card), `inputDecorationTheme` (filled, `fillColor` card, radius 14, `enabledBorder` track 1px, `focusedBorder` accent 1.5px, `floatingLabelBehavior.always`), `filledButtonTheme`/`elevatedButtonTheme` (radius 16, tinggi 52), `navigationBarTheme` (latar card, indikator soft, label aktif accent), `floatingActionButtonTheme` (accent, radius 16), `bottomSheetTheme` (latar background, radius atas 28, `showDragHandle: true`), `dialogTheme` (radius 22), `extensions: [palette]`. Unduh 4 file TTF dan `OFL.txt` dari repo resmi `github.com/tokotype/PlusJakartaSans` (folder `fonts/ttf`), daftarkan di `pubspec.yaml` sebagai family `PlusJakartaSans` dengan weight 400/600/700/800. Pastikan total < 400 KB (subset tidak diwajibkan bila sudah di bawah batas).
- [ ] **Step 5: Jalankan test** — `flutter.bat test test/theme/bekara_palette_test.dart`. Expected: PASS. Lalu `flutter.bat analyze` dan `flutter.bat test`: bersih/lulus (sementara `bekara_app.dart` memanggil `buildAppTheme(paletteFor(BekaraThemeId.jingga))`).
- [ ] **Step 6: Commit** — `git add lib/app assets/fonts pubspec.yaml test/theme && git commit -m "feat(ui): add warm theme palettes and app theme"`

### Task 2: Preferensi dan controller tema

**Files:**
- Create: `lib/app/theme/theme_preferences.dart`, `lib/app/theme/theme_controller.dart`
- Modify: `lib/app/bekara_app.dart`, `lib/app/bootstrap.dart`, `pubspec.yaml` (`shared_preferences`)
- Test: `test/theme/theme_controller_test.dart`

**Interfaces:**
- Consumes: `BekaraThemeId`, `paletteFor`, `malamHangat`, `buildAppTheme` (Task 1).
- Produces:
  - `abstract class ThemePreferences { Future<String?> read(String key); Future<void> write(String key, String value); }`, `class InMemoryThemePreferences implements ThemePreferences`, `class SharedThemePreferences implements ThemePreferences` (pakai `SharedPreferencesAsync`).
  - `final themePreferencesProvider = Provider<ThemePreferences>((_) => InMemoryThemePreferences());`; di-override di `bootstrap.dart` dengan `SharedThemePreferences()`.
  - `class ThemeSettings { final BekaraThemeId themeId; final bool darkMode; final bool followSystem; ThemeMode get themeMode; }` (`followSystem` → `ThemeMode.system`, kalau tidak `darkMode` → `dark`, kalau tidak `light`).
  - `final themeControllerProvider = NotifierProvider<ThemeController, ThemeSettings>(...)` dengan `Future<void> load()`, `Future<void> setTheme(BekaraThemeId id)`, `Future<void> setDarkMode(bool on)`, `Future<void> setFollowSystem(bool on)`. Key penyimpanan: `theme.id`, `theme.dark`, `theme.followSystem`.

- [ ] **Step 1: Tulis test gagal**

```dart
test('defaults to jingga light', () {
  final c = ProviderContainer(); addTearDown(c.dispose);
  final s = c.read(themeControllerProvider);
  expect(s.themeId, BekaraThemeId.jingga);
  expect(s.themeMode, ThemeMode.light);
});
test('persists and reloads choice', () async {
  final prefs = InMemoryThemePreferences();
  final c1 = ProviderContainer(overrides: [themePreferencesProvider.overrideWithValue(prefs)]);
  await c1.read(themeControllerProvider.notifier).setTheme(BekaraThemeId.laut);
  await c1.read(themeControllerProvider.notifier).setDarkMode(true);
  final c2 = ProviderContainer(overrides: [themePreferencesProvider.overrideWithValue(prefs)]);
  await c2.read(themeControllerProvider.notifier).load();
  expect(c2.read(themeControllerProvider).themeId, BekaraThemeId.laut);
  expect(c2.read(themeControllerProvider).themeMode, ThemeMode.dark);
});
test('unknown stored theme falls back to jingga', () async {
  final prefs = InMemoryThemePreferences()..write('theme.id', 'ungu');
  final c = ProviderContainer(overrides: [themePreferencesProvider.overrideWithValue(prefs)]);
  await c.read(themeControllerProvider.notifier).load();
  expect(c.read(themeControllerProvider).themeId, BekaraThemeId.jingga);
});
test('followSystem wins over darkMode', () async {
  final c = ProviderContainer();
  await c.read(themeControllerProvider.notifier).setDarkMode(true);
  await c.read(themeControllerProvider.notifier).setFollowSystem(true);
  expect(c.read(themeControllerProvider).themeMode, ThemeMode.system);
});
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/theme/theme_controller_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implementasi** sesuai Interfaces. `bootstrap.dart` memanggil `load()` sebelum `runApp`, dengan menunggu maksimal 300 ms, setelah itu lanjut dengan default. `BekaraApp` me-`watch` provider: `theme: buildAppTheme(paletteFor(s.themeId))`, `darkTheme: buildAppTheme(malamHangat)`, `themeMode: s.themeMode`.
- [ ] **Step 4: Jalankan** test file tadi, lalu `flutter.bat analyze` dan `flutter.bat test`. Expected: lulus semua, termasuk `test/widget_test.dart` yang ada (provider default in-memory).
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): persist theme choice per device"`

### Task 3: Komponen bersama `lib/ui/`

**Files:**
- Create: `lib/ui/money.dart`, `lib/ui/bekara_sheet.dart`, `lib/ui/choice_cards.dart`, `lib/ui/form_section.dart` (berisi `FormSection`, `HintBox`, `SectionHeader`), `lib/ui/tiles.dart` (berisi `IconTile`, `EmptyState`), `lib/ui/hero_balance_card.dart` (berisi `HeroBalanceCard`, `QuickActionChips`, `QuickAction`), `lib/ui/ui.dart` (barrel export)
- Modify: `finance_home_page.dart:1034`, `credit_page.dart:1187`, `cash_flow_page.dart:868` (hapus `_money`, pakai `formatRupiah`)
- Test: `test/ui/money_test.dart`, `test/ui/bekara_sheet_test.dart`, `test/ui/choice_cards_test.dart`

**Interfaces:**
- Consumes: `context.palette` (Task 1).
- Produces:
  - `String formatRupiah(Object? value, {bool compact = false})`: menerima num/String/null; null atau tidak valid → "Rp 0".
  - `class MoneyText extends StatelessWidget { MoneyText(Object? value, {bool compact, MoneyTone tone, TextStyle? style}) }`, `enum MoneyTone { neutral, income, expense, number }`.
  - `class BekaraSheet { static Future<T?> show<T>(BuildContext context, {required String title, String? subtitle, required WidgetBuilder builder, String? primaryLabel, FutureOr<T?> Function()? onPrimary, bool primaryEnabled = true}) }`. Sheet scrollable dan `isScrollControlled`, padding bawah = `MediaQuery.viewInsetsOf(context).bottom`. Tombol utama lebar di bawah. "Batal" berupa teks dan mengembalikan `null`. `onPrimary` yang mengembalikan nilai non-null menutup sheet dengan nilai itu; yang mengembalikan `null` membuat sheet tetap terbuka (dipakai untuk validasi). `builder` boleh memakai `StatefulBuilder`.
  - `class ChoiceCards<T> extends StatelessWidget { ChoiceCards({required List<ChoiceOption<T>> options, required T value, required ValueChanged<T> onChanged}) }`, `class ChoiceOption<T> { final T value; final String label; final IconData icon; }`.
  - `FormSection(String label, {required List<Widget> children})`, `HintBox(String text)`, `SectionHeader(String title, {Widget? action})`.
  - `IconTile(IconData icon, {double size = 34})`, `EmptyState({required IconData icon, required String message})`.
  - `HeroBalanceCard({required String title, required Object? amount, String? caption, double? progress, String? progressLabel, String? progressTrailing})`.
  - `QuickActionChips({required List<QuickAction> actions})`, `class QuickAction { final IconData icon; final String label; final VoidCallback onTap; }`.

- [ ] **Step 1: Tulis test gagal**

```dart
// money_test.dart
expect(formatRupiah('28080000'), 'Rp 28.080.000');
expect(formatRupiah(4530000, compact: true), 'Rp 4,53 jt');
expect(formatRupiah(750000, compact: true), 'Rp 750 rb');
expect(formatRupiah(1234567890, compact: true), 'Rp 1,23 M');
expect(formatRupiah(null), 'Rp 0');
expect(formatRupiah('abc'), 'Rp 0');
expect(formatRupiah('-50000'), '-Rp 50.000');

// bekara_sheet_test.dart
testWidgets('returns value from primary action', ...)   // tap "Simpan" → hasil 'ok'
testWidgets('cancel returns null', ...)
testWidgets('onPrimary returning null keeps sheet open', ...)
testWidgets('BekaraSheet keeps primary button visible with keyboard', (t) async {
  t.view.physicalSize = const Size(720, 1280); t.view.devicePixelRatio = 2;
  // MediaQuery viewInsets.bottom = 300 + 8 TextField; scroll ke field terakhir;
  // expect(find.text('Simpan').hitTestable(), findsOneWidget);
});

// choice_cards_test.dart
testWidgets('tapping option reports its value and marks it selected', ...)
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/ui`. Expected: FAIL.
- [ ] **Step 3: Implementasi** komponen sesuai Interfaces. Gaya diambil dari `context.palette` dan tema (mockup `warm-themes.html`). `formatRupiah` memakai `NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0)`; mode compact memakai satuan rb/jt/M dengan maksimal 2 desimal (koma), tanpa nol di belakang. Ganti 3 `_money` lama dengan `formatRupiah`.
- [ ] **Step 4: Jalankan** `flutter.bat test test/ui`, lalu `flutter.bat analyze` dan `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): add shared warm components and rupiah formatter"`

### Task 4: Navigasi 5 tab, tab Lainnya, dan layar Tema

**Files:**
- Create: `lib/features/more/presentation/more_tab.dart`, `lib/features/settings/presentation/theme_settings_page.dart`
- Modify: `lib/features/finance/presentation/finance_home_page.dart:52-200` (titles, IndexedStack, banner, FAB, NavigationBar, menu ⋮), `lib/features/cash_flow/presentation/cash_flow_page.dart:86-150` (parameter section awal)
- Test: `test/features/more_tab_test.dart`, `test/features/theme_settings_page_test.dart`

**Interfaces:**
- Consumes: `themeControllerProvider`, `BekaraThemeId.label`, `paletteFor` (Task 1–2), `SectionHeader`, `IconTile` (Task 3).
- Produces:
  - `MoreTab({required VoidCallback onCashFlow, required VoidCallback onReport, required VoidCallback onCategory, required VoidCallback onTheme, required VoidCallback onLogout})`, daftar berurutan: Cash Flow, Laporan, Kategori, Tema tampilan, Keluar.
  - `ThemeSettingsPage()` (Scaffold lengkap): grid 4 tema terang (3 titik warna: accent, soft, number + label), switch "Mode gelap" dan "Ikuti pengaturan HP".
  - `enum CashFlowSection { top, recurring }`; `CashFlowPage({..., CashFlowSection initialSection = CashFlowSection.top})` yang menggulir ke judul "Tagihan rutin" (GlobalKey + `Scrollable.ensureVisible`) bila `recurring`.
  - Di `_FinanceHomePageState`: `void openCashFlow({CashFlowSection section = CashFlowSection.top})` dan `void openReport()` (push `MaterialPageRoute` berisi `Scaffold(appBar: AppBar(title: ...), body: ...)` memakai widget yang sudah ada).
  - Indeks tab baru: 0 Beranda, 1 Transaksi, 2 Dompet, 3 Kredit, 4 Lainnya. FAB tetap muncul di Transaksi (1) dan Dompet (2).

- [ ] **Step 1: Tulis test gagal**

```dart
testWidgets('MoreTab lists entries in order and fires callbacks', ...);
// urutan teks: 'Cash Flow','Laporan','Kategori','Tema tampilan','Keluar'; tap 'Tema tampilan' → onTheme dipanggil
testWidgets('ThemeSettingsPage switches theme and dark mode', (t) async {
  // ProviderScope(InMemoryThemePreferences), MaterialApp(home: ThemeSettingsPage())
  // tap 'Biru Laut' → container.read(themeControllerProvider).themeId == BekaraThemeId.laut
  // tap switch 'Mode gelap' → themeMode == ThemeMode.dark
});
testWidgets('pending sync banner opens cash flow page', ...);
// FinanceHomePage dengan financeDataProvider di-override berisi pendingSync > 0;
// tap banner → find.widgetWithText(AppBar, 'Cash Flow') findsOneWidget
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/features`. Expected: FAIL.
- [ ] **Step 3: Implementasi.** NavigationBar 5 tujuan (ikon: `home_outlined`, `receipt_long_outlined`, `account_balance_wallet_outlined`, `credit_card_outlined`, `grid_view_rounded`). Laporan dan Cash Flow keluar dari IndexedStack dan dibuka lewat `openReport`/`openCashFlow`. Kategori memanggil `_showCategoryDialog` yang sudah ada. Keluar memanggil `authServiceProvider.signOut()` yang sudah ada. Hapus `PopupMenuButton` bila kosong; tombol refresh tetap ada. Banner pending-sync memanggil `openCashFlow()`. Judul AppBar mengikuti 5 tab ("Ringkasan", "Transaksi", "Dompet", "Kredit", "Lainnya").
- [ ] **Step 4: Jalankan** `flutter.bat test test/features`, lalu `flutter.bat analyze` dan `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): five-tab navigation with Lainnya and theme settings"`

### Task 5: Beranda Hangat

**Files:**
- Create: `lib/features/finance/presentation/dashboard_tab.dart` (pindahan `_DashboardTab` + `_Metric` dari `finance_home_page.dart:1040-1128`)
- Modify: `finance_home_page.dart` (pakai `DashboardTab`, hubungkan aksi cepat)
- Test: `test/features/dashboard_tab_test.dart`

**Interfaces:**
- Consumes: `HeroBalanceCard`, `QuickActionChips`, `QuickAction`, `IconTile`, `MoneyText`, `SectionHeader` (Task 3); `openCashFlow(section: CashFlowSection.recurring)` (Task 4).
- Produces: `DashboardTab({required String displayName, required String householdName, required Map<String, dynamic> dashboard, required List<Map<String, dynamic>> wallets, required VoidCallback onRecord, required VoidCallback onTransfer, required VoidCallback onBills})`. Juga `IconData walletIcon(String walletType)` (BANK_ACCOUNT→`account_balance`, CASH→`payments`, E_WALLET→`phone_iphone`, SAVING→`savings`, lain→`account_balance_wallet`) yang dipakai di Task 7.

- [ ] **Step 1: Tulis test gagal**

```dart
testWidgets('shows greeting, hero total and wallets', (t) async {
  // dashboard: {'totalBalance':'28080000.00','monthlyIncome':'0','monthlyExpense':'670000.00'}
  expect(find.text('Halo, suami!'), findsOneWidget);
  expect(find.text('Rumah Demo'), findsOneWidget);
  expect(find.text('Bekal keluarga saat ini'), findsOneWidget);
  expect(find.text('Rp 28.080.000'), findsOneWidget);
  expect(find.text('Dompet kita'), findsOneWidget);
});
testWidgets('quick actions fire callbacks', ...); // tap 'Catat','Transfer','Tagihan'
testWidgets('HeroBalanceCard does not overflow with long amount', (t) async {
  t.view.physicalSize = const Size(640, 1136); t.view.devicePixelRatio = 2;
  // amount '1234567890123', nama dompet 40 karakter → expect(t.takeException(), isNull)
});
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/features/dashboard_tab_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implementasi.** Hero: judul "Bekal keluarga saat ini", angka `totalBalance`, caption "Masuk {income} · Keluar {expense} bulan ini". Progress anggaran hanya ditampilkan bila datanya ada di `dashboard`; RPC sekarang tidak mengirimnya, jadi progress tidak tampil (non-tujuan: tanpa fitur baru). Daftar "Dompet kita": `IconTile(walletIcon(type))`, nama, label "Bersama"/"Pribadi"/"Pribadi · disembunyikan", nominal compact. Di `finance_home_page.dart`: Catat → `_showTransactionDialog(wallets)`, Transfer → `_showTransactionDialog(wallets, transfer: true)` (tambah parameter opsional ke fungsi yang ada untuk nilai awal toggle transfer), Tagihan → `openCashFlow(section: CashFlowSection.recurring)`. `displayName` diambil dari `contextData` (fallback bagian lokal email).
- [ ] **Step 4: Jalankan** test file, lalu `flutter.bat analyze` dan `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): warm dashboard with quick actions"`

### Task 6: Form keuangan ke `BekaraSheet`

**Files:**
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (`_showWalletDialog`, `_showCategoryDialog`, `_showTransactionDialog`, `_correctTransaction`, `_reconcileWallet`, `_showAttachments`; 6 `showDialog`)
- Test: `test/features/finance_sheets_test.dart`

**Interfaces:**
- Consumes: `BekaraSheet.show`, `ChoiceCards`, `ChoiceOption`, `FormSection`, `HintBox` (Task 3).
- Produces: tidak ada API baru. Signature fungsi pemanggil dan service tetap, kecuali parameter opsional `transfer` dari Task 5.

- [ ] **Step 1: Tulis test gagal** — `testWidgets('wallet sheet uses choice cards and hides partner switch when shared', ...)`. Override `financeServiceProvider` dengan fake yang merekam argumen `createWallet`. Buka sheet "Tambah dompet". Pilih kartu "Dompet bersama", lalu `expect(find.text('Terlihat oleh pasangan'), findsNothing)`. Isi nama "Kas", tap "Simpan", lalu `expect(fake.lastShared, isTrue)`. Kedua: `testWidgets('transaction sheet keeps open on invalid amount', ...)`. Tap "Simpan" tanpa nominal: sheet masih ada dan pesan validasi yang sama dengan sekarang tampil.
- [ ] **Step 2: Jalankan** — Expected: FAIL (masih AlertDialog).
- [ ] **Step 3: Implementasi.** Setiap `showDialog` form diganti `BekaraSheet.show`; logika validasi dan pemanggilan service dipindah ke `onPrimary` tanpa perubahan perilaku. Enum pendek memakai `ChoiceCards`: Pemasukan/Pengeluaran/Transfer, Pribadi/Keluarga, Pribadi/Bersama, jenis dompet (4 opsi). Kelompokkan isian dengan `FormSection`. Toggle "Terlihat oleh pasangan" tetap, hanya tampil bila tidak bersama. Daftar lampiran: sheet tanpa tombol utama.
- [ ] **Step 4: Jalankan** test file, `flutter.bat analyze`, `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): finance forms as warm bottom sheets"`

### Task 7: Tab Transaksi, Dompet, dan halaman Laporan

**Files:**
- Create: `lib/features/finance/domain/transaction_grouping.dart`
- Modify: `finance_home_page.dart` (`_TransactionsTab`, `_WalletsTab`, `_ReportTab`)
- Test: `test/transaction_grouping_test.dart`

**Interfaces:**
- Consumes: `walletIcon` (Task 5), `IconTile`, `MoneyText`, `EmptyState` (Task 3).
- Produces: `List<TransactionDay> groupTransactionsByDate(List<Map<String, dynamic>> rows, {DateTime? today})`, `class TransactionDay { final DateTime date; final String label; final List<Map<String, dynamic>> items; }`. Label: "Hari ini", "Kemarin", atau `EEEE, d MMM` (id_ID). Urutan tanggal turun, urutan item di dalam hari dipertahankan.

- [ ] **Step 1: Tulis test gagal**

```dart
final today = DateTime(2026, 11, 28);
final days = groupTransactionsByDate([
  {'id':'a','transaction_date':'2026-11-28'}, {'id':'b','transaction_date':'2026-11-27'},
  {'id':'c','transaction_date':'2026-11-28'}, {'id':'d','transaction_date':'2026-11-20'},
], today: today);
expect(days.map((d) => d.label), ['Hari ini', 'Kemarin', 'Jumat, 20 Nov']);
expect(days.first.items.map((e) => e['id']), ['a', 'c']);
expect(groupTransactionsByDate([], today: today), isEmpty);
```

- [ ] **Step 2: Jalankan** — Expected: FAIL.
- [ ] **Step 3: Implementasi** grouping. Lalu restyle:
  - **Transaksi:** header per hari; item memakai `IconTile` (ikon per `kind`: INCOME `south_west`, EXPENSE `north_east`, TRANSFER `swap_horiz`, REVERSAL `undo`, BILL_PAYMENT `credit_score`), deskripsi atau "Transaksi pribadi" bila null, wallet_name, `MoneyText` dengan tone income/expense. Aksi long-press dan lampiran yang ada tetap.
  - **Dompet:** kartu dengan `IconTile(walletIcon)`, label visibilitas, toggle ikon mata (Task sebelumnya) tetap.
  - **Laporan:** baris kategori dengan bar progress accent relatif terhadap kategori terbesar.
  - `EmptyState` untuk daftar kosong, dengan teks lama dipertahankan ("Tambahkan dompet pertama Anda.", "Belum ada pengeluaran bulan ini.").
- [ ] **Step 4: Jalankan** test, `flutter.bat analyze`, `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): warm transactions, wallets and report"`

### Task 8: Halaman Kredit

**Files:**
- Modify: `lib/features/credit/presentation/credit_page.dart` (8 `showDialog`, `_MetricCard`, kartu akun/tagihan)
- Test: `test/features/credit_sheets_test.dart`

**Interfaces:**
- Consumes: `BekaraSheet`, `ChoiceCards`, `FormSection`, `HintBox`, `HeroBalanceCard`, `MoneyText`, `IconTile` (Task 3).
- Produces: `final creditServiceProvider = Provider<CreditService>((ref) => CreditService(ref.read(supabaseClientProvider)!, ref.read(appDatabaseProvider)));` di `credit_page.dart`. Getter `_credit` (baris 31–34) diganti `ref.read(creditServiceProvider)` agar bisa di-override di test. Perilaku tidak berubah.

- [ ] **Step 1: Tulis test gagal** — `testWidgets('credit account sheet groups fields and shows cycle hint', ...)`. Override `creditServiceProvider` dengan fake. Buka "Tambah akun kredit". Lalu:
  - `expect(find.text('Kartu kredit'), findsOneWidget)` dan `'PayLater'` sebagai kartu pilihan.
  - `FormSection` "Detail kartu" dan "Siklus tagihan" tampil.
  - `HintBox` mengandung "tanggal tutup".
  - Memilih PayLater membuat kartu "Keluarga" disabled/tersembunyi (aturan lama: PayLater selalu PRIBADI).
  - Tap "Simpan" dengan data valid memanggil `fake.createAccount` dengan `statementDay`/`dueDay` yang diisi.
- [ ] **Step 2: Jalankan** — Expected: FAIL.
- [ ] **Step 3: Implementasi.** Semua form kredit (akun, ubah akun, pembelian, bayar tagihan, refund, rekonsiliasi, notifikasi/detail tagihan) memakai `BekaraSheet`. Label "Cutoff (1–31)" menjadi "Tanggal tutup tagihan" dan "Jatuh tempo" menjadi "Tanggal jatuh tempo", keduanya utuh tanpa terpotong. HintBox berisi "Lihat tanggal tutup & jatuh tempo di lembar tagihan kartu Anda." Ringkasan atas memakai `HeroBalanceCard` (total kewajiban), kartu akun memakai `IconTile(Icons.credit_card)` atau `Icons.shopping_bag` untuk PayLater.
- [ ] **Step 4: Jalankan** test, `flutter.bat analyze`, `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): warm credit page and sheets"`

### Task 9: Cash Flow, Login, Onboarding, Bootstrap

**Files:**
- Modify: `lib/features/cash_flow/presentation/cash_flow_page.dart` (8 `showDialog`, `_ForecastCard`, `_SectionTitle`), `lib/features/auth/presentation/auth_page.dart`, `lib/features/household/presentation/household_onboarding_page.dart`, `lib/features/bootstrap/presentation/bootstrap_page.dart` (2 `showDialog`)
- Test: `test/features/cash_flow_sheets_test.dart`, `test/widget_test.dart` (pertahankan)

**Interfaces:**
- Consumes: komponen Task 3; `CashFlowSection` (Task 4).
- Produces: tidak ada API baru.

- [ ] **Step 1: Tulis test gagal** — `testWidgets('recurring obligation sheet uses choice cards for frequency', ...)`. Fake `cashFlowServiceProvider`. Buka sheet "Tagihan rutin". Pilihan "Mingguan"/"Bulanan" berupa `ChoiceCards`, lalu "Simpan" memanggil fake dengan frekuensi terpilih. Juga `testWidgets('onboarding offers create or join as choice cards', ...)`: dua kartu "Buat household" dan "Gabung dengan kode".
- [ ] **Step 2: Jalankan** — Expected: FAIL.
- [ ] **Step 3: Implementasi.** Cash Flow: `_ForecastCard` menjadi `HeroBalanceCard` ("Batas aman harian" sebagai angka utama, saldo bebas dan sisa hari sebagai caption), semua form menjadi `BekaraSheet`, dan `_SectionTitle` diganti `SectionHeader`. Login: logo dalam `IconTile` besar, kalimat sapaan yang ada dipertahankan, isian filled, tombol penuh; teks yang dicek `widget_test.dart` ("Masuk", "Belum punya akun? Daftar", "Nama") tidak diubah. Onboarding: `ChoiceCards` + `HintBox`. Bootstrap: palet saja; teks "Fondasi aplikasi siap", "Database offline", "Supabase" dipertahankan.
- [ ] **Step 4: Jalankan** test, `flutter.bat analyze`, `flutter.bat test`. Expected: PASS. Pastikan `grep -c showDialog` di semua file presentasi hanya menyisakan dialog konfirmasi ya/tidak.
- [ ] **Step 5: Commit** — `git commit -m "feat(ui): warm cash flow, auth, onboarding and bootstrap"`

### Task 10: Pengaturan dan logika kunci aplikasi

Spec: `docs/superpowers/specs/2026-11-28-app-lock-design.md`.

**Files:**
- Create: `lib/app/security/app_lock_controller.dart`, `lib/app/security/device_authenticator.dart`
- Modify: `pubspec.yaml` (`local_auth`), `android/app/src/main/kotlin/id/bekara/app/MainActivity.kt` (`FlutterFragmentActivity`), `android/app/src/main/AndroidManifest.xml` (`<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`), `lib/app/bootstrap.dart` (override authenticator, `load()`)
- Test: `test/security/app_lock_controller_test.dart`

**Interfaces:**
- Consumes: `ThemePreferences` + `themePreferencesProvider` (Task 2) sebagai penyimpanan key-value. Dipakai ulang; tidak dibuat penyimpanan kedua.
- Produces:
  - `abstract class DeviceAuthenticator { Future<bool> isAvailable(); Future<bool> authenticate(String reason); }`, `class LocalAuthAuthenticator implements DeviceAuthenticator` (`LocalAuthentication.authenticate(localizedReason: reason, options: AuthenticationOptions(biometricOnly: false, stickyAuth: true))`; `isAvailable` = `isDeviceSupported()`), `class FakeAuthenticator implements DeviceAuthenticator` (untuk test; field `available`, `result`, `calls`).
  - `final deviceAuthenticatorProvider = Provider<DeviceAuthenticator>((_) => FakeAuthenticator(available: false));` (di-override di bootstrap dengan `LocalAuthAuthenticator()`).
  - `class AppLockState { final bool enabled; final Duration timeout; final bool locked; final bool available; }`.
  - `final appLockControllerProvider = NotifierProvider<AppLockController, AppLockState>(...)` dengan `Future<void> load()` (bila enabled → `locked = true`), `Future<bool> setEnabled(bool on)` (on: wajib `authenticate` sukses dulu, gagal → tetap off dan return false), `Future<void> setTimeout(Duration d)` (hanya 0, 60, 300 detik), `void onPaused(DateTime now)`, `void onResumed(DateTime now)` (lock bila enabled dan `now - pausedAt >= timeout`), `Future<bool> unlock()`. Key: `lock.enabled`, `lock.timeoutSeconds`; bawaan off, 60 detik.

- [ ] **Step 1: Tulis test gagal**

```dart
test('disabled by default and never locks', ...);           // enabled false, locked false setelah onResumed
test('enabling requires successful authentication', () async {
  final auth = FakeAuthenticator(available: true, result: false);
  // setEnabled(true) → false; state.enabled == false; auth.calls == 1
  auth.result = true; // setEnabled(true) → true; enabled == true
});
test('locks on cold start when enabled', ...);              // prefs lock.enabled=true → load() → locked == true
test('relocks only after timeout in background', () {
  // enabled, timeout 60s: onPaused(t0); onResumed(t0+59s) → locked false; onPaused(t1); onResumed(t1+60s) → locked true
});
test('immediate timeout locks on every resume', ...);       // timeout 0: pause+resume 1s → locked true
test('unlock clears lock only when authentication succeeds', ...);
test('unsupported device keeps lock unavailable', ...);     // available false → setEnabled(true) false tanpa memanggil authenticate
test('invalid stored timeout falls back to 60 seconds', ...); // lock.timeoutSeconds='999' → 60s
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/security`. Expected: FAIL.
- [ ] **Step 3: Implementasi** sesuai Interfaces. Teks reason: "Buka Bekara". Ubah `MainActivity` ke `io.flutter.embedding.android.FlutterFragmentActivity`. Tambah izin biometrik.
- [ ] **Step 4: Jalankan** test, `flutter.bat analyze`, `flutter.bat test`, dan `flutter.bat build apk --debug` (memastikan perubahan Android ter-build). Expected: semua PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(security): app lock controller with device authentication"`

### Task 11: Layar kunci, penutup multitasking, dan menu Keamanan

**Files:**
- Create: `lib/app/security/lock_gate.dart`, `lib/features/settings/presentation/security_settings_page.dart`
- Modify: `lib/app/bekara_app.dart` (`MaterialApp.router(builder: (context, child) => LockGate(child: child!))`), `lib/features/more/presentation/more_tab.dart` (entri "Keamanan" di antara "Tema tampilan" dan "Keluar"; tambah parameter `onSecurity`), `finance_home_page.dart` (push `SecuritySettingsPage`)
- Test: `test/security/lock_gate_test.dart`, `test/features/security_settings_page_test.dart`, update `test/features/more_tab_test.dart`

**Interfaces:**
- Consumes: `appLockControllerProvider`, `FakeAuthenticator` (Task 10); `IconTile`, `HintBox` (Task 3); `authServiceProvider` (sign-out yang ada).
- Produces:
  - `LockGate({required Widget child})`: `ConsumerStatefulWidget` + `WidgetsBindingObserver`; meneruskan `paused`/`resumed` ke controller. Bila `locked`, render `LockScreen` **sebagai pengganti** `child` (child tidak dibangun). Bila `inactive`/`paused` dan `enabled`, tumpuk `PrivacyCover` di atas child.
  - `LockScreen`: IconTile besar, "Bekara terkunci", tombol "Buka kunci" (memanggil `unlock()`, dan dipanggil otomatis sekali via post-frame saat muncul), tautan "Keluar dari akun".
  - `SecuritySettingsPage()`: switch "Kunci aplikasi" (disabled + HintBox "Atur kunci layar HP terlebih dahulu" bila `available == false`), pilihan "Kunci setelah": Langsung / 1 menit / 5 menit (`ChoiceCards<Duration>`), tampil hanya bila enabled.
  - `MoreTab` mendapat `required VoidCallback onSecurity`; urutan: Cash Flow, Laporan, Kategori, Tema tampilan, Keamanan, Keluar.

- [ ] **Step 1: Tulis test gagal**

```dart
testWidgets('locked state hides app content entirely', (t) async {
  // controller locked=true; LockGate(child: Text('Rp 28.080.000'))
  expect(find.text('Rp 28.080.000'), findsNothing);
  expect(find.text('Bekara terkunci'), findsOneWidget);
});
testWidgets('successful unlock reveals content', ...);    // FakeAuthenticator(result: true) → tap 'Buka kunci' → konten tampil
testWidgets('failed unlock stays locked', ...);
testWidgets('paused lifecycle shows privacy cover when enabled', (t) async {
  // t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive) → find.byType(PrivacyCover) findsOneWidget
});
testWidgets('security page disables switch on unsupported device', ...); // HintBox teks tampil, switch onChanged == null
testWidgets('timeout choices appear only when lock enabled', ...);
// more_tab_test: urutan baru termasuk 'Keamanan', tap → onSecurity
```

- [ ] **Step 2: Jalankan** — `flutter.bat test test/security test/features`. Expected: FAIL.
- [ ] **Step 3: Implementasi** sesuai Interfaces. Tanpa `FLAG_SECURE` (screenshot tetap boleh, keputusan product owner).
- [ ] **Step 4: Jalankan** test, `flutter.bat analyze`, `flutter.bat test`. Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(security): lock screen, privacy cover and security settings"`

### Task 12: Verifikasi menyeluruh dan dokumentasi

**Files:**
- Modify: `docs/implementation-status.md`, `README.md` (satu baris tentang tema)

- [ ] **Step 1: Uji otomatis** — `flutter.bat analyze` (No issues found) dan `flutter.bat test` (semua lulus).
- [ ] **Step 2: Ukuran APK** — `flutter.bat build apk --release --dart-define-from-file=config/dev.json`. Bandingkan dengan Step 1 Task 1; kenaikan di atas 1 MB harus dijelaskan di laporan.
- [ ] **Step 3: Smoke test emulator** — Supabase lokal (`npx supabase start`), `node tool/seed_local_demo.mjs`, emulator `Pixel_9 -no-snapshot -gpu swiftshader_indirect -no-audio`, `flutter.bat run -d emulator-5554 --dart-define-from-file=config/local.json`. Periksa dengan screenshot:
  - Login `suami@bekara.local`.
  - Beranda (sapaan, hero Rp 28.080.000 bila data demo belum diubah, aksi cepat).
  - Catat transaksi lewat sheet sampai tersimpan.
  - Tambah akun kredit lewat sheet.
  - Tagihan membuka Cash Flow di "Tagihan rutin".
  - Lainnya → Tema: ganti 4 tema dan Mode gelap, restart aplikasi, tema tetap.
  - Login `istri@bekara.local` di tema berbeda.
  - Lainnya → Keamanan: aktifkan kunci (emulator: atur PIN layar kunci dulu lewat Settings, sidik jari via `adb -e emu finger touch 1`), tutup ke latar belakang > 1 menit lalu buka (harus terkunci), cek cuplikan multitasking tertutup, buka kunci, dan pastikan screenshot tetap bisa.
- [ ] **Step 4: Dokumentasi** — tambahkan baris "Tampilan Hangat & tema" di `implementation-status.md` beserta hasil verifikasi; nilai warna final (bila diubah demi kontras) dicatat di spec §5.1.
- [ ] **Step 5: Commit** — `git commit -m "docs: record warm theme verification"`
