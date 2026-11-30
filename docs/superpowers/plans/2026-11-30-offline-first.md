# Offline-First Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Beranda, Transaksi, dan Dompet membaca dari salinan lokal (Drift). Catat, transfer, koreksi, dan pembatalan tersimpan dulu di HP lalu dikirim otomatis di latar belakang. Kunci periode dihapus dari server.

**Architecture:**
- **Server:** satu RPC baru `sync_pull` mengirim baris transaksi yang sudah dimasking, dimulai dari cursor `sync_changes`. Setiap respons juga membawa daftar dompet, kategori, dan ringkasan Beranda, yang ukurannya kecil sehingga dikirim penuh setiap kali.
- **HP:** menyimpan semua baris server apa adanya, lalu menggabungkan koreksi dan pembatalan untuk tampilan dengan fungsi murni.
- **Tulis:** setiap tulis menulis baris lokal `PENDING` dan `pending_mutations` dalam satu transaksi Drift.
- **`SyncEngine`:** satu sinkron berjalan pada satu waktu, dan pemicu yang datang bersamaan digabung. Urutannya push lalu pull.

**Tech Stack:** Flutter, Riverpod 2, Drift (schema v4 → v5), Supabase RPC (PL/pgSQL), pgTAP, `connectivity_plus`.

**Spec:** `docs/superpowers/specs/2026-11-30-offline-first-design.md`

## Global Constraints

- **Lingkungan kerja**
  - Worktree `D:\Project\Bekara-offline-first`, branch `feat/offline-first` dari `main`.
  - Flutter: `C:\Development\flutter\bin\flutter.bat`. Supabase CLI: `npx supabase`. Python tidak tersedia.
  - pgTAP lokal: Docker Desktop harus jalan; perintahnya `npx supabase db reset` lalu `npx supabase test db`.
- **Production**
  - Langkah production (db push, rilis APK) butuh persetujuan product owner saat itu juga, dan didahului `db dump` ke `D:\Project\Bekara-backups\<tanggal>-pre-offline-first\`.
- **Teks dan kompatibilitas**
  - Teks UI berbahasa Indonesia.
  - RPC tulis yang ada (`post_transaction`, `post_transfer`, `correct_transaction`, `reverse_transaction`, `create_wallet`, `create_category`) **tidak diubah**.
  - Migration harus kompatibel dengan APK 0.1.0 yang sudah terpasang.
- **Di luar cakupan tahap ini**
  - Kredit, Cash Flow (kecuali penghapusan UI kunci periode dan tombol Sinkronkan), Laporan, import CSV, lampiran, dan `reconcile_wallet` tetap online seperti sekarang.
- **Aturan tampilan koreksi** (dari spec)
  - Baris `kind = REVERSAL` tidak pernah tampil.
  - Baris `REVERSED` yang punya pengganti (ada baris lain dengan `correction_of_id` = id-nya) tidak tampil. Penggantinya ditandai "dikoreksi".
  - Baris `REVERSED` tanpa pengganti tampil dicoret dengan label "dibatalkan" dan tidak dihitung di total.
- **Kepemilikan antrean**
  - `pending_mutations` milik akun lain tidak pernah dikirim, dan hanya dibuang setelah konfirmasi.
- **Privasi setelah paket privasi transparan** (migration `202612010003_privacy_transfer.sql`, rencana `2026-12-01-privacy-transfer.md`)
  - `PRIVATE_FULL` tidak ada lagi: data lama sudah dimigrasi dan input baru disimpan sebagai `PRIVATE_SUMMARY`. Pasangan selalu menerima nominal dan tanggal transaksi pribadi; keterangan, kategori, dan dompet di-null-kan.
  - Semua dompet selalu terlihat oleh anggota household (`partner_visible` diabaikan), jadi tidak ada lagi masking ulang atau tombstone karena dompet disembunyikan.
  - Transfer lintas pemilik terlihat penuh oleh penerima: penerima mendapat sisi `CREDIT` dengan `counterpart_name`/`counterpart_wallet_name`, pengirim sisi `DEBIT`.
  - Aturan masking yang dipakai `sync_pull` mengikuti `list_transactions` versi migration `202612010003`, bukan versi sebelumnya. Bagian rencana ini yang menyebut `PRIVATE_FULL` atau dompet yang disembunyikan (mis. Review Focus 1) sudah tidak berlaku.

## Review Focus

1. **Privasi pasangan di HP:** transaksi `PRIVATE_FULL` milik pasangan tidak pernah tersimpan. Dompet yang disembunyikan pasangan setelah datanya sempat terunduh membuat baris terkait dimasking ulang (nama dompet menjadi "Dompet pribadi" atau null). → pgTAP Task 2 `hidden wallet re-emits transactions`, dan Task 5 test `re-emitted row overwrites stale wallet name`.
2. **App ditutup paksa di tengah push:** setelah dibuka lagi, push mengirim reference yang sama dan server hanya punya satu transaksi. → Task 7 test `crash after server commit resends same reference once`.
3. **Rantai koreksi A→B→C:** hanya C yang tampil, dengan tanda "dikoreksi". Total menghitung C saja. → Task 4 test `chain of corrections shows only the latest`.
4. **Pemicu bersamaan** (app dibuka, simpan, dan koneksi kembali dalam waktu dekat): paling banyak satu sinkron berjalan, ditambah satu putaran lanjutan. → Task 7 test `concurrent requests coalesce into one follow-up`.
5. **App 0.1.0 setelah migration:** Cash Flow lama tetap terbuka (`list_periods` tidak error), sedangkan menu "Tutup dan kunci" memberi galat yang jelas. → pgTAP Task 1 `list_periods still works` dan `lock_period raises FEATURE_REMOVED`.

---

### Task 1: Hapus kunci periode di server

**Files:**
- Create: `supabase/migrations/202611300001_remove_period_lock.sql`
- Create: `supabase/tests/period_unlock.sql`

**Interfaces:**
- Produces: `public.lock_period(uuid)` dan `public.review_period(uuid)` raise `FEATURE_REMOVED`. `public.auto_lock_due_periods()` tidak melakukan apa-apa. Trigger `transaction_period_guard` dan fungsi `assert_period_open()` tidak ada lagi.

- [x] **Step 1: Buat worktree** `git worktree add D:\Project\Bekara-offline-first -b feat/offline-first main`. Salin `config/dev.json`, `config/local.json`, dan `android/key.properties` dari `D:\Project\Bekara`.
- [x] **Step 2: Tulis pgTAP `period_unlock.sql`**, dengan pola seed seperti `supabase/tests/wallet_visibility.sql` (dua user, satu household, satu dompet, satu kategori). Assertion:
  - `lives_ok`: `post_transaction` bertanggal 90 hari lalu, setelah periode itu diberi `auto_lock_on = current_date - 1`.
  - `is`: status periode itu tetap `OPEN` setelah insert.
  - `throws_like`: `lock_period(<id>)` dengan `'%FEATURE_REMOVED%'`.
  - `throws_like`: `review_period(<id>)` dengan `'%FEATURE_REMOVED%'`.
  - `lives_ok`: `list_periods()`.
  - `lives_ok`: `correct_transaction` untuk transaksi bertanggal lama.
  - `lives_ok`: `upsert_budget` untuk periode yang tadinya `LOCKED`.
- [x] **Step 3: Jalankan** `npx supabase db reset && npx supabase test db`. Hasil yang diharapkan: `period_unlock.sql` FAIL, dan file lain tetap PASS.
- [x] **Step 4: Tulis migration:**
  - `drop trigger transaction_period_guard on public.transaction_aggregates`, lalu `drop function public.assert_period_open()`.
  - `update public.financial_periods set status='OPEN', locked_at=null, locked_by=null, updated_at=now(), version=version+1 where status <> 'OPEN'`.
  - Ganti `auto_lock_due_periods()` dengan fungsi tanpa efek.
  - Ganti body `lock_period`/`review_period` dengan `raise exception 'FEATURE_REMOVED'`.
  - Hapus cabang `status = 'LOCKED'` di `upsert_budget` (pemeriksaan `id is null` tetap ada).
  - Pertahankan grant yang ada.
- [x] **Step 5: Jalankan** `npx supabase db reset && npx supabase test db`. Hasil yang diharapkan: semua file PASS.
- [x] **Step 6: Commit** `feat(db): remove period review/lock and auto-lock`.

### Task 2: RPC `sync_pull`

**Files:**
- Create: `supabase/migrations/202611300002_sync_pull.sql`
- Create: `supabase/tests/sync_pull.sql`

**Interfaces:**
- Produces: `public.sync_pull(cursor_value bigint default 0, result_limit integer default 200) returns jsonb`, untuk role `authenticated` saja. Bentuk respons:

```json
{
  "transactions": [{"sequence": 12, "operation": "UPSERT", "id": "<uuid>", "row": { /* TxRow */ }},
                   {"sequence": 13, "operation": "TOMBSTONE", "id": "<uuid>", "row": null}],
  "wallets":    [ /* bentuk persis elemen list_wallets() */ ],
  "categories": [ /* bentuk persis elemen list_categories(null) */ ],
  "dashboard":  { /* bentuk persis dashboard_summary() */ },
  "nextCursor": 13, "hasMore": false, "snapshot": false
}
```

- **TxRow:** kunci camelCase `id, clientReferenceId, kind, status, scope, privacy, ownerId, isOwner, transactionDate, amount, direction, description, walletId, walletName, destinationWalletId, destinationWalletName, categoryId, categoryName, reversalOfId, correctionOfId, updatedAt, version`.
  - Field tersembunyi bernilai `null`, dengan aturan yang sama seperti `list_transactions` versi `202611280001`.
  - `clientReferenceId` hanya diisi untuk pemilik.
  - Untuk transfer, `walletId` adalah dompet asal (DEBIT) dan `destinationWalletId` dompet tujuan (CREDIT). Nama keduanya dimasking dengan `wallet_visible_to_me`.
  - `amount` berupa string desimal.
- **`cursor_value = 0`:** snapshot penuh. Semua transaksi yang terlihat dikirim sebagai `UPSERT` dengan `sequence = 0`, `nextCursor = max(sync_changes.sequence)` untuk household saat itu, `hasMore = false`, dan `snapshot = true`.
- **`cursor_value > 0`:** halaman `sync_changes` dengan entity `TRANSACTION`, sesudah cursor, sebanyak `result_limit`. Baris yang **tidak terlihat** oleh pemanggil dikirim sebagai `TOMBSTONE`, bukan disaring keluar. Status `REVERSED` tetap dikirim sebagai `UPSERT`.
- **Kirim ulang otomatis:** trigger `after update of name, is_shared, partner_visible, active on public.wallets` dan `after update of name on public.categories` menyisipkan `sync_changes` (`TRANSACTION`, `UPSERT`) untuk setiap aggregate yang punya `ledger_entries` pada dompet atau kategori itu.

- [x] **Step 1: Tulis pgTAP `sync_pull.sql`** dengan seed: pemilik, pasangan, satu dompet bersama, satu dompet pribadi pemilik (`partner_visible = true`), dan kategori. Assertion (`set local request.jwt.claims` untuk berganti user seperti di `wallet_visibility.sql`):
  - `snapshot returns all visible rows`: pemilik melihat semua miliknya.
  - `partner never receives PRIVATE_FULL`: tidak ada id itu di snapshot pasangan, dan cursor > 0 memberi `TOMBSTONE` untuk id itu.
  - `PRIVATE_SUMMARY masked for partner`: `amount` terisi, sedangkan `description`, `categoryName`, dan `walletName` null.
  - `transfer carries both wallets`: `walletId` dan `destinationWalletId` sesuai.
  - `correction links`: setelah `correct_transaction`, asli `REVERSED`, pembalik punya `reversalOfId`, dan pengganti punya `correctionOfId`. Ketiganya `UPSERT`.
  - `hidden wallet re-emits transactions`: pemilik mengubah `partner_visible = false`, lalu pull pasangan dari cursor terakhir memuat baris itu lagi dengan `walletName` = `'Dompet pribadi'` atau null.
  - `paging`: `result_limit = 1` menghasilkan `hasMore = true`, lalu `nextCursor` maju.
  - `wallets/categories/dashboard present` pada setiap respons.
  - `anon cannot execute`.
- [x] **Step 2: Jalankan** `npx supabase db reset && npx supabase test db`. Hasil yang diharapkan: `sync_pull.sql` FAIL.
- [x] **Step 3: Tulis migration** dengan helper `public.sync_tx_row(aggregate_id uuid) returns jsonb` (stable, security definer, `search_path=''`) yang menghasilkan TxRow untuk `auth.uid()`, atau `null` kalau tidak terlihat. `sync_pull` memakai helper ini, begitu juga trigger kirim ulang. Grant/revoke mengikuti pola `202611280001`.
- [x] **Step 4: Jalankan** test lagi. Hasil yang diharapkan: semua PASS.
- [x] **Step 5: Commit** `feat(db): sync_pull with masked rows, tombstones and re-emit`.

### Task 3: Drift schema v5

**Files:**
- Modify: `lib/core/database/app_database.dart`, dan regenerate `app_database.g.dart` dengan `flutter.bat pub run build_runner build --delete-conflicting-outputs`
- Test: `test/core/app_database_v5_test.dart`

**Interfaces:**
- **Produces:**
  - Tabel `LocalTransactions`:
    - kolom: `localId` (text PK = clientReferenceId untuk baris buatan HP, atau id server untuk baris yang datang dari server), `serverId` (text nullable, unique), `clientReferenceId` (nullable), `ownerUserId`, `kind`, `status`, `scope`, `privacy`, `isOwner` (bool), `transactionDate` (dateTime), `amount` (text), `direction` (nullable), `description`, `walletId`, `walletName`, `destinationWalletId`, `destinationWalletName`, `categoryId`, `categoryName` (semuanya nullable), `reversalOfId`, `correctionOfId` (nullable), `syncState` (`SYNCED`/`PENDING`/`FAILED`), `errorMessage` (nullable), `serverVersion` (int), `updatedAt`;
    - indeks pada `transactionDate`, `categoryId`, `walletId`.
  - `LocalCategories`: `id` PK, `payloadJson`.
  - `LocalDashboard`: `key` PK (`'current'`), `payloadJson`, `syncedAt`.
  - `LocalWallets` dibuat ulang menjadi `id` PK, `payloadJson`, `sortIndex`.
  - `PendingMutations` ditambah `ownerUserId` (text, default `''`) dan `localTransactionId` (nullable).
  - `schemaVersion => 5`.
  - `clearUserScopedData({String? keepPendingOfOtherThan})`: menghapus semua tabel, kecuali baris `pending_mutations` yang `ownerUserId` ≠ `keepPendingOfOtherThan` (antrean akun lain disisihkan).

- [x] **Step 1: Tulis test** (memakai `NativeDatabase.memory()`):
  - `fresh v5 creates all tables`: insert dan select satu baris tiap tabel baru.
  - `upgrade from v4 keeps pending mutations`: buat DB v4 dengan `PendingMutations` berisi 1 baris lewat skema mentah SQL v4 (`CREATE TABLE pending_mutations (...)`, `PRAGMA user_version = 4`), buka dengan `AppDatabase`, lalu baris itu masih ada dengan `ownerUserId == ''`.
  - `clear keeps other owners pending`: pending milik `u1` dan `u2`, lalu `clearUserScopedData(keepPendingOfOtherThan: 'u2')`. Yang tersisa hanya milik `u1`, dan tabel lain kosong.
- [x] **Step 2: Jalankan** `flutter.bat test test/core/app_database_v5_test.dart`. Hasil yang diharapkan: FAIL (kompilasi).
- [x] **Step 3: Implementasi** tabel dan migration `if (from < 5)`: `addColumn` untuk dua kolom pending, `deleteTable('local_wallets')`, lalu `createTable` untuk `localWallets`, `localTransactions`, `localCategories`, dan `localDashboard`. Pending lama yang `ownerUserId`-nya kosong diadopsi oleh pengguna yang login berikutnya (lihat Task 9).
- [x] **Step 4: Jalankan** test ini dan seluruh `flutter.bat test`. Hasil yang diharapkan: PASS.
- [x] **Step 5: Commit** `feat(local): drift v5 local transactions, wallets, categories, dashboard`.

### Task 4: Penggabungan tampilan (fungsi murni)

**Files:**
- Create: `lib/features/finance/domain/transaction_folding.dart`
- Test: `test/features/finance/transaction_folding_test.dart`

**Interfaces:**
- Produces:
  - `enum DisplayState { normal, corrected, cancelled }`.
  - `class DisplayTransaction { final LocalTransaction row; final DisplayState state; final List<LocalTransaction> history; }`. `history` berisi rantai yang lebih lama, dari yang terbaru ke terlama.
  - `List<DisplayTransaction> foldForDisplay(List<LocalTransaction> rows)`: urut tanggal turun, lalu `updatedAt` turun.
  - `Map<String, BigInt> pendingBalanceDelta(List<LocalTransaction> rows)`: per `walletId`, efek baris `PENDING` (INCOME +, EXPENSE −, transfer − asal + tujuan). Nominal dibulatkan ke rupiah utuh.

- [x] **Step 1: Tulis test:**
  - `reversal rows never shown`.
  - `corrected original hidden, replacement marked corrected`.
  - `chain of corrections shows only the latest` (A→B→C: hanya C tampil, history = [B, A]).
  - `pure cancellation shown as cancelled`.
  - `pending correction`: asli lokal yang ditandai `PENDING` + `correctionOfId` lokal tampil dengan nilai baru.
  - `pendingBalanceDelta for income, expense, transfer`.
  - `synced rows add no delta`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi.** Satu lintasan membangun `Map<id, replacement>` dari `correctionOfId` dan set id yang dibalik dari `reversalOfId`, lalu menyaring sesuai aturan di Global Constraints.
- [x] **Step 4: Jalankan** test. Hasil yang diharapkan: PASS.
- [x] **Step 5: Commit** `feat(finance): fold corrections and cancellations for display`.

### Task 5: Menerapkan hasil `sync_pull` ke Drift

**Files:**
- Create: `lib/core/sync/sync_pull_applier.dart`
- Test: `test/core/sync_pull_applier_test.dart`

**Interfaces:**
- Consumes: tabel Task 3 dan bentuk respons Task 2.
- Produces: `class SyncPullApplier { SyncPullApplier(AppDatabase db); Future<int> apply(Map<String, dynamic> response, {required String householdId, required String ownerUserId}); }`. Mengembalikan `nextCursor` dan menyimpannya ke `SyncCursors` beserta `lastSuccessAt`.

- [x] **Step 1: Tulis test:**
  - `snapshot replaces local synced rows`: baris `SYNCED` yang tidak ada di snapshot dihapus. Baris `PENDING`/`FAILED` dipertahankan.
  - `upsert by server id`.
  - `pending row adopted by clientReferenceId`: baris lokal `PENDING` berubah menjadi `SYNCED` dengan `serverId` dari server, tanpa duplikat.
  - `pending correction adopted by correctionOfId`: penanda koreksi lokal diganti dengan pengganti dari server.
  - `tombstone deletes row`.
  - `re-emitted row overwrites stale wallet name`.
  - `wallets/categories/dashboard replaced wholesale`.
  - `cursor saved`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi** dalam satu `database.transaction`. Pemetaan TxRow ke kolom ditulis eksplisit, dan `amount` disimpan sebagai string.
- [x] **Step 4: Jalankan** test. Hasil yang diharapkan: PASS.
- [x] **Step 5: Commit** `feat(sync): apply sync_pull pages to local tables`.

### Task 6: Tulis lokal (optimistic)

**Files:**
- Create: `lib/features/finance/data/local_finance_writer.dart`
- Modify: `lib/features/finance/data/finance_service.dart`. `postTransaction`, `postTransfer`, dan `reverseTransaction` dipindah ke writer. `_financialRpc`/`_looksOffline` dihapus dari service. `correctTransaction` dipindah dari `cash_flow_service.dart` ke writer.
- Test: `test/features/finance/local_finance_writer_test.dart`

**Interfaces:**
- Consumes: tabel Task 3.
- Produces: `class LocalFinanceWriter { LocalFinanceWriter(AppDatabase db, {required String Function() currentUserId, Uuid uuid}); }` dengan method:
  - `Future<String> recordTransaction({walletId, categoryId, kind, amount, description, scope, privacyMode, transactionDate})`
  - `Future<String> recordTransfer({sourceWalletId, destinationWalletId, amount, description, transactionDate})`
  - `Future<void> recordCorrection({required String serverTransactionId, required String correctedAmount, required String description, required String reason, required DateTime correctionDate})`
  - `Future<void> recordReversal({required String serverTransactionId, required String reason})`
  - `Future<void> discard(String clientReferenceId)`
  - `Future<String> resubmit(String clientReferenceId, {/* field sama seperti recordTransaction */})`

  Setiap method menulis `LocalTransactions` (`PENDING`, nama dompet/kategori diambil dari `LocalWallets`/`LocalCategories`) dan `PendingMutations` (`operation` = nama RPC, `payloadJson` = `{"params": ...}` persis seperti payload `FinanceService` saat ini, `ownerUserId`, `localTransactionId`) dalam satu transaksi Drift. Nilai kembalian adalah `clientReferenceId`. `resubmit` memakai **reference baru** dan menghapus yang lama, karena server mungkin sudah menyimpan hash payload lama dengan status gagal.

- [x] **Step 1: Tulis test:**
  - `record writes local row and queue atomically`.
  - `transfer row carries both wallets`.
  - `correction of PENDING row throws StateError('Tunggu sampai transaksi terkirim')`.
  - `correction marks original pending with new amount`.
  - `discard removes both`.
  - `resubmit uses a new reference`.
  - `queue owner is current user`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi.** Validasi tetap memakai `FinanceValidation` yang sudah ada.
- [x] **Step 4: Jalankan** test, lalu `flutter.bat analyze`. Hasil yang diharapkan: PASS dan bersih. Pemanggil lama sudah dipindah ke writer, atau dibiarkan memanggil service sampai Task 8 kalau ada yang tertinggal (analyze tetap harus bersih).
- [x] **Step 5: Commit** `feat(finance): optimistic local writes with queued mutations`.

### Task 7: `SyncEngine` (push, pull, pemicu)

**Files:**
- Create: `lib/core/sync/sync_engine.dart` dan `lib/core/sync/sync_transport.dart`
- Modify: `lib/core/sync/sync_service.dart` (dihapus, digantikan engine), `pubspec.yaml` (tambah `connectivity_plus`), dan `lib/core/providers/core_providers.dart`
- Test: `test/core/sync_engine_test.dart`

**Interfaces:**
- Consumes: Task 5 (`SyncPullApplier`) dan Task 3.
- Produces:
  - `abstract class SyncTransport { Future<dynamic> rpc(String function, Map<String, dynamic> params); }`, dengan implementasi `SupabaseSyncTransport`.
  - `enum SyncPhase { idle, syncing, offline, error }`.
  - `class SyncStatus { SyncPhase phase; DateTime? lastSuccessAt; int pendingCount; int failedCount; }`.
  - `class SyncEngine { Stream<SyncStatus> get status; Future<void> requestSync(); }`.
  - Provider: `syncEngineProvider`, `syncStatusProvider` (StreamProvider).
- Aturan push:
  - Hanya `pendingMutations` dengan `ownerUserId == currentUserId`, berurutan `createdAt`.
  - Galat jaringan: tetap `PENDING`, hentikan push, lalu set `offline`. Galat jaringan dikenali dengan logika `_looksOffline` lama, dipindah ke `isNetworkError(Object)`.
  - Galat lain: baris lokal menjadi `FAILED` dengan `errorMessage = userMessageFor(error)`, antrean ditandai `SYNC_FAILED`, lalu lanjut ke item berikutnya.
- `userMessageFor`:
  - `VALIDATION_ERROR` → "Data tidak valid, periksa lagi"
  - `FORBIDDEN` → "Tidak punya akses ke dompet atau kategori ini"
  - `NOT_FOUND` → "Dompet atau kategori sudah tidak ada"
  - `WALLET_INACTIVE` → "Dompet sudah dinonaktifkan"
  - selain itu → "Gagal disimpan server"
- Pemicu: panggilan `requestSync()` dari UI, `AppLifecycleState.resumed`, dan `connectivity_plus` yang berubah dari none ke ada koneksi.

- [x] **Step 1: Tulis test** dengan `FakeTransport` yang menyimpan panggilan dan idempoten per reference:
  - `push then pull in order`.
  - `network error keeps pending and reports offline`.
  - `server rejection marks FAILED with Indonesian message`.
  - `crash after server commit resends same reference once`: transport menerima lalu melempar galat jaringan, sehingga panggilan berikutnya mengirim reference yang sama, dan transport hanya punya satu baris.
  - `concurrent requests coalesce into one follow-up`: tiga `requestSync()` saat sinkron pertama berjalan menghasilkan total tepat 2 putaran.
  - `other owner's queue never pushed`.
  - `pull loops until hasMore false`.
  - `legacy queue item without localTransactionId is pushed`: antrean dari app 0.1.0 punya `localTransactionId` null. Item itu tetap dikirim, dan saat ditolak hanya antreannya yang ditandai `SYNC_FAILED`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi.** Single-flight memakai `Future? _running` dan `bool _again`. Pull memanggil `sync_pull` dengan cursor dari `SyncCursors` (0 kalau belum ada). `householdId` diambil dari `HouseholdContext` yang sudah ada di provider.
- [x] **Step 4: Jalankan** test, lalu seluruh `flutter.bat test`. Hasil yang diharapkan: PASS.
- [x] **Step 5: Commit** `feat(sync): background sync engine with coalesced triggers`.

### Task 8: UI membaca data lokal

**Files:**
- Modify:
  - `lib/features/finance/presentation/finance_home_page.dart`: `financeDataProvider` diganti StreamProvider lokal. `_showTransactionDialog`, koreksi, dan pembatalan memanggil `LocalFinanceWriter` lalu `requestSync()`. `RefreshIndicator` di Beranda dan Transaksi memanggil `requestSync()`. Banner "N perubahan menunggu sinkronisasi" diganti status sinkron.
  - `lib/features/finance/presentation/dashboard_tab.dart`: saldo = `totalBalance` lokal + jumlah `pendingBalanceDelta` untuk dompet kas yang terlihat. Teks "Diperbarui X lalu" diambil dari `lastSuccessAt`, atau "Offline · diperbarui X lalu".
  - `lib/features/cash_flow/presentation/cash_flow_page.dart`: hapus tombol **Sinkronkan** dan menu "Tandai sudah direview"/"Tutup dan kunci". Daftar periode, tanggal mulai, dan "Lihat laporan koreksi" tetap ada.
- Create: `lib/features/finance/presentation/local_finance_providers.dart` dan `lib/features/finance/presentation/failed_transaction_sheet.dart`
- Test: `test/features/finance/transactions_tab_local_test.dart` dan `test/features/finance/dashboard_pending_test.dart`

**Interfaces:**
- Consumes: Task 4, 6, dan 7.
- Produces: `localTransactionsProvider` (`StreamProvider<List<DisplayTransaction>>`), `localWalletsProvider` (`StreamProvider<List<Map<String, dynamic>>>`, urut `sortIndex`), `localDashboardProvider` (`StreamProvider<Map<String, dynamic>?>`).

- [x] **Step 1: Tulis widget test** dengan DB memori yang berisi baris contoh:
  - `pending row shows "Belum terkirim"`.
  - `failed row shows message and opens sheet with Ubah and Buang`.
  - `corrected row shows "Dikoreksi" and tap opens history`.
  - `cancelled row is struck through`.
  - `first launch with empty cache shows "Belum ada data. Sambungkan internet untuk sinkron pertama."` (bukan spinner abadi).
  - `dashboard adds pending expense to balance` (total 1.000.000, pending −185.000, tampil Rp815.000).
  - `cash flow has no Sinkronkan or lock menu`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi.** Buat dompet, buat kategori, atur visibilitas dompet, dan rekonsiliasi tetap memanggil RPC online, lalu memanggil `requestSync()` agar daftar lokal ikut berubah. Teks tanda: `Belum terkirim`, `Gagal: <errorMessage>`, `Dikoreksi`, `Dibatalkan`. Lembar gagal: **Ubah** membuka form Catat terisi lalu memanggil `resubmit`; **Buang** meminta konfirmasi "Buang transaksi ini? Belum tersimpan di server." lalu memanggil `discard`.
- [x] **Step 4: Jalankan** seluruh `flutter.bat test` dan `flutter.bat analyze`. Hasil yang diharapkan: PASS dan bersih.
- [x] **Step 5: Commit** `feat(ui): home tabs read local data with sync status`.

### Task 9: Keluar dan ganti akun tanpa kehilangan antrean

**Files:**
- Modify: `lib/core/database/local_data_owner.dart`, `lib/features/more/presentation/more_tab.dart` (onLogout), dan `finance_home_page.dart` (banner antrean akun lain)
- Test: `test/core/local_data_owner_test.dart` (perluas) dan `test/features/logout_guard_test.dart`

**Interfaces:**
- Consumes: `clearUserScopedData({keepPendingOfOtherThan})` dari Task 3.
- Produces: `Future<int> unsentCountFor(AppDatabase db, String userId)` dan `Future<int> foreignUnsentCount(AppDatabase db, String userId)`.

- [x] **Step 1: Tulis test:**
  - `claim by new user keeps previous owner's queue`.
  - `legacy pending with empty owner adopted by first claimant`.
  - `returning owner's queue becomes pushable again`.
  - `logout blocked when unsent > 0`: dialog berisi "Ada 2 transaksi belum terkirim. Sambungkan internet dulu agar tidak hilang." dengan tombol **Lihat** dan **Tutup**, dan `signOut` tidak dipanggil.
  - `logout allowed when queue empty`.
  - `foreign queue banner offers discard with confirmation`.
- [x] **Step 2: Jalankan** test. Hasil yang diharapkan: FAIL.
- [x] **Step 3: Implementasi.** `claimLocalData` memanggil `clearUserScopedData(keepPendingOfOtherThan: userId)` ketika pemilik berubah, dan menetapkan `ownerUserId = userId` untuk pending yang kosong. Teks banner: "Ada N transaksi dari akun lain yang belum terkirim di HP ini." dengan aksi **Buang**.
- [x] **Step 4: Jalankan** seluruh `flutter.bat test`. Hasil yang diharapkan: PASS.
- [x] **Step 5: Commit** `feat(local): guard sign-out and keep other accounts' unsent queue`.

### Task 10: Dokumen, deploy, dan rilis

**Files:**
- Modify:
  - `docs/architecture-decision.md`: bagian 3.1 dan 5 menjadi offline-first, tanpa kunci periode.
  - `docs/implementation-status.md`
  - `docs/database-schema.md`: `sync_pull` dan Drift v5.
  - `pubspec.yaml`: versi `0.2.0+3`.

- [x] **Step 1: Perbarui dokumen** dan versi, lalu commit `docs: offline-first architecture and status`.
- [ ] **Step 2: Review akhir** seluruh branch, lalu merge ke `main` setelah lulus. Hasil yang diharapkan: `flutter.bat test` dan `npx supabase test db` PASS di `main`.
- [ ] **Step 3 (persetujuan product owner):** `npx supabase db dump --linked -f D:\Project\Bekara-backups\<tgl>-pre-offline-first\schema.sql` (ditambah `--data-only`), lalu `npx supabase db push --yes`, lalu `npx supabase test db --linked`. Hasil yang diharapkan: semua PASS di remote.
- [ ] **Step 4 (persetujuan product owner):** `node tool/release.mjs --notes "Offline-first: data tersimpan di HP, sinkron otomatis"`. Hasil yang diharapkan: `✓ Bekara 0.2.0 (build 3) sudah live.`
- [ ] **Step 5: Uji manual di HP**, dicatat di `docs/implementation-status.md`:
  - Mode pesawat → catat 2 transaksi → keduanya tampil "Belum terkirim".
  - Nyalakan koneksi → keduanya menjadi tersinkron tanpa menekan tombol.
  - Koreksi satu transaksi → tampil satu baris "Dikoreksi".
  - Keluar saat ada antrean → ditolak.
  - Kalau Asqa sudah bergabung: pasangan melihat transaksi Keluarga setelah membuka app.
- [ ] **Step 6: Commit** catatan uji, lalu push `main`.

## Catatan eksekusi

### Tahap A (Task 1–5), 1 Des 2026

- **Nama migration:** `202612010004_remove_period_lock.sql` dan `202612010005_sync_pull.sql` (bukan `202611300001/2`), supaya urut setelah paket akun dan privasi.
- **Task 1**
  - Migration juga mengosongkan `reviewed_*`, `review_summary`, `locked_*`, dan `lock_summary`, supaya `list_periods` menampilkan ringkasan terkini, bukan ringkasan saat dikunci.
  - `upsert_budget` dengan `periodId` yang tidak ada sekarang memberi `NOT_FOUND: period` (sebelumnya `PERIOD_LOCKED`).
  - Assertion `transaction period guard is installed` di `phase2_cashflow.sql` dibalik menjadi `... is removed`.
- **Task 2: bentuk TxRow mengikuti `list_transactions` versi `202612010003`**
  - Semua transaksi household terlihat, jadi `TOMBSTONE` hanya muncul untuk perubahan yang tidak bisa dibaca pemanggil (aggregate tidak ada, atau bukan household aktifnya).
  - Kunci TxRow: `id, clientReferenceId, kind, status, scope, privacy, ownerId, isOwner, transactionDate, amount, direction, description, walletId, walletName, counterpartWalletId, counterpartWalletName, counterpartName, categoryId, categoryName, reversalOfId, correctionOfId, updatedAt, version`.
  - **`destinationWalletId/Name` diganti `counterpartWalletId/Name`.** Transfer dikirim sesuai sisi yang dilihat pemanggil: `walletId` adalah dompet pemanggil (`direction` `DEBIT` = asal, `CREDIT` = tujuan untuk penerima transfer lintas pemilik), dan `counterpartWallet*` adalah sisi lainnya. `counterpartName` adalah orang di sisi lain (null untuk transfer antar dompet sendiri).
  - Detail (`direction`, `description`, `walletId/Name`, `categoryId/Name`, `counterpart*`) hanya untuk pemilik atau `HOUSEHOLD_VISIBLE`. Dompet kredit milik orang lain tampil `'Kredit pribadi'` dengan id null.
  - Snapshot (`cursor_value = 0`) mengabaikan `result_limit`. Halaman inkremental hanya membaca `sync_changes` entity `TRANSACTION`; setiap id muncul sekali per halaman (sequence terbaru). `result_limit` maksimal 500.
  - Helper bernama `sync_tx_row(target_id uuid)`, karena nama parameter `aggregate_id` bentrok dengan kolom di PL/pgSQL. Helper ini internal (tidak di-grant ke `authenticated`).
  - Kirim ulang otomatis hanya pada perubahan `wallets.name`, `categories.name`, dan `profiles.display_name` (untuk transfer lintas pemilik). Visibilitas dompet tidak lagi memengaruhi masking.
- **Task 3**
  - Kolom transfer di `LocalTransactions` adalah `counterpartWalletId`, `counterpartWalletName`, dan `counterpartName` (lihat Task 2). Nama index: `local_transactions_{date,category,wallet}_idx`.
  - Upgrade ke v5 juga mengosongkan `sync_cursors`, karena cursor `sync_changes` lama bukan cursor `sync_pull`. Sinkron pertama setelah update menjadi snapshot penuh.
  - **Untuk Task 7:** `SyncService` lama masih menulis cursor `sync_changes` ke `SyncCursors` dengan `householdId` yang sama, jadi harus dihapus sebelum engine baru dipakai.
  - Restore backup ikut membawa `ownerUserId` dan `localTransactionId` dari antrean.
- **Task 4: penanda lokal, kontrak untuk Task 6**
  - **Koreksi tertunda:** baris baru di `LocalTransactions` (`localId` = reference koreksi, `serverId` null, `PENDING`, `correctionOfId` = id server asli, nilai baru, field lain disalin dari asli). Baris asli tidak diubah. `foldForDisplay` menyembunyikan asli dan menampilkan penanda sebagai `corrected`.
  - **Pembatalan tertunda:** baris `kind = REVERSAL`, `PENDING`, `reversalOfId` = id asli, `clientReferenceId` = reference yang dikirim ke `reverse_transaction` (server memakai reference itu untuk aggregate pembalik, jadi pull mengadopsinya). Asli tampil `cancelled`.
  - `DisplayTransaction` ditambah `reversals` (baris REVERSAL per id asli; deskripsinya adalah alasan koreksi) dan getter `counted`.
  - Helper tambahan: `transactionKey`, `displayTotal`, `rupiahOf`.
  - `pendingBalanceDelta`:
    - Koreksi tertunda dihitung sebagai efek baru dikurangi efek asli.
    - Pembatalan tertunda dihitung sebagai minus efek asli.
    - Keduanya 0 kalau asli sudah `REVERSED` di server.
    - Baris `FAILED` tidak dihitung.
  - Urutan tampil: tanggal, lalu `updatedAt`, lalu `localId` (stabil).
- **Task 5**
  - `SyncPullApplier(db, {clock})`. Adopsi berurutan:
    1. `serverId` yang sama;
    2. `clientReferenceId` yang sama, untuk baris belum terkonfirmasi milik `ownerUserId`;
    3. penanda koreksi (`correctionOfId` sama dan `serverId` null).
  - Baris yang diadopsi mempertahankan `localId` (reference lokal), supaya `pendingMutations.localTransactionId` tetap menunjuk ke baris itu.
  - `updatedAt` tersimpan dengan presisi detik (format DateTime bawaan Drift).

### Tahap B (Task 6–9, Task 10 Step 1), 1 Des 2026

- **Task 6**
  - Konstruktor: `LocalFinanceWriter(db, {required currentUserId, newReference, clock})` (bukan `Uuid uuid`), supaya test bisa memakai reference dan jam tetap.
  - **Koreksi ke 0 = pembatalan tertunda** (baris `REVERSAL` lokal), karena `correct_transaction` dengan nominal 0 hanya membuat pembalik. Antrean tetap `correct_transaction` (aturan izinnya: pemilik atau cakupan Keluarga).
  - Penanda koreksi memakai tanggal transaksi asli (kontrak Tahap A). Server memakai tanggal koreksi untuk pengganti (bug tanggal koreksi yang sudah diketahui, di luar cakupan), jadi baris bisa pindah tanggal setelah sinkron.
  - Koreksi/pembatalan ditolak dengan `StateError` bila asli belum `SYNCED` ("Tunggu sampai transaksi terkirim"), sudah dibatalkan, atau masih punya koreksi lain yang menunggu.
  - Tambahan `resubmitTransfer` untuk transfer yang ditolak.
  - Pemindahan dari `FinanceService`/`CashFlowService` dilakukan di Task 8, saat UI berpindah ke writer.
- **Task 7**
  - `SyncEngine({db, transport, scope})`: `scope` mengembalikan `SyncScope(userId, householdId)` per putaran (menunggu `localDataOwnerProvider` dan `householdContextProvider`). Provider membuat engine baru per akun, dan engine lama berhenti menulis setelah di-dispose.
  - `status({userId, householdId})` adalah method (bukan getter), ditambah `currentStatus()`.
  - Setelah RPC diterima, id server dari respons (`id`, atau `replacementId`/`reversalId` untuk koreksi) disimpan di baris lokal. Baris tetap `PENDING` sampai pull mengonfirmasi. Ini juga menangani pembatalan lewat koreksi 0, yang reference pembaliknya dibuat server.
  - Yang dikirim: `PENDING_SYNC`/`SYNCING`, ditambah `SYNC_FAILED` dari app 0.1.0 dengan `last_error = NETWORK_OR_SERVER_ERROR` (dulu itu galat jaringan). Penolakan dari engine baru tidak dikirim ulang otomatis.
  - `UNAUTHENTICATED`/JWT dianggap sementara: antrean tetap menunggu dan status menjadi `error`.
  - `connectivityChangesProvider` kosong secara bawaan dan di-override di `bootstrap.dart` dengan `connectivity_plus` 7.x, supaya test tidak memanggil plugin. Pemicu dipasang lewat widget `SyncTriggers` di `FinanceHomePage`.
  - `SyncService` lama dihapus.
  - Antrean offline Kredit (`post_credit_purchase`) sekarang mengisi `ownerUserId`.
- **Task 8**
  - Provider tambahan: `localTransactionRowsProvider`, `pendingBalanceDeltaProvider`, `localCategoriesProvider` (form Catat memakai kategori lokal agar bisa offline), `categoryReportProvider` (Laporan tetap online).
  - Saldo per dompet (Beranda dan Pengaturan → Dompet) juga ditambah efek pending, bukan hanya total.
  - Teks status: "Diperbarui X lalu", "Offline · diperbarui X lalu", "Menyinkronkan…", "Sinkron gagal · …", ditambah "N belum terkirim" / "N gagal terkirim". Di Cash Flow diawali "Sinkron otomatis".
  - Ketuk baris: `FAILED` membuka lembar gagal; "Dikoreksi"/"Dibatalkan" membuka riwayat; lainnya membuka lampiran (baris yang belum terkirim belum bisa diberi lampiran). **Ubah** hanya untuk transaksi dan transfer baru; koreksi yang ditolak hanya bisa dibuang.
  - Rekonsiliasi dompet yang masih punya transaksi pending ditolak sementara ("Tunggu sampai transaksi terkirim"), supaya selisih tidak dihitung dua kali.
  - Isian nominal koreksi/rekonsiliasi memakai `editableAmount` (sebelumnya "50000.00" terbaca 5000000).
  - Snackbar simpan: "Transaksi disimpan." / "Koreksi disimpan.".
  - Di Cash Flow, judul periode tidak lagi menampilkan status dan baris "Auto-lock" dihapus.
  - `FinanceService` sekarang hanya berisi panggilan online. `reviewPeriod`/`lockPeriod`/`correctTransaction` dihapus dari `CashFlowService`.
- **Task 9**
  - **Kontrak `clearUserScopedData` diubah** menjadi `{bool keepPendingMutations}`. Versi Tahap A menghapus antrean milik akun yang login, sehingga antrean pemilik yang kembali ikut hilang.
  - `claimLocalData`: antrean tanpa pemilik diberikan ke pemilik cache yang tercatat, atau ke akun yang login bila belum ada.
  - Ada banner tambahan di Transaksi untuk perubahan yang ditolak tetapi tidak punya baris di daftar (antrean 0.1.0, Kredit, atau dari sebelum cache dibersihkan), dengan aksi **Buang**. Tanpa ini, keluar bisa terblokir selamanya.
- **Test widget dengan Drift:** `localTestWidgets` (di `test/features/finance/local_finance_fixture.dart`) melepas widget tree di akhir test agar timer penutupan stream Drift selesai di dalam test.

### Perbaikan review, 1 Des 2026 (branch `fix/offline-review`)

- **Adopsi koreksi lewat `correctionOfId` dihapus** (`SyncPullApplier`). Koreksi pasangan atas transaksi yang sama dulu bisa menimpa penanda koreksi milik pengguna, lalu penolakan menandai baris asli pasangan `FAILED`. Koreksi sendiri yang diterima sudah mendapat id server dari push. `_refused` hanya mengubah baris lokal yang belum punya id server.
- **Koreksi/pembatalan yang ditolak terlihat di baris aslinya.** `REVERSAL` dan koreksi yang `FAILED` tidak lagi melipat transaksi asli (tetap dihitung). `DisplayTransaction.failedChange` menempelkan penanda ke baris yang menampilkan aslinya (atau rantai koreksi pasangan), dengan catatan "Pembatalan gagal: …"/"Koreksi gagal: …". Ketuk baris membuka "Perubahan gagal dikirim" dan hanya ada **Buang** (penanda dan antreannya dihapus). Banner "perubahan ditolak server" sekarang dihitung di Dart (`unreachableFailedMutations`): antrean tanpa baris, penanda yang aslinya tidak ada di HP, atau id lokal yang sudah dipakai baris server. Jadi keluar tidak pernah terblokir oleh sesuatu yang tidak bisa dijangkau.
- **Hanya kode bisnis yang membuat `FAILED`**: `VALIDATION_ERROR`, `FORBIDDEN`, `NOT_FOUND`, `NOT_FOUND_OR_VERSION_CONFLICT`, `VERSION_CONFLICT`, `WALLET_INACTIVE`, `TRANSFER_SAME_WALLET`, `IDEMPOTENCY_CONFLICT`, `LOCKED_FUNDS_IN_USE`, `CREDIT_*`, `PERIOD_LOCKED` (server lama), dan `FEATURE_REMOVED` (`businessErrorCodes` di `sync_transport.dart`). Galat lain (5xx, 504 setelah commit, cache skema PGRST, rate limit, tak dikenal) membuat antrean tetap `PENDING`, putaran push berhenti, status `error`/`offline`, lalu reference yang sama dikirim lagi pada pemicu berikutnya. `SYNC_FAILED` tanpa kode bisnis (`NETWORK_OR_SERVER_ERROR` dari 0.1.0, `SERVER_ERROR` dari build sebelumnya) dimasukkan lagi ke antrean dan dikirim dengan reference lama. **Ubah** menolak kegagalan seperti itu (`LocalFinanceWriter.retrying`) agar tidak tercatat dua kali.
- **Cursor `sync_pull` tidak melewati transaksi yang masih berjalan** (migrasi 202612010005 diedit di tempat karena belum pernah dideploy). `sync_changes.txid xid8 default pg_current_xact_id()` ditambahkan. Perubahan dibaca berurutan `(txid, sequence)` dan hanya yang txid-nya lebih tua dari `pg_snapshot_xmin(pg_current_snapshot())` (`sync_change_settled`). Cursor klien tetap bigint, yaitu sequence perubahan terakhir, dan txid-nya dicari ulang untuk melanjutkan. Cursor snapshot berhenti di perubahan settled terakhir (`sync_snapshot_cursor`). Helper `sync_changes_page(..., horizon, own)` menerima xmin palsu untuk pgTAP. Jaring pengaman di klien: baris `PENDING` yang sudah punya id server dan belum dikonfirmasi pull selama 10 menit memicu snapshot rekonsiliasi, paling sering sekali per jam (dicatat di memori engine).
- **Snapshot berhalaman.** `sync_pull(cursor_value, result_limit, snapshot_after uuid, snapshot_cursor bigint)` dipaging per `id` dan mengembalikan `snapshotAfter` serta `hasMore`. `nextCursor` halaman pertama dikirim balik sebagai `snapshot_cursor`, jadi nilainya tetap sama di semua halaman. Applier mengumpulkan id yang terlihat dan baru menghapus baris `SYNCED` yang usang serta menyimpan cursor setelah halaman terakhir. Snapshot yang terputus diulang dari awal.
