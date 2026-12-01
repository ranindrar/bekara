# Kredit di Catat transaksi — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Belanja kartu kredit/PayLater dan bayar tagihannya dicatat dari form **Catat transaksi**; tab Kredit hanya memantau dan membuka form yang sama.

**Architecture:** Form `_showTransactionDialog` di `finance_home_page.dart` membaca akun kredit dari cache lokal `local_credit_accounts`. Belanja kredit ditulis lewat `LocalFinanceWriter.recordCreditPurchase` (baris lokal + mutasi `post_credit_purchase`, diadopsi lewat `aggregateId`); bayar tagihan memanggil `CreditService.payBill` langsung (online). Satu migrasi memperbaiki nama kartu Keluarga di `sync_tx_row`.

**Tech Stack:** Flutter (Riverpod, Drift), Supabase Postgres + pgTAP.

**Spec:** `docs/superpowers/specs/2026-12-02-credit-input-design.md` · Mockup: branch `docs/credit-unified-mockup`, `docs/mockup/js/sheets/transaksi.js` (sheet `catat`).

## Global Constraints
- Worktree `D:\Project\Bekara-credit-input`, branch `feat/credit-input` (dari main lokal 6a61b04). Selesai → merge ke main lokal. Commit lokal saja, **jangan push, jangan deploy** ke production.
- Flutter: `C:\Development\flutter\bin\flutter.bat`. pgTAP lokal: `npx supabase test db` (Docker Desktop harus jalan).
- Semua teks UI berbahasa Indonesia, persis seperti di bawah.
- Tanpa perubahan RPC kredit. Satu migrasi saja: `supabase/migrations/202612020002_credit_household_name.sql`.
- PayLater selalu `PRIVATE`; akun `HOUSEHOLD` selalu `HOUSEHOLD`; kartu pribadi bebas.
- Belanja kredit boleh offline (antre); bayar tagihan wajib online.
- Belanja/bayar kredit tidak bisa Ubah (sudah dijaga `canEditTransaction(walletIds:)`), dan baris gagal belanja kredit hanya Buang.

## Review Focus
1. Cache kredit kosong (tab Kredit belum pernah dibuka, offline) → form Pengeluaran tetap normal, tanpa grup kartu, tanpa error. Tes di Task 4.
2. Ganti jenis dari Pengeluaran-dengan-kartu ke Pemasukan/Transfer → dompet kembali ke dompet biasa pertama; menyimpan tidak pernah mengirim `walletId` kredit ke `post_transaction`. Tes di Task 4.
3. Belanja kredit offline lalu terkirim → satu baris saja setelah pull (adopsi `aggregateId`), bukan dua. Tes di Task 3.
4. Bayar tagihan saat offline (galat jaringan dari `bills()` atau `payBill`) → pesan "Bayar tagihan butuh koneksi. Coba lagi saat online.", sheet tetap terbuka, tidak ada baris ganda. Tes di Task 5.
5. Akun diarsipkan / akses hilang → hilang dari cache setelah `dashboard()` berikutnya, tidak ditawarkan lagi. Tes di Task 2.

---

### Task 1: Nama kartu Keluarga di sync

**Files:**
- Create: `supabase/migrations/202612020002_credit_household_name.sql`
- Create: `supabase/tests/credit_household_name.sql`

**Interfaces:**
- Produces: `public.sync_tx_row(uuid)` sama bentuknya; hanya aturan penyamaran berubah.

- [ ] **Step 1: Tulis pgTAP gagal** `supabase/tests/credit_household_name.sql`, pola fixture dari `supabase/tests/privacy_transfer.sql` (owner + partner, satu akun kredit `HOUSEHOLD` milik owner, satu PayLater `PRIVATE` milik owner, masing-masing satu belanja via `post_credit_purchase` sebagai owner). Sebagai partner:
  - `sync_tx_row(<belanja kartu keluarga>)->>'walletName'` = nama dompet kartu, `->>'walletId'` = id dompet kartu;
  - `sync_tx_row(<belanja paylater>)->>'walletName'` = `'Kredit pribadi'`, `->>'walletId'` is null;
  - setelah migrasi dijalankan, `sync_changes` memuat `UPSERT` `TRANSACTION` untuk belanja kartu keluarga (re-emit).
- [ ] **Step 2:** `npx supabase db reset` lalu `npx supabase test db` → tes baru FAIL di dua asersi pertama.
- [ ] **Step 3: Migrasi.** `create or replace function public.sync_tx_row` disalin utuh dari `202612010005_sync_pull.sql:14`, dengan keempat kondisi `w.wallet_type in ('CREDIT_CARD','PAYLATER') and w.owner_id <> viewer` (dan versi `ow.`) ditambah `and not exists (select 1 from public.credit_accounts ca where ca.wallet_id = w.id and ca.scope = 'HOUSEHOLD')` (pakai `ow.id` untuk counterpart). Di akhir file: `insert into public.sync_changes(household_id, entity, entity_id, operation) select a.household_id, 'TRANSACTION', a.id, 'UPSERT'` untuk semua aggregate yang punya ledger entry di dompet akun kredit `HOUSEHOLD`.
- [ ] **Step 4:** `npx supabase db reset && npx supabase test db` → semua PASS (termasuk `privacy_transfer.sql` "private credit purchase stays \"Kredit pribadi\"").
- [ ] **Step 5: Commit** `feat(db): show household credit card name to both members`

### Task 2: Cache akun kredit untuk form

**Files:**
- Create: `lib/features/credit/domain/credit_account_option.dart`
- Modify: `lib/features/credit/data/credit_service.dart` (`dashboard()`, tambah `cachedAccounts`)
- Test: `test/features/credit/credit_account_option_test.dart`, `test/features/credit/credit_cache_test.dart`

**Interfaces:**
- Produces:
  - `class CreditAccountOption { final String id, walletId, accountType, scope, accountName; final String remainingLimit, outstanding; final int statementDay, dueDay; bool get isPaylater; String? get lockedScope; factory CreditAccountOption.fromPayload(Map<String, dynamic>) }` — `lockedScope`: PayLater → `'PRIVATE'`, scope `HOUSEHOLD` → `'HOUSEHOLD'`, lainnya null.
  - `Future<List<CreditAccountOption>> CreditService.cachedAccounts(String householdId)` — hanya `status == 'ACTIVE'`, urut `accountName`.
  - `({BigInt amount, String? dueDate}) printedBill(List<Map<String, dynamic>> bills)` — jumlah `outstanding` tagihan berstatus `OPEN`, `PARTIALLY_PAID`, `OVERDUE`; `dueDate` paling awal di antaranya; `(BigInt.zero, null)` kalau tidak ada. Pakai `rupiahOf` yang sudah ada.

- [ ] **Step 1: Tes gagal.**
  - `lockedScope`: PAYLATER/PRIVATE → `'PRIVATE'`; CREDIT_CARD/HOUSEHOLD → `'HOUSEHOLD'`; CREDIT_CARD/PRIVATE → null.
  - `printedBill`: bills `[{status:'UNBILLED',outstanding:'500'},{status:'OPEN',outstanding:'1200',dueDate:'2026-12-05'},{status:'OVERDUE',outstanding:'300',dueDate:'2026-11-05'},{status:'PAID',outstanding:'0'}]` → `(BigInt.from(1500), '2026-11-05')`; `[]` → `(BigInt.zero, null)`.
  - Cache (Drift in-memory, `client.rpc('credit_dashboard')` di-fake seperti tes credit lain): panggilan pertama mengembalikan akun A+B, kedua hanya A → `cachedAccounts` = [A]; akun `status: 'INACTIVE'` tidak dikembalikan; akun rumah tangga lain tidak tersentuh.
- [ ] **Step 2:** `flutter test test/features/credit` → FAIL.
- [ ] **Step 3: Implementasi.** `dashboard()` menghapus baris `localCreditAccounts` milik `householdId` lalu mengisi ulang, dalam transaksi yang sama.
- [ ] **Step 4:** `flutter test test/features/credit` → PASS.
- [ ] **Step 5: Commit** `feat(credit): cached credit accounts and printed bill for the form`

### Task 3: Tulis belanja kredit ke antrean lokal

**Files:**
- Modify: `lib/features/finance/data/local_finance_writer.dart`
- Modify: `lib/core/sync/sync_engine.dart` (`_serverIdOf`)
- Modify: `lib/features/finance/presentation/failed_transaction_sheet.dart` (`canResubmit`)
- Modify: `lib/features/credit/data/credit_service.dart` (hapus `postPurchase`)
- Test: `test/features/finance/local_finance_writer_test.dart`, `test/core/sync_engine_test.dart`, tes yang memanggil `canResubmit`

**Interfaces:**
- Consumes: `CreditAccountOption` (Task 2).
- Produces: `Future<String> LocalFinanceWriter.recordCreditPurchase({required CreditAccountOption account, required String categoryId, required String principal, required String financingCost, required int tenor, required String description, required String scope, required DateTime transactionDate})` → client reference id. `bool canResubmit(LocalTransaction row, {required Set<String> walletIds})`.

- [ ] **Step 1: Tes gagal.**
  - Writer: satu baris `local_transactions` (kind `EXPENSE`, direction `DEBIT`, `walletId` = `account.walletId`, `walletName` = `account.accountName`, amount = pokok ternormalisasi, `syncState` `PENDING_SYNC`) dan satu `pending_mutations` operasi `post_credit_purchase` dengan `params.payload` = `{clientReferenceId, accountId: account.id, categoryId, principal, financingCost, tenor, description, scope, privacyMode, transactionDate:'yyyy-MM-dd'}`; `privacyMode` = `HOUSEHOLD_VISIBLE` untuk HOUSEHOLD, `privacyForScope(scope)` lainnya. `financingCost` `'0'` diterima.
  - Sync engine: hasil RPC `post_credit_purchase` `{id:'p1', aggregateId:'a1'}` → baris lokal diberi `serverId` `'a1'`; pull berikutnya dengan transaksi `a1` menghasilkan satu baris.
  - `canResubmit`: EXPENSE dengan `walletId` di luar `walletIds` → false; EXPENSE dompet dikenal → true; TRANSFER → true.
- [ ] **Step 2:** `flutter test test/features/finance/local_finance_writer_test.dart test/core/sync_engine_test.dart` → FAIL.
- [ ] **Step 3: Implementasi.** `recordCreditPurchase` memakai `_pendingRow` + `_enqueue` seperti `recordTransaction`. `_serverIdOf`: `'post_credit_purchase' => result['aggregateId']`. `canResubmit` menambah syarat `row.kind == 'TRANSFER' || walletIds.contains(row.walletId)`; pemanggil memberi `_knownWalletIds()`. Hapus `CreditService.postPurchase` dan pemakaiannya (sheet lama dihapus di Task 6; sementara arahkan `_showPurchase` ke writer agar build tetap hijau).
- [ ] **Step 4:** `flutter analyze` bersih; `flutter test` → PASS.
- [ ] **Step 5: Commit** `feat(finance): queue credit purchases as local rows`

### Task 4: Form — Pengeluaran pakai kartu

**Files:**
- Create: `lib/features/credit/presentation/installment_preview.dart` (pindahan `_InstallmentPreview` dari `credit_page.dart:1410`, jadi publik `InstallmentPreview`)
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (`_showTransactionDialog`)
- Test: `test/features/finance_sheets_test.dart`

**Interfaces:**
- Consumes: `CreditService.cachedAccounts`, `CreditService.dashboard` (Task 2), `LocalFinanceWriter.recordCreditPurchase` (Task 3).
- Produces: `_showTransactionDialog(wallets, {bool transfer = false, LocalTransaction? resubmit, LocalTransaction? edit, String? creditWalletId, String? payCreditAccountId})` — `creditWalletId` memilih kartu di Pengeluaran; `payCreditAccountId` dipakai Task 5.

Perilaku (salin teks persis):
- Label dompet: Pengeluaran → `'Bayar pakai'`, Transfer → `'Dari dompet'`, Pemasukan → `'Dompet'`.
- Dropdown Pengeluaran baru (bukan `edit`/`resubmit`): bagian dompet biasa, lalu header `'Kartu kredit & PayLater'` dan satu item per akun: `'<accountName> · sisa limit <Rupiah remainingLimit>'`.
- Saat form dibuka: baca `cachedAccounts`, lalu jalankan `dashboard()` di latar (abaikan galat) dan perbarui daftar kalau sheet masih terbuka.
- Kartu terpilih: kotak `'Sisa limit <accountName>'` + nominal; nominal > sisa limit → teks peringatan `'Melebihi sisa limit. Tetap bisa dicatat, akun akan ditandai "Limit terlampaui".'`; dropdown `'Cicilan'` 1–36 (1 = `'Bayar penuh'`, lainnya `'N bulan'`); field `'Biaya/bunga (opsional)'` default `'0'`; `InstallmentPreview`.
- Cakupan: kalau `lockedScope` ada, hanya opsi itu ditampilkan + HintBox `'PayLater selalu tercatat Pribadi.'` / `'Kartu keluarga selalu tercatat Keluarga.'`.
- Ganti jenis ke Pemasukan/Transfer saat kartu terpilih → dompet = dompet biasa pertama.
- Simpan → `recordCreditPurchase`; snackbar `'Belanja kredit disimpan.'`; panggil `requestSync()`.

- [ ] **Step 1: Tes widget gagal** (fixture finance_sheets yang ada, cache kredit diisi lewat Drift):
  - `credit cards listed only for Pengeluaran` — item `'Kartu Belanja · sisa limit Rp 11.725.000'` ada di Pengeluaran, tidak ada setelah memilih Pemasukan.
  - `paylater locks scope to Pribadi` — opsi Keluarga tidak ada, hint PayLater tampil.
  - `switching kind resets card wallet` — pilih kartu → Pemasukan → simpan → mutasi `post_transaction` ber-`walletId` dompet biasa.
  - `card purchase queues post_credit_purchase` — tenor 3, biaya 0 → satu mutasi `post_credit_purchase` dengan `tenor: 3`.
  - `empty credit cache shows no card group` — tanpa baris cache, header `'Kartu kredit & PayLater'` tidak ada dan form tetap bisa menyimpan pengeluaran biasa.
- [ ] **Step 2:** `flutter test test/features/finance_sheets_test.dart` → FAIL.
- [ ] **Step 3:** Implementasi sesuai perilaku di atas.
- [ ] **Step 4:** `flutter analyze` bersih; `flutter test` → PASS.
- [ ] **Step 5: Commit** `feat(finance): spend with a credit card from Catat transaksi`

### Task 5: Form — Transfer bayar tagihan

**Files:**
- Modify: `lib/features/finance/presentation/finance_home_page.dart`
- Test: `test/features/finance_sheets_test.dart`

**Interfaces:**
- Consumes: `CreditService.bills`, `printedBill` (Task 2), `CreditService.payBill`, parameter `payCreditAccountId` (Task 4).

Perilaku:
- Dropdown `'Ke'` (sebelumnya label tujuan): setelah grup yang ada, header `'Bayar tagihan kredit'` + akun cache dengan `outstanding` > 0: `'<accountName> · utang <Rupiah outstanding>'`.
- Memilih akun: panggil `bills(accountId)` → `printedBill`. Kotak `'Tagihan tercetak · jatuh tempo <dd MMM yyyy>'` + nominal, baris kecil `'Total utang <Rupiah outstanding>'`. Nominal diisi tagihan tercetak (kosong kalau nol). Keterangan default `'Bayar tagihan <accountName>'`. Label tombol utama `'Bayar'`. HintBox `'Butuh koneksi. Pembayaran dialokasikan ke tagihan tertua lebih dulu. Tidak dihitung sebagai pengeluaran, karena belanjanya sudah dicatat.'`.
- Galat jaringan (`_looksOffline`-style) dari `bills()` atau `payBill` → galat sheet `'Bayar tagihan butuh koneksi. Coba lagi saat online.'`; sheet tetap terbuka.
- Galat server `CREDIT_OVERPAYMENT` → `'Pembayaran melebihi sisa tagihan.'` (tambahkan ke `FinanceValidation.friendlyError` kalau belum ada).
- Sukses → `payBill(accountId, sourceWalletId, amount, description, paymentDate: tanggal form)`; snackbar `'Pembayaran tagihan dicatat.'`; `requestSync()`.

- [ ] **Step 1: Tes widget gagal:**
  - `pay bill prefills printed bill` — bills fake OPEN 1.250.000 jatuh tempo 2026-12-05 + UNBILLED 500.000 → field nominal `'1.250.000'`, tombol `'Bayar'`.
  - `pay bill uses form date` — tanggal diganti ke kemarin → `payBill` menerima `paymentDate` kemarin.
  - `pay bill offline keeps sheet open` — `payBill` melempar galat jaringan → teks offline tampil, sheet masih ada, tidak ada mutasi antrean.
  - `no printed bill leaves amount empty`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** `flutter analyze`; `flutter test` → PASS.
- [ ] **Step 5: Commit** `feat(finance): pay a credit bill from Transfer`

### Task 6: Tab Kredit membuka form yang sama

**Files:**
- Modify: `lib/features/credit/presentation/credit_page.dart` (hapus `_showPurchase`, `_showPayment`, `_InstallmentPreview`; tombol Belanja/Bayar)
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (`CreditPage(...)` di baris ±317)
- Test: `test/features/credit_sheets_test.dart`

**Interfaces:**
- Produces: `CreditPage({required String householdId, VoidCallback? onChanged, void Function(String walletId)? onRecordPurchase, void Function(String accountId)? onPayBill})`. `FinanceHomePage` memberi `onRecordPurchase: (id) => _showTransactionDialog(_currentWallets(), creditWalletId: id)` dan `onPayBill: (id) => _showTransactionDialog(_currentWallets(), transfer: true, payCreditAccountId: id)`, lalu memuat ulang dashboard Kredit setelah form ditutup.

- [ ] **Step 1: Tes gagal** — ganti tes `pay bill uses a sheet and calls payBill once` dan `private purchase has no privacy choice...`: menekan `'Belanja'` memanggil `onRecordPurchase` dengan `walletId` akun; `'Bayar'` memanggil `onPayBill` dengan `id` akun.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi; hapus kode sheet lama dan import yang tak terpakai. **Step 4:** `flutter analyze`; seluruh `flutter test` → PASS.
- [ ] **Step 5: Commit** `feat(credit): Belanja and Bayar open Catat transaksi`

### Task 7: Dokumentasi status

**Files:** Modify `docs/implementation-status.md`.
- [ ] Tambah catatan: kredit dicatat dari Catat transaksi; migrasi `202612020002` belum dideploy. Commit `docs: credit input status`.
