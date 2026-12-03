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

## Tugas 4: Beranda + tambah dompet (commit cf187f9)
- `DashboardTab` kini `StatefulWidget`: hero "Total saldo" (pil selisih rentang), `SegmentedPills` rentang (Periode ini/lalu, 3 bulan, Tahun ini), `StatPair` dari `summarizeRange` (baru, `domain/range_summary.dart`; EXPENSE+BILL_PAYMENT keluar, INCOME masuk; tanpa CANCELLED/transfer/FAILED), `ActionTiles`, baris `WalletCard` + kartu putus-putus, tombol "Tambah" di header (keduanya memanggil `onAddWallet` = `_showWalletDialog`), "Transaksi terakhir" 5 baris + "Lihat semua". Pil delta hanya untuk "Periode ini" dan bila periode lalu > 0. Tanpa data lokal: angka server `monthlyIncome/Expense`.
- Tes: 640 lulus (+8). `flutter analyze` bersih.
- Deviasi: judul hero "Total saldo" (bukan "Bekal keluarga saat ini"), tes lama diperbarui (judul, saldo dompet kini penuh "Rp 4.530.000"); baris dompet digulir biasa tanpa snap; `HeroCard.pill` dibungkus `Flexible` (mencegah overflow); `walletGradientFor` mengenali `BANK_ACCOUNT`; `account_switch_test` memakai layar lebih tinggi (baris dompet kini di bawah lipatan 600px); header "Dompet kita" memakai `Wrap` agar tombol tidak overflow pada teks lebar; selalu tampilkan Tambah (halaman Dompet juga tanpa syarat). Suite penuh ~10 menit bila ada tes yang gagal menggantung; jalankan dengan `--timeout 60s`.

## Tugas 5: Transaksi (commit c79db2e)
- Chip filter kapsul kustom (putih berbayang; aktif `soft` + garis `accent` 1,5px; kunci dan teks label sama), `SyncStatusLine` berbentuk kapsul, `StatStrip` baru (`lib/ui/stat_strip.dart`; Keluar | Masuk | Selisih) di header tab Transaksi dihitung dari `filteredTransactions` lewat `summarizeRange`, `toneForCategory` (`domain/category_tone.dart`, FNV-1a atas nama, 6 nada), `TransactionRow` memakai `BekaraCard` (radius 18) + `IconTile` bernada kategori + `Pill` Dikoreksi/Dibatalkan, header hari dengan total hari (Masuk - Keluar). `BekaraCard` mendapat `onLongPress`.
- Tes: 644 lulus (+4). `flutter analyze` bersih.
- Deviasi: nada `danger` ikut dalam 6 nada kategori (sesuai spesifikasi); tes lama memakai `pumpAndSettle` setelah `ensureVisible` (`cash_flow_sheets_test`) dan `ensureVisible` sebelum tap "Tagihan" (`finance_home_nav_test`) karena tinggi halaman berubah (bukan pelemahan asersi).

## Tugas 6: Kredit + Laporan
- Kredit: `_accountCard` jadi kartu bergradien (kartu kredit gelap, PayLater ungu) berisi nama, penyedia/nomor, "Tagihan berjalan", bar limit + "N% dari limit", pil status (Aktif/Lunas/Limit terlampaui/status lain), di atas area putih berisi "Sisa limit" dan tombol yang sama (Belanja, Bayar, Tagihan, Rekonsiliasi, Kelola; callback tidak berubah). Kartu offline/pengingat memakai `BekaraCard`. Sheet Tagihan: ikon `IconTile` dan `Pill` Lunas/Terlambat pada tagihan.
- Laporan: `_TotalCard` jadi `BekaraCard`, `SegmentedPills` (menggantikan `SegmentedButton`), bagan dan legenda dalam `BekaraCard`, batang atas radius 9, persen legenda dalam `Pill`, nominal legenda `FittedBox`. `category_report.dart` dan logika tidak diubah; `palette.series` tetap.
- Tes: 651 lulus (+7: kartu kredit, limit terlampaui, 4 tema pada 360px, Laporan 360px semua tema). `flutter analyze` bersih.
- Deviasi: `ReportCategoryPage` tidak memakai `GroupedSection` (daftar memakai `TransactionRow` kartu hasil restyle Tugas 5); teks "Limit terlampaui" kini berupa pil (bukan baris teks merah); ikon di tombol segmen bagan dihapus.

## Tugas 7: Penjaga tanggal koreksi
- Migrasi `202612030003_correct_transaction_date_guard.sql` (salinan `correct_transaction` + tolak `new_date > current_date + 1` bila `corrected > 0` dengan `VALIDATION_ERROR: date`); pgTAP `edit_transaction.sql` plan 24 -> 31; klien: `FinanceValidation.ensureNotFarFuture` + pemetaan `VALIDATION_ERROR: date`, dipanggil `recordEdit`.
- Verifikasi DB lokal (container `supabase_db_Bekara`, begin + migrasi + tes + rollback, DB lokal tidak diubah): `edit_transaction` 31/31, `period_unlock` 9/9, `sync_pull` 50/50 ok, 0 not ok.
- Tes: 654 lulus (+3). `flutter analyze` bersih.
- Deviasi: Docker Desktop dimulai manual (container sudah ada, `supabase start` tidak dijalankan). DB lokal baru sampai `202612020002`; migrasi `202612030001/2` tidak dipasang saat verifikasi (tidak dibutuhkan tes tersebut).

## Tugas 8: Restyle halaman/sheet lain
- Kategori: tiga `GroupedSection` (Pengeluaran/Pemasukan/Tersembunyi; bagian kosong tidak ditampilkan) dengan `GroupedRow` + `IconTile` bernada (`toneForCategory`) dan `Pill` Wajib/Fleksibel/Keuangan/Pribadi. Profil: `GroupedSection` Akun/Keluarga dengan `GroupedRow` (kelas `_Row`/`_SectionLabel` dihapus). Tema: kartu radius `radiusCard`, saklar mode dalam `GroupedCard`. Keamanan dan Notifikasi: saklar dalam `GroupedCard` (widget baru di `lib/ui/grouped_list.dart`). `BekaraSheet`: pegangan 42x5, judul 20.
- Tes: 654 lulus. `flutter analyze` bersih. `Color(0x` di `lib/features`: hanya 4 hasil lama di `credit_page.dart` (Tugas 6), tidak bertambah.
- Deviasi: tes kategori diubah karena judul kelompok kini kapital (`PENGELUARAN`) dan sifat/pribadi menjadi dua pil terpisah (bukan "Keuangan · Pribadi"); tes notifikasi memakai `scrollUntilVisible` (halaman lebih tinggi). Layar auth, OTP, about, bootstrap, aksi transaksi tidak diubah markup-nya: sudah memakai tema global (kolom/tombol/kartu/sheet) dan terlihat wajar; halaman Dompet/sheet catat-koreksi/bayar sekaligus ikut tema global dan `BekaraSheet`.

## Tugas 9: Matriks tema + aksesibilitas
- `test/ui/theme_matrix_test.dart`: Beranda, Pengaturan, Cash Flow, `PeriodSettingsPage` x 5 tema (4 + malamHangat) x lebar 360/411 x skala 1.0/1.3 (80 kasus, tanpa exception, termasuk setelah digulir) + 3 kasus pedoman aksesibilitas (`labeledTapTargetGuideline`, `iOSTapTargetGuideline` 44dp) untuk Beranda, Pengaturan, Periode.
- Tes: 737 lulus (+83). `flutter analyze` bersih. Tidak ada perbaikan overflow/semantik yang diperlukan (semua lulus pertama kali).

## Tugas 10: Dokumentasi
- `docs/fitur-bekara.md` (navigasi, Beranda, Cash Flow periode/budget, Pengaturan, tanggal gajian keluarga), `docs/implementation-status.md` (bagian UI modern + migrasi `202612030003`, hasil tes), `CHANGELOG-AI.md`. Tidak ada lagi rujukan ke "Atur tanggal mulai"/"Awal periode keluarga" di Profil.
