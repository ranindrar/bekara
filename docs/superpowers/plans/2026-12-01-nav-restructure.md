# Susunan Tab Baru Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tab bawah menjadi **Beranda · Transaksi · Cash Flow · Kredit · Pengaturan**. Cash Flow jadi tab (dengan tombol Laporan, tanpa Backup/CSV). Pengaturan menggantikan Lainnya dan berisi kartu Profil, Dompet, Kategori, Undang pasangan (pemilik), Tema tampilan, Keamanan, Backup/CSV, Tentang & pembaruan, Keluar. Dompet menjadi halaman yang dibuka dari Pengaturan.

**Architecture:** `FinanceHomePage` tetap satu `Scaffold` dengan `IndexedStack`; daftar tab, judul app bar, dan FAB diganti. `CashFlowPage` sudah berupa body tanpa `Scaffold`, jadi dipakai langsung sebagai tab (app bar milik `FinanceHomePage`). Lompatan ke bagian "Tagihan rutin" dari Beranda memakai `sectionRequest` (counter) yang dibaca di `didUpdateWidget`. Tab dibangun malas (pertama kali dibuka) agar Cash Flow tidak memuat data saat aplikasi mulai. Lembar Backup/CSV dipindah ke fungsi `showBackupSheet` di `features/settings`. `MoreTab` → `SettingsTab` (`features/settings/presentation/settings_tab.dart`). Halaman Dompet adalah route yang di-push dengan `Consumer` yang membaca `financeDataProvider`, memakai ulang `_WalletsTab` dan aksi yang sudah ada (tambah, rekonsiliasi, visibilitas).

**Tech Stack:** Flutter, Riverpod 2, flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-01-nav-restructure-design.md` · Mockup: `docs/mockup/index.html` (mode rencana: `#/home/cashflow`, `#/home/pengaturan`, `#/wallets`).

## Global Constraints

- Worktree: `D:\Project\Bekara-nav`, branch `feat/nav`. Flutter: `C:\Development\flutter\bin\flutter.bat`.
- Tidak menyentuh production, tidak push, tidak ada perubahan database.
- Tidak mengubah isi layar, warna, atau tema. Teks UI bahasa Indonesia.
- Entri **Notifikasi** belum ditambahkan (paket notifikasi). Urutan entri Pengaturan mengikuti desain; tempat Notifikasi nanti di antara Keamanan dan Backup/CSV.
- Ikon tab: Cash Flow `Icons.insights_outlined`, Pengaturan `Icons.settings_outlined`; Beranda, Transaksi, Kredit tetap.
- FAB **Catat** hanya di Beranda dan Transaksi.
- Tombol "Sinkronkan" di Cash Flow tetap (sinkron otomatis adalah paket offline-first).
- Commit per task, pesan commit diakhiri baris kosong + `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Tidak ada app bar ganda di tab Cash Flow.** → `CashFlowPage` dipakai langsung di `IndexedStack`; tidak ada route Cash Flow yang di-push lagi. Test: Task 3 `cash flow tab shows one app bar`.
2. **Data Cash Flow tidak basi** setelah transaksi dicatat, karena tab sekarang tetap hidup. → `_refresh()` di `FinanceHomePage` juga menaikkan `cashFlowRefreshProvider`.
3. **Fungsi Dompet tidak hilang**: tambah (tombol + di app bar), rekonsiliasi (tahan lama), visibilitas. Test: Task 3 `Pengaturan → Dompet opens wallets page with add button` dan `long-press wallet opens reconcile sheet`.
4. **Tagihan di Beranda** membuka tab Cash Flow dan menggulir ke Tagihan rutin, juga saat tab sudah pernah dibuka. Test: Task 3 `Tagihan quick action switches to Cash Flow tab`; Task 1 `section request scrolls to recurring`.

---

### Task 1: Cash Flow siap jadi tab (Laporan masuk, Backup/CSV keluar)

**Files:**
- Modify: `lib/features/cash_flow/presentation/cash_flow_page.dart`
- Create: `lib/features/settings/presentation/backup_sheet.dart`
- Test: `test/features/cash_flow_sheets_test.dart`

**Interfaces:**
- Produces:
  - `CashFlowPage({required contextData, onSynchronized, onReport, initialSection = CashFlowSection.top, sectionRequest = 0})`. `onReport != null` → tombol tonal "Laporan" (`Icons.pie_chart_outline`) setelah "Tagihan rutin". Tidak ada tombol "Backup/CSV". Perubahan `sectionRequest` → gulir lagi ke `initialSection`.
  - `Future<void> showBackupSheet(BuildContext context, WidgetRef ref)` — isi lembar sama seperti sebelumnya; galat → SnackBar `FinanceValidation.friendlyError`.

- [ ] **Step 1: Test gagal:** `cash flow shows Laporan action and no Backup/CSV` (tap Laporan memanggil `onReport`); `section request scrolls to recurring` (host stateful, naikkan `sectionRequest`, judul "Tagihan rutin" terlihat).
- [ ] **Step 2:** `flutter test test/features/cash_flow_sheets_test.dart` → FAIL.
- [ ] **Step 3: Implementasi.**
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Commit** `feat(cash-flow): Laporan action, backup sheet moves out`

### Task 2: `MoreTab` → `SettingsTab`

**Files:**
- Delete: `lib/features/more/presentation/more_tab.dart`, `test/features/more_tab_test.dart`
- Create: `lib/features/settings/presentation/settings_tab.dart`, `test/features/settings_tab_test.dart`
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (import + pemanggilan sementara)

**Interfaces:**
- Produces: `SettingsTab({profile, onProfile, onWallets, onCategory, onTheme, onSecurity, onBackup, onAbout, onLogout, onInvitePartner?})`; `ProfileSummary` ikut pindah. Urutan: kartu Profil, Dompet (subjudul "Tambah, rekonsiliasi, visibilitas untuk pasangan"), Kategori, Undang pasangan (hanya bila `onInvitePartner != null`), Tema tampilan, Keamanan, Backup/CSV, Tentang & pembaruan, Keluar.

- [ ] **Step 1: Test gagal:** `settings lists entries in order and fires callbacks`; `profile card is first and opens profile`; `invite entry hidden when not allowed`; `invite entry between Kategori and Tema tampilan`.
- [ ] **Step 2:** test → FAIL (file belum ada).
- [ ] **Step 3: Implementasi** (Cash Flow dan Laporan keluar dari daftar).
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Commit** `refactor(settings): MoreTab becomes SettingsTab`

### Task 3: Tab baru di `FinanceHomePage`

**Files:**
- Modify: `lib/features/finance/presentation/finance_home_page.dart`
- Test: `test/features/finance_home_nav_test.dart` (memuat test finance home yang dulu di `more_tab_test.dart`)

**Interfaces:**
- Consumes: `CashFlowPage(onReport, sectionRequest)`, `showBackupSheet`, `SettingsTab`.
- Produces: tab `[Beranda, Transaksi, Cash Flow, Kredit, Pengaturan]`, judul `[Ringkasan, Transaksi, Cash Flow, Kredit, Pengaturan]`; FAB "Catat" di indeks 0 dan 1; banner sinkron dan tombol Tagihan → indeks 2; halaman Dompet (`AppBar('Dompet')` + `IconButton` tooltip "Tambah dompet").

- [ ] **Step 1: Test gagal:**
  - `five tabs in order` (label `NavigationDestination`).
  - `Catat FAB only on Beranda and Transaksi`.
  - `cash flow tab shows one app bar` (judul "Cash Flow", tombol Laporan, tanpa Backup/CSV); `Laporan opens report page`.
  - `pending sync banner switches to Cash Flow tab`.
  - `Tagihan quick action switches to Cash Flow tab`.
  - `Pengaturan lists entries in order` dan `OWNER sees / MEMBER does not see invite entry`; `opens profile page from Pengaturan`.
  - `Pengaturan → Dompet opens wallets page with add button` (tap + membuka lembar "Tambah dompet"); `long-press wallet opens reconcile sheet`; visibilitas tetap ada untuk dompet pribadi sendiri.
- [ ] **Step 2:** test → FAIL.
- [ ] **Step 3: Implementasi** (tab malas, `_refresh` juga menyegarkan Cash Flow).
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Commit** `feat(nav): Cash Flow and Pengaturan tabs, Dompet page`

### Task 4: Verifikasi akhir

- [ ] `flutter analyze` bersih, `flutter test` semua lulus.
- [ ] Tinjau `git diff main...feat/nav` terhadap desain; perbaiki celah.
