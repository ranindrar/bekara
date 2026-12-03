# Desain: UI modern Bekara (port mockup ke Flutter)

Tanggal: 3 Desember 2026. Branch: `feat/modern-ui` (worktree `D:\Project\Bekara-modern-ui`).
Sumber visual (sudah disetujui pengguna): `docs/mockup/index-modern.html` (blok CSS "MODERN LAYER", baris 215-456) dan `docs/mockup/periode-modern.html`.

## 1. Tujuan dan batas

Memindahkan bahasa visual mockup modern (kartu 20px + bayangan lembut, hero gradien, chip ikon berwarna, cincin progres, bar periode dengan penanda "Hari ini", pil periode melayang, daftar pengaturan berkelompok) ke aplikasi Flutter, ditambah beberapa fitur kecil yang ada di mockup.

Di luar cakupan: perubahan logika bisnis selain yang tercantum di bagian 5; paket Flutter baru; deploy, `tool/release.mjs`, perintah Supabase remote; perubahan pada `D:\Project\Bekara`.

Semua teks UI dan dokumen berbahasa Indonesia. Struktur navigasi (5 tab: Beranda, Transaksi, Cash Flow, Kredit, Pengaturan) tidak berubah.

## 2. Temuan dari kode saat ini (mengubah asumsi tugas)

1. **Ubah transaksi dengan tanggal sudah ada.** Migrasi `202612010007_edit_transaction.sql` sudah membuat `correct_transaction` menerima `transactionDate` (pengganti memakai tanggal itu, reversal tetap di tanggal asli, default tanggal asli). `LocalFinanceWriter.recordEdit` sudah mengirim `transactionDate`, dan sheet "Ubah transaksi" di `finance_home_page.dart` sudah punya pemilih tanggal (`firstDate 2020`, `lastDate hari ini`), dan `supabase/tests/edit_transaction.sql` sudah menguji tanggal baru. Jadi yang kurang hanya **penjaga tanggal masa depan di server** (klien sudah membatasi). Lihat bagian 5b.
2. Nomor migrasi bebas berikutnya adalah **`202612030003`** (sudah ada `202612030001_obligation_transfer` dan `202612030002_forecast_exclude_transfer_obligations`).
3. `lib/ui/` sudah menjadi lapisan widget bersama (`ui.dart` mengekspor `HeroBalanceCard`, `QuickActionChips`, `IconTile`, `SectionHeader`, `FormSection`, `HintBox`, `BekaraSheet`, `MoneyText`, `EmptyState`). Lapisan desain baru ditaruh di sini, bukan di `lib/shared` (tidak ada).
4. `list_periods()` sudah mengembalikan, per periode: `id, type (HOUSEHOLD|PERSONAL), startDate, endDate, status, summary {income, expense, transactionCount}` (ringkasan dihitung langsung, atau `lock_summary` bila terkunci). `generate_periods` membuat 12 bulan ke belakang dan 3 ke depan. Jadi pemilih periode **tidak butuh query baru**.
5. `forecast_summary()` hanya untuk keluarga (satu hasil). Tidak ada forecast per cakupan Pribadi.
6. Hari mulai pribadi tidak ada di `sync_pull`; disimpan lokal lewat `PersonalPeriodStore` (diisi dari periode PERSONAL aktif saat Cash Flow dimuat). Hari mulai keluarga ada di `HouseholdContext.periodStartDay` (+ `periodStartDayChangedBy/At`).
7. Bayar sekaligus dan kewajiban bertipe transfer sudah ada di main; hanya di-restyle.
8. Dashboard (`DashboardTab`) memakai angka server `monthlyIncome/monthlyExpense` (bulan kalender), bukan periode. Mockup memakai rentang (Periode ini / lalu / 3 bulan / Tahun ini) dan persen perubahan. Lihat bagian 4.3.

## 3. Lapisan desain bersama

### 3.1 Token (`lib/app/theme/bekara_tokens.dart`, baru)

Tidak mengubah konstruktor `BekaraPalette` (tetap `const`, 4 tema + `malamHangat`). Token diturunkan lewat `extension BekaraTokens on BekaraPalette`, sehingga semua tema dan mode gelap otomatis ikut.

| Token | Nilai |
|---|---|
| `radiusCard` | 20; `radiusHero` 26; `radiusWallet` 22; `radiusChip` 14; `radiusPill` 99 |
| `shadowCard` | `BoxShadow(0, 2, blur 10, ink alpha 0.10)`; gelap: hitam alpha 0.40 |
| `shadowLift` | untuk FAB/tombol utama: `accent` alpha 0.28-0.38, offset (0, 6-8) |
| `heroGradient` | `accent` ke `accent2`, diperiksa kontras (lihat bawah); mode gelap: `lerp(accent, hitam, .45)` ke `lerp(accent2, hitam, .30)` |
| `heroInk` | putih (gelap: tetap putih sesuai mockup) |
| `tone(ChipTone)` | pasangan `(background, foreground)`: `accent` = `soft`/`accentInk`; `income` = `income` 17% di atas `card`; `plan` = ungu `#6B4FD8` 15% (gelap `#BBAAFF`); `rose` = `#C2456B` 16% (gelap `#F29BB6`); `neutral` = `track`/`muted`; `danger` = `error` 14% |

Pencampuran dengan `Color.alphaBlend(fg.withValues(alpha: a), card)` (setara `color-mix` di mockup).

**Kontras hero.** Mockup memakai teks putih di atas gradien `accent`-`accent2`; `accent2` terang (mis. `#F2A541`) gagal WCAG untuk teks kecil. Aturan: `heroGradient` menggelapkan setiap ujungnya (`Color.lerp(c, hitam, t)`) sampai `contrastRatio(putih, c) >= 3.0` (teks besar 32px tebal; caption kecil memakai bayangan bawah gradien yang sama). Test per tema (4 terang + gelap) memverifikasi ini. Penampilan tetap serupa mockup, hanya sedikit lebih pekat pada tema terang.

### 3.2 Widget (di `lib/ui/`, diekspor lewat `ui.dart`)

| Widget | File | Catatan |
|---|---|---|
| `BekaraCard` | `bekara_card.dart` | `Container` radius 20 + `shadowCard`, `padding`, `onTap` opsional (InkWell). Pengganti `Card` mentah. |
| `HeroCard` | `hero_card.dart` | Gradien + dua lingkaran dekoratif (CustomPaint/Stack), slot `title`, `amount`, `caption`, `pill`, `progress`. `HeroBalanceCard` dipertahankan sebagai pembungkus tipis dengan API lama agar pemanggil lama tidak pecah, lalu dipindah ke `HeroCard`. |
| `RingProgress` | `ring_progress.dart` | `CustomPainter` busur (sweep), parameter `value 0..1`, `color`, `trackColor`, `label` di tengah (mis. "62%"), ukuran 46. Tanpa paket baru. |
| `PeriodBar` | `period_bar.dart` | Bar 14px dengan isian (mis. persen budget), penanda vertikal posisi hari ini, label "Hari ini" (gelembung dengan ekor) dijepit 8-92%, label tanggal awal/akhir di bawah. Input: `start`, `end`, `today`, `fill`. Logika posisi memakai fungsi murni `PeriodBarMath` (mudah diuji). |
| `Pill` | `pill.dart` | Varian `good/bad/accent/neutral`. Dipakai untuk "Hari ke-N dari M", "Lunas", "Terlambat", delta persen. |
| `IconChip` | `tiles.dart` (perluas `IconTile`) | `IconTile(icon, tone: ChipTone.accent)` tetap kompatibel; ukuran 38-40, radius 14. |
| `GroupedSection` + `GroupedRow` | `grouped_list.dart` | Judul kecil huruf kapital (`gh`), kartu radius 20, baris dengan chip ikon bernada, judul, subjudul, trailing (pil/chevron), pembatas `track`; varian `danger` (Keluar). |
| `SegmentedPills` | `segmented_pills.dart` | Kontrol segmen bentuk kapsul (track latar, item aktif `card` + bayangan). Pengganti `SegmentedButton`/chip rentang. Generik `<T>`. |
| `StatPair` | `stat_pair.dart` | Dua kartu berdampingan "Keluar"/"Masuk": chip kecil, angka ringkas, pil delta. |
| `ActionTiles` | `action_tiles.dart` | Pengganti `QuickActionChips`: ubin kartu putih, chip ikon `soft`. Dipakai di Beranda (Catat/Transfer/Tagihan) dan Cash Flow (Budget/Kunci dana/Tagihan/Laporan). API `QuickAction` dipertahankan. |
| `FloatingPeriodPill` | `floating_period_pill.dart` | Pil gelap (`ink` di atas, teks `card`) melayang di bawah tab (di atas `NavigationBar`), dua baris (periode, "Periode ini · Keluarga") + "Ganti". |
| `WalletCard` | `wallet_card.dart` | Kartu dompet bergradien per tipe (BANK/CASH/E_WALLET/SAVING/lain) + `WalletCard.add` bergaris putus. Warna gradien tipe boleh tetap konstan (identitas tipe, bukan tema), teks putih dijaga kontrasnya. |

Tema global (`lib/app/theme.dart`): `cardTheme` radius 20; tombol `StadiumBorder`, tinggi 46-54; `NavigationBar` indikator `accent` dengan ikon `onPrimary`, sudut atas 28 + bayangan ke atas; `FloatingActionButton` kapsul (`StadiumBorder`) dengan `shadowLift`; `bottomSheetTheme` sudut 30, latar `card` (mockup) tetapi isi form tetap memakai `background` untuk field; `inputDecorationTheme` radius 14 (sudah). `AppBar` judul 23/w800, tombol aksi bulat putih berbayang.

### 3.3 Aksesibilitas dan tema

- Semua warna lewat `context.palette` atau token turunan; tidak ada `Color(0x...)` lepas di layar (kecuali gradien tipe dompet dan nada `plan`/`rose` yang terdokumentasi di `bekara_tokens.dart`).
- Target sentuh minimal 44; label semantik pada cincin ("Budget Makan 62 persen") dan penanda hari ini.
- Test kontras diperluas di `test/theme/bekara_palette_test.dart` untuk token baru (teks nada di atas latar nada >= 4.5, hero >= 3.0).

## 4. Perubahan per layar

### 4.1 Pengaturan (`settings_tab.dart`) dan halaman baru Periode

- `_ProfileCard`: kartu radius 24, latar gradien `soft` ke `card`, avatar gradien 58px (`ProfileAvatar` disesuaikan), nama, email, "Keluarga · Peran", chevron.
- Entri dikelompokkan dengan `GroupedSection`: **Keuangan** (Dompet, Kategori, **Periode & tanggal gajian** dengan pil "Baru", Pengingat/Notifikasi), **Keluarga** (Anggota & undangan, hanya bila `onInvitePartner != null`), **Tampilan & keamanan** (Tema, Kunci aplikasi), **Data** (Ekspor & backup; Impor data bila entri sudah ada di app, bila belum, tidak ditambahkan), **Lainnya** (Tentang & pembaruan, Keluar bernada `danger`).
- Konstruktor `SettingsTab` mendapat `onPeriod` dan (opsional) ringkasan subjudul (`periodSummary`, `walletCount`, `categoryCount`, `themeLabel`, `lockLabel`). Subjudul hanya ditampilkan bila datanya tersedia; tidak ada angka karangan.
- **`PeriodSettingsPage`** (baru, `lib/features/settings/presentation/period_settings_page.dart`), dibuka dari Pengaturan dan dari pemilih periode Cash Flow:
  - `SegmentedPills` Keluarga/Pribadi.
  - Kartu "Periode dimulai setiap tanggal": grid 7 kolom tanggal 1-31 (`*` untuk 29-31, menyesuaikan bulan pendek), lingkaran = tanggal tersimpan, terisi = pilihan.
  - Kartu "Pratinjau": `PeriodBar` periode berjalan + "Berikutnya: <rentang>" dihitung dengan fungsi murni baru `CashFlowRules.nextPeriodAfter(current, newDay)` (tes unit).
  - Catatan: berlaku mulai periode berikutnya; periode berjalan dan budget tidak berubah; keluarga bisa diubah kedua pasangan, pribadi hanya diri sendiri.
  - Tombol "Simpan" aktif bila hari berubah. Keluarga: `householdServiceProvider.setHouseholdPeriodStartDay(day)` lalu `ref.invalidate(householdContextProvider)` dan `cashFlowRefreshProvider++` (sama seperti `showHouseholdPeriodSheet`). Pribadi: `cashFlowServiceProvider.setPersonalStartDay(day)` lalu `cashFlowRefreshProvider++` dan `ref.invalidate(personalStartDayProvider)`.
  - Sumber hari tersimpan: keluarga dari `HouseholdContext.periodStartDay`; pribadi dari `personalStartDayProvider` (fallback hari keluarga). "Terakhir diubah oleh X, tanggal" hanya untuk keluarga (`periodStartDayChangedBy/At`); untuk pribadi tulis "Hanya kamu yang bisa mengubahnya." (server tidak mengirim riwayat).
  - Hari baru pribadi yang belum berlaku: ambil dari awal periode PERSONAL berikutnya di `list_periods` (periode mendatang sudah dibangun ulang server); bila tidak ada, tampilkan hanya pratinjau.
  - Mode offline: tombol Simpan nonaktif dengan teks "Butuh koneksi internet" (RPC online-only, sama seperti dialog lama).
- **Menggantikan:** dialog `_showStartDayDialog` di `cash_flow_page.dart` (dihapus), dan baris "Awal periode keluarga" di `profile_page.dart` (diganti baris yang membuka `PeriodSettingsPage`); `showHouseholdPeriodSheet` dihapus bila tidak ada pemakai lain (periksa `grep` dan tes `profile`).

### 4.2 Cash Flow (`cash_flow_page.dart`)

- Hapus bagian "Periode" (daftar 8 kartu) dan tombol "Atur tanggal mulai".
- `SegmentedPills` Keluarga/Pribadi di atas (state lokal `_scope`, default Keluarga).
- Provider baru di file yang sama atau `cash_flow_period_providers.dart`: `selectedPeriodIndexProvider` (0 = ini, 1..3 = lalu), `cashFlowPeriodsFor(scope)` yang menyaring `data['periods']` per `type` dan mengurutkan (aktif, lalu terbaru ke terlama). Budget periode terpilih: `cashFlowBudgetsProvider.family(periodId)` memanggil `service.budgets(id)` (RPC `list_budgets` sudah ada; hanya dipanggil untuk periode non-aktif saat dipilih).
- Hero:
  - Keluarga, periode berjalan: "Batas aman harian" (data `forecast`, tidak berubah) dengan caption yang sama.
  - Periode lalu, atau cakupan Pribadi: "Selisih periode" = `summary.income - summary.expense`, caption "Periode sudah selesai / berjalan · Masuk · Keluar". Forecast server hanya keluarga, jadi hero Pribadi tidak menampilkan batas aman (keputusan, lihat pertanyaan terbuka).
- Kartu periode: judul, `Pill` "Hari ke-N dari M" (atau "Selesai"), `PeriodBar` (isian = persen budget terpakai total, penanda hari ini hanya periode berjalan), teks "Terpakai X% budget, waktu Y% berjalan".
- `StatPair` Keluar/Masuk dari `summary` periode terpilih (delta persen terhadap periode sebelumnya bila ada di daftar; bila tidak ada, pil dihilangkan, bukan angka contoh).
- `ActionTiles`: Budget, Kunci dana, Tagihan, Laporan (callback lama).
- Budget: satu `BekaraCard`, tiap baris `RingProgress` (warna: `number` < 80%, kuning/`accent` 80-99%, `error` >= 100%, memakai `CashFlowRules.budgetHealth`), nama, "Sisa / Lewat", status, mini bar.
- Dana terkunci, Tagihan rutin, kartu "Jatuh tempo hari ini" + Bayar sekaligus: restyle ke `BekaraCard`/`IconChip`/`Pill` tanpa mengubah perilaku (`_dueSection`, `_resolveOccurrence`, `_releaseFund` tetap).
- `FloatingPeriodPill` + sheet **Pilih periode** (`BekaraSheet`): `SegmentedPills` cakupan, 4 baris radio (periode ini "sisa N hari", periode lalu "Keluar X · Masuk Y" dari `summary`), tautan "Ubah tanggal gajian di Pengaturan" (membuka `PeriodSettingsPage`), tautan "Lihat laporan koreksi" hanya bila fitur itu ada di app saat ini (periksa; bila tidak ada, jangan tampilkan).
- `ListView` mendapat padding bawah cukup (96) agar pil tidak menutup isi.

### 4.3 Beranda (`dashboard_tab.dart`, `finance_home_page.dart`)

- Sapaan + nama keluarga (tetap), `HeroCard` "Total saldo" (angka `totalBalance` yang sudah memperhitungkan pending) dengan pil selisih.
- `SegmentedPills` rentang: Periode ini, Periode lalu, 3 bulan, Tahun ini. Angka Keluar/Masuk dihitung **lokal** dari `localTransactionsProvider` memakai `resolveFilterRange` (`transaction_filter.dart`) dengan jenis yang sama seperti ringkasan laporan (EXPENSE + BILL_PAYMENT keluar, INCOME masuk, tanpa CANCELLED/transfer). Fungsi murni baru `summarizeRange(list, range)` di `lib/features/finance/domain/` (tes unit). Delta persen vs periode sebelumnya hanya untuk "Periode ini"; bila periode sebelumnya kosong, pil tidak ditampilkan (tidak ada angka contoh seperti di mockup).
  - Fallback: bila data lokal belum ada (first sync), gunakan `monthlyIncome/monthlyExpense` server seperti sekarang.
- `StatPair`, `ActionTiles` (Catat, Transfer, Tagihan).
- "Dompet kita": baris horizontal `WalletCard` (geser, snap) + tombol "Tambah" di header dan kartu putus-putus "Tambah dompet" di ujung. `DashboardTab` mendapat `onAddWallet`; `finance_home_page.dart` meneruskan `_showWalletDialog` (sheet tambah dompet yang sudah ada, tidak diduplikasi). Aksi tetap hanya tampil bila pengguna boleh membuat dompet (sama seperti halaman Dompet; periksa kondisi di `_openWallets`).
- "Transaksi terakhir": 5 baris `TransactionRow` yang sudah di-restyle (lihat 4.4), tautan "Lihat semua" ke tab Transaksi. Bagian ini baru di Beranda: gunakan `filteredTransactions`/`localTransactionsProvider` yang ada, urut tanggal turun.

### 4.4 Transaksi (`transactions_tab.dart`, `transaction_filter_bar.dart`)

- `TransactionFilterBar`: chip kapsul putih berbayang, aktif `soft` + garis `accent` 1,5px; logika filter tidak berubah (`TransactionFilter` tetap).
- Strip ringkasan (`StatStrip`: Keluar | Masuk | Selisih, 3 kolom dengan pemisah) di bawah filter, dihitung dari `filteredTransactions` dengan `summarizeRange`-style helper yang sama (tanpa CANCELLED).
- `TransactionRow`: kartu per baris radius 18 + bayangan, chip ikon kategori berwarna (nada dari kategori; fungsi murni `toneForCategory(name)` deterministik memilih dari 6 nada, tes), tag "Dikoreksi"/"Dibatalkan" jadi `Pill`. Header hari (`dayh`) dengan total hari. `_Tag`, `_SyncNote` dipertahankan.
- Perilaku (tap, long press, tarik refresh, status sync) tidak berubah.

### 4.5 Kredit (`credit_page.dart`)

- `_accountCard` jadi kartu kredit bergradien (header gradien gelap/ungu untuk PayLater, nama, penyedia, nomor, jumlah tagihan, bar limit, pil status) di atas area aksi putih (tombol kapsul). Gradien dari token `tone` plus dua warna tipe; teks putih dijaga kontras seperti hero.
- Daftar cicilan/tagihan: `GroupedRow`/`IconChip`/`Pill` (Lunas, Terlambat). Sheet bayar/beli (`credit_payment_fields`, `credit_purchase_fields`, `_LabeledField`) hanya terkena tema global.
- Tidak ada perubahan alur.

### 4.6 Laporan (`report_page.dart`)

- Tetap `fl_chart` (bar + donut, sudah ada); hanya restyle: `_TotalCard` jadi `HeroCard` ringan atau `BekaraCard`, batang atas membulat (`BorderRadius` 9), padding bagan, legenda dengan `Pill`, `SegmentedPills` untuk rentang/cakupan bila saat ini memakai chip. Warna seri tetap `palette.series`.
- `ReportCategoryPage`: baris riwayat jadi `GroupedSection`.

### 4.7 Kategori (`categories_page.dart`)

- Daftar jadi `GroupedSection` ("Pengeluaran", "Pemasukan", "Tersembunyi" bila ada) dengan `IconChip` bernada dan `Pill` untuk sifat (Wajib/Fleksibel/Keuangan) dan "Pribadi". Aksi tambah/ubah/sembunyikan tetap (tes `categories_page_test.dart` dijaga lulus).

### 4.8 Halaman lain

`profile_page`, `security_settings_page`, `theme_settings_page` (kartu tema radius 20, garis `accent` 2px saat aktif), `notification_settings_page`, `about_update_page`, `auth_page` dan layar auth, dompet, sheet (`BekaraSheet`), dialog, snackbar: cukup lewat tema global dan ganti `Card`/`ListTile` mentah dengan `BekaraCard`/`GroupedRow` bila murah. Sheet: sudut 30, pegangan 42x5, judul 20.

## 5. Tambahan fungsional

### 5a. Tambah dompet di Beranda
Lihat 4.3. Tanpa perubahan server. Tes widget: kartu "Tambah dompet" memanggil `onAddWallet`.

### 5b. Penjaga tanggal masa depan pada `correct_transaction` (migrasi baru)
Karena tanggal yang dapat diubah sudah ada (temuan 1), pekerjaan server hanya menutup celah validasi:

- File: `supabase/migrations/202612030003_correct_transaction_date_guard.sql`.
- `create or replace function public.correct_transaction(payload jsonb)`: salin versi `202612010007` utuh, tambah setelah `new_date := coalesce(new_date, original.transaction_date);`: bila `corrected > 0` dan `new_date > current_date + 1` maka `raise exception 'VALIDATION_ERROR: date'`. Toleransi +1 hari karena server UTC dan HP WIB (UTC+7); tanpa toleransi, mencatat jam 00:30 WIB ditolak.
- Kompatibel mundur: tanpa `transactionDate`/`correctionDate`, tanggal asli (tidak pernah di masa depan melebihi data lama); hapus (amount 0) tidak diperiksa.
- Idempotensi, hak akses, audit tidak berubah. `revoke/grant` diulang.
- pgTAP: tambah ke `supabase/tests/edit_transaction.sql` (perbarui `plan(n)`): tanggal hari ini+30 ditolak `VALIDATION_ERROR`; hari ini dan kemarin diterima; reversal tetap di tanggal asli; payload lama tanpa tanggal diterima.
- Dart: `FinanceValidation` (klien) menolak tanggal > hari ini+1 sebelum antre (tes `finance_validation_test.dart`); `LocalFinanceWriter.recordEdit` memanggilnya. UI tidak berubah selain gaya (field tanggal sudah ada, `lastDate: DateTime.now()`).
- Tidak ada `db reset`. Terapkan hanya ke Postgres lokal Docker: `begin; \i migration; \i tes; rollback;` (lihat plan). Tidak menyentuh remote.

### 5c. Bayar sekaligus dan kewajiban transfer
Sudah ada di main. Hanya restyle (lihat 4.2).

## 6. Periode: bagaimana app menurunkannya hari ini

| Konsumen | Sumber |
|---|---|
| Hari mulai keluarga | `HouseholdContext.periodStartDay` (RPC household), diubah `setHouseholdPeriodStartDay` |
| Hari mulai pribadi | RPC `set_my_period_start_day`; cache lokal `PersonalPeriodStore`, diisi `cashFlowDataProvider` dari periode PERSONAL aktif; dibaca `personalStartDayProvider` |
| Periode server (Cash Flow, budget, laporan) | RPC `list_periods` via `cashFlowDataProvider['periods']` |
| Rentang lokal "Periode ini/lalu" (Transaksi, Laporan, Beranda baru) | `CashFlowRules.periodFor(date, startDay)` lewat `resolveFilterRange` (pribadi memakai `personalStartDayProvider`, jatuh ke hari keluarga) |

Data untuk pemilih: `periods[type, startDate, endDate, status, summary{income,expense}]`, sudah cukup. Query yang belum ada: tidak ada; hanya `list_budgets(periodId)` untuk periode yang bukan aktif (RPC ada, pembungkus provider baru). Catatan: periode lalu terkunci otomatis mengembalikan `lock_summary` (snapshot), yang bisa berbeda dari kondisi saat ini setelah koreksi; label di sheet tetap "Keluar/Masuk" tanpa klaim lain.

## 7. Strategi pengujian

- Fungsi murni diuji unit: `PeriodBarMath`, `CashFlowRules.nextPeriodAfter`, `summarizeRange`, `toneForCategory`, `BekaraTokens` (kontras per tema + gelap), `heroGradient`.
- Widget test (tanpa golden): `RingProgress`/`PeriodBar` render dan `Semantics`; `SettingsTab` (kelompok, urutan, callback, "Keluar" memanggil `onLogout`, `onInvitePartner` null menyembunyikan baris); `PeriodSettingsPage` (pilih tanggal, simpan keluarga/pribadi memanggil service palsu, tombol nonaktif bila tak berubah/offline); Cash Flow (tidak ada "Atur tanggal mulai"/daftar Periode, pil periode membuka sheet, pilih periode lalu mengganti hero); Beranda (rentang mengubah angka, `onAddWallet` dari header dan kartu putus-putus); Transaksi (strip ringkasan); Kredit/Laporan/Kategori (smoke + tes yang ada tetap lulus).
- Tiap layar baru diuji pada 5 tema (4 terang + gelap) minimal sekali lewat `pumpWidget` dengan `buildAppTheme(palette)` untuk memastikan tidak ada overflow (`tester.takeException() == null`) pada lebar 360 dan skala teks 1.3.
- Tes yang ada (`dashboard_tab_test`, `settings_tab_test`, `cash_flow_sheets_test`, `credit_sheets_test`, `transaction_filter_bar_test`, `transactions_tab_local_test`, `report_page_test`, `categories_page_test`, `finance_home_nav_test`, `profile`) diperbarui bila teks/struktur berubah, tanpa melemahkan asersi.
- `flutter analyze` harus bersih (0 issue) di setiap tugas; `flutter test` penuh di akhir.
- Migrasi/pgTAP: jalankan hanya di Postgres lokal Docker (container Supabase lokal yang sudah ada): `docker exec -i <db> psql -U postgres -v ON_ERROR_STOP=1` dengan `begin; \i migrasi; \i supabase/tests/edit_transaction.sql; rollback;`. Jangan `supabase db reset --local`; jangan perintah remote (`db push`, `link`, `functions deploy`). Catat hasil `ok/not ok`.
- Build akhir (hanya build, tanpa `tool/release.mjs` dan tanpa unggah): `C:\Development\flutter\bin\flutter.bat build apk --debug` lalu `... build apk --release`. `android/key.properties` (gitignored) bila tidak ada, salin dari `D:\Project\Bekara\android\key.properties` (ada); jangan di-commit. Konfigurasi runtime (`config/`) dipakai seperti build biasa.

## 8. Risiko dan pertanyaan terbuka

1. **Kontras hero**: gradien mockup (putih di atas `accent2`) gagal WCAG pada beberapa tema; solusi di 3.1 sedikit menggelapkan ujung gradien. Perlu persetujuan visual pengguna setelah build.
2. **Cash Flow Pribadi**: server tidak punya forecast per cakupan, jadi hero Pribadi = "Selisih periode" (bukan batas aman harian). Bila pengguna ingin batas aman pribadi, butuh RPC baru (di luar cakupan ini).
3. **Beranda rentang**: angka dihitung lokal dari transaksi tersinkron; bisa berbeda tipis dari `dashboard` server (yang menghitung bulan kalender). Perlu diterima.
4. **Tanggal koreksi**: sudah ada; hanya penjaga masa depan yang ditambah (toleransi +1 hari). Konfirmasi pengguna bila ingin lebih ketat.
5. **Hari mulai pribadi tak ada riwayat perubah** di server; teks "terakhir diubah" hanya untuk keluarga.
6. **Impor data / laporan koreksi** ada di mockup tetapi mungkin belum ada di app; tidak ditambahkan sebagai fitur di rencana ini.
7. Perubahan tema global (tombol kapsul, nav pil) berdampak ke semua halaman; tes layar yang ada menangkap regresi tata letak, tetapi perlu pemeriksaan visual di emulator.
