# Progres UI modern

## Tugas 1: Fondasi design system
- Token (`bekara_tokens.dart`), 12 widget baru di `lib/ui/`, tema global (tombol kapsul, nav pil, FAB kapsul, sheet 30, kartu 20).
- Tes: 608 lulus (585 awal + 23 baru). `flutter analyze` bersih.
- Deviasi: indikator `NavigationBar` memakai `accentStrong` (bukan `accent`) agar ikon putih lulus AA; tinggi tombol tetap 52 (tes lama menegaskannya); sudut atas nav 28 belum diterapkan (tidak ada properti tema, ditunda ke pembungkus di halaman utama); `HeroCard` lebih tinggi sehingga satu tes Cash Flow memakai `ensureVisible`. Ujung `heroGradient` digelapkan hanya bila kontras putih < 3.0. Tanggal di `PeriodBar` memakai `date_labels.dart` (tanpa locale) agar aman di tes.

## Tugas 2: Pengaturan + Periode & tanggal gajian
- `SettingsTab` berkelompok (`GroupedSection`), kartu profil gradien, `onPeriod` + `periodSummary` (diisi "Tanggal N setiap bulan" dari konteks keluarga); `PeriodSettingsPage` baru; `CashFlowRules.nextPeriodAfter`; `PeriodScope` (`cash_flow/domain/period_scope.dart`); baris profil kini "Periode & tanggal gajian" membuka halaman; `showHouseholdPeriodSheet` dihapus; avatar bergradien.
- Tes: 620 lulus (+12). `flutter analyze` bersih.
- Deviasi: label entri lama dipertahankan ("Tema tampilan", "Keamanan", "Backup/CSV") agar tes/teks fungsional tidak berubah; subjudul hanya `periodSummary` (hitungan dompet/kategori/tema/kunci tidak ditambahkan, tidak ada datanya di tab); hari pribadi yang baru disimpan disimpan di state halaman (tanpa membaca periode PERSONAL mendatang dari `list_periods`); tes lama `logout_guard_test` memakai `ensureVisible` karena daftar lebih tinggi.

## Tugas 3: Cash Flow
- `cash_flow_page.dart` ditulis ulang bagian tampilannya: scope `SegmentedPills`, hero (Batas aman harian untuk Keluarga periode berjalan, selain itu Selisih periode), kartu periode dengan `PeriodBar`, `StatPair` (delta vs periode sebelumnya hanya bila periode sebelumnya ada dan > 0), `ActionTiles`, budget dengan `RingProgress` (merah + "Lewat ..." bila >= 100%), dana terkunci/tagihan rutin/jatuh tempo dalam `BekaraCard`, `FloatingPeriodPill` + sheet "Pilih periode". Bagian "Periode" dan `_showStartDayDialog` dihapus. File baru: `cash_flow_period_providers.dart`, `period_picker_sheet.dart`.
- Tes: 632 lulus (+12). `flutter analyze` bersih. Tes layout 360px, skala 1.3, 5 tema lulus.
- Deviasi: `cashFlowScopeProvider` dan `selectedPeriodIndexProvider` tidak mereset saat ganti akun (tidak memantau `currentUserIdProvider`; tes lama tidak menyediakan `AppEnvironment`); budget periode aktif diambil dari `data['budgets']` (difilter `periodId`), periode lain lewat `cashFlowBudgetsProvider`; tautan "Lihat laporan koreksi" tidak ditampilkan (fitur tidak ada); tombol aksi "Tagihan rutin" menjadi ubin "Tagihan" (tes lama diperbarui); `StatPair`/`ActionTiles` memakai `IntrinsicHeight`; sheet pemilih periode ditutup saat periode dipilih.
