# Ubah Transaksi Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A recorded Pemasukan/Pengeluaran can be edited (nominal, tanggal, kategori, dompet, keterangan; reason optional) or deleted from a tap menu. The work extends the existing reversal + replacement flow.

**Architecture:**
- One new migration redefines `correct_transaction`:
  - the reversal sits on the original date and the replacement on the new date;
  - the owner is kept;
  - wallet and category are validated;
  - attachments are re-pointed;
  - `BILL_PAYMENT` is refused.
- The app's `LocalFinanceWriter` gets `recordEdit`/`recordDelete` in place of `recordCorrection`.
- The finance page gets an action sheet and reuses the Catat form in edit mode.
- Folding and the pending balance already handle replacement rows.

**Tech Stack:** Flutter, Riverpod 2, Drift, Supabase plpgsql, pgTAP (`npx supabase test db`).

**Spec:** `docs/superpowers/specs/2026-12-01-ubah-transaksi-design.md`

## Global Constraints
- Branch `feat/edit-transaction`; commit per task. No push, no production deploy without the product owner's approval.
- Working copies are CRLF: use the Edit tool (Read first) or scripts that normalize `\r\n`.
- Tools:
  - Flutter: `/c/Development/flutter/bin/flutter.bat`
  - Supabase CLI: `npx supabase` (Docker must be running; `npx supabase db reset` applies migrations locally).
- App 0.1.0 payloads (`transactionId, correctedAmount, reason, description, correctionDate, clientReferenceId, walletId:'', categoryId:''`) must keep working.
- The new app always sends **both** `transactionDate` and `correctionDate` (same value). Order of deployment is migration first, then APK. An empty reason only works after the migration.
- UI copy (verbatim):
  - Titles: sheet "Ubah transaksi", button "Simpan perubahan".
  - Snackbars: "Perubahan disimpan.", "Transaksi dihapus."
  - Menu items: "Ubah", "Lampiran", "Lihat riwayat", "Hapus transaksi".
  - Confirmation dialog: "Hapus transaksi?" with buttons "Batal"/"Hapus".
  - Reason field: "Alasan (opsional)".
  - Hint: "Nilai lama tetap tersimpan di riwayat."

## Review Focus
1. **Moving the date into another month:** the row shows under the new date and period, and the old month's total drops (pgTAP ledger sum by date + Flutter folding test, Task 1/2).
2. **Changing the wallet while offline:** before sync, the old wallet gets the money back and the new one is charged (`pendingBalanceDelta` test, Task 2).
3. **Partner edits the owner's HOUSEHOLD transaction:** the owner stays, and the partner cannot move it to the partner's private wallet. In the UI, the wallet field is locked for non-owners (pgTAP + widget test, Tasks 1/3).
4. **Editing an old transaction whose wallet/category was later deactivated:** succeeds when those fields are unchanged (pgTAP, Task 1).
5. **Retrying the same edit (offline queue resend):** idempotent and no double reversal (pgTAP, Task 1).

---

### Task 1: Server — `correct_transaction` v2

**Files:**
- Create: `supabase/migrations/202612010007_edit_transaction.sql`
- Test: `supabase/tests/edit_transaction.sql` (style of `supabase/tests/privacy_transfer.sql`: own uuids `70000000-…`, `begin … rollback`)

**Interfaces:**
- Produces: `public.correct_transaction(payload jsonb) returns jsonb`. The signature, grants and result `{reversalId, replacementId, originalPeriodLocked}` are unchanged.
- Payload keys:
  - `transactionId`, `clientReferenceId`;
  - `correctedAmount` (0 = delete);
  - `transactionDate?`, `correctionDate?`;
  - `walletId?`, `categoryId?`, `description?`, `reason?`.

**Behavior to implement** (base: current body in `supabase/migrations/202608060006_phase2_enum_hardening.sql:51-102`):
- **Validation**
  - `reason` is optional (`nullif(btrim(..),'')`). Only `corrected < 0` is a `VALIDATION_ERROR`.
  - Kind must be `INCOME`/`EXPENSE`; anything else is `VALIDATION_ERROR`.
- **Dates**
  - Replacement date = `coalesce(transactionDate, correctionDate, original.transaction_date)`.
  - Reversal date = `original.transaction_date` always.
- **Rows written**
  - Reversal: `owner_id = original.owner_id`, `created_by = actor`, `description = reason` (may be null).
  - Replacement: `owner_id = original.owner_id`, `created_by = actor`.
- **Wallet**
  - When `walletId` is given and differs from `original_entry.wallet_id`, it must be in the household, `active`, not `CREDIT_CARD`/`PAYLATER`, and `owner_id = original.owner_id or is_shared`.
  - Otherwise raise `NOT_FOUND: wallet` / `WALLET_INACTIVE` / `CREDIT_ACCOUNT_REQUIRED` / `FORBIDDEN: wallet`, the same codes as `post_transaction` in `202608080004_phase3_finance_hardening.sql`.
- **Category**
  - When `categoryId` differs, it must be in the household, `active`, `direction = original.kind::text`, and match `(original.scope = 'PRIVATE' or scope = 'HOUSEHOLD') and (scope = 'HOUSEHOLD' or owner_id = original.owner_id)`.
  - Otherwise raise `VALIDATION_ERROR: category`.
  - Unchanged ids skip these checks.
- **Attachments:** when a replacement is created, `update transaction_attachments set transaction_id = replacement.id, version = version + 1 where transaction_id = original.id and deleted_at is null`.
- **Audit log:** `before_value = jsonb_build_object('amount', original_entry.amount, 'transactionDate', original.transaction_date, 'walletId', original_entry.wallet_id, 'categoryId', original_entry.category_id, 'description', original.description)`, `reason` = reason (nullable).
- Keep idempotency, the `for update` lock, the access rule, `ensure_financial_period`, and the revoke/grant lines.

- [ ] **Step 1: Write failing pgTAP tests**
  - Setup: household with owner A, partner B, stranger C in another household.
  - Wallets: A-private, A-second, B-private, shared, plus one inactive A wallet and one wallet in the other household.
  - Transactions: one EXPENSE by A (HOUSEHOLD, 100, date `2026-11-30`, with one attachment row inserted directly) and one PRIVATE expense by A.
  - Tests (`is`/`throws_ok`):
    - `edit amount+date: replacement amount 80 on 2026-12-02`;
    - `reversal stays on 2026-11-30`;
    - `ledger sum for 2026-11-30 is 0 and for 2026-12-02 is 80`;
    - `wallet move: A-private balance restored, A-second debited 80`;
    - `category change applied`;
    - `empty reason accepted, reversal description is null`;
    - `audit before_value has old amount`;
    - `replacement owner_id stays A when B edits`;
    - `B cannot move to B-private` (`FORBIDDEN: wallet`);
    - `B cannot edit A's PRIVATE transaction` (`FORBIDDEN`);
    - `foreign wallet` (`NOT_FOUND: wallet`);
    - `inactive wallet when changed` (`WALLET_INACTIVE`);
    - `unchanged inactive wallet still editable`;
    - `income category on expense` (`VALIDATION_ERROR: category`);
    - `attachment re-pointed to replacement`;
    - `delete (0): no replacement, original REVERSED, attachment stays`;
    - `BILL_PAYMENT refused` (insert a BILL_PAYMENT aggregate + entry directly);
    - `same clientReferenceId twice returns same result, one reversal`;
    - `legacy payload with only correctionDate still works`.

- [ ] **Step 2: Run** `npx supabase test db` (from repo root). Expected: `edit_transaction.sql` fails, since the migration does not exist yet.

- [ ] **Step 3: Write the migration** as specified above.

- [ ] **Step 4: Apply and run.** Run `npx supabase db reset`, then `npx supabase test db`. Expected: all files pass, including the existing `sync_pull.sql` and `period_unlock.sql`, which call `correct_transaction`. If an older test relied on the replacement owner being the actor, or on a required reason, update that test to the new rule.

- [ ] **Step 5: Commit** `feat(db): edit transactions via correct_transaction v2`.

---

### Task 2: Local writer — `recordEdit` / `recordDelete`

**Files:**
- Modify: `lib/features/finance/data/local_finance_writer.dart:146-215` (replace `recordCorrection`)
- Modify: `test/features/finance/local_finance_writer_test.dart` (the `recordCorrection` tests at ~200-330)
- Modify: `test/core/sync_engine_test.dart:330`
- Test: `test/features/finance/transaction_folding_test.dart`. Add to it if it exists, otherwise create it next to the other finance domain tests.

**Interfaces:**
- Produces:
  ```dart
  Future<void> recordEdit({
    required String serverTransactionId,
    required String amount,          // > 0, any user format
    required DateTime transactionDate,
    required String walletId,
    required String categoryId,
    required String description,
    String reason = '',
  });
  Future<void> recordDelete({required String serverTransactionId, String reason = ''});
  ```
- Both throw `StateError(LocalFinanceWriter.waitForSync)` for an unconfirmed original (existing `_confirmedOriginal`).
- Both throw `StateError('Transaksi ini tidak bisa diubah')` when `!original.isOwner && original.scope != 'HOUSEHOLD'` or when the kind is not `INCOME`/`EXPENSE`.

**Behavior:**
- **`recordEdit`**
  - The amount goes through `FinanceValidation.normalizeAmount(amount)` (no zero).
  - The reason is trimmed; when given, it must be at least 3 chars (`FinanceValidation.requiredText(..., minLength: 3)`), and empty is allowed.
  - The local replacement row copies the original with:
    - new `amount`, `transactionDate`, `walletId`, `categoryId`;
    - `walletName`/`categoryName` read from `db.localWallets`/`db.localCategories` `payloadJson['name']` for the new ids (keep the old name when the id is unchanged or not found);
    - `description` (empty means the old one);
    - `isOwner: original.isOwner`, `ownerUserId: _owner()`;
    - `correctionOfId: serverTransactionId`, `syncState: 'PENDING'`.
  - Queue payload: `transactionId, correctedAmount, reason, description, transactionDate, correctionDate` (both `_day(transactionDate)`), `clientReferenceId, walletId, categoryId`.
- **`recordDelete`**
  - Uses the existing `_reversalMarker(reference, owner, original, reasonOrNull)`.
  - Payload: `correctedAmount: '0'`, `transactionDate` and `correctionDate` = `_day(original.transactionDate)`, `walletId: ''`, `categoryId: ''`, `description: ''`.

- [ ] **Step 1: Write failing tests** in `local_finance_writer_test.dart`, rewriting the old correction tests:
  - `edit of PENDING row throws waitForSync`.
  - `edit writes replacement with new values`: amount `'45.000'` → `'45000.00'` (match the stored format used by existing tests), date, walletId/walletName, categoryId/categoryName, `correctionOfId == 's1'`, original still `SYNCED`.
  - `edit payload carries transactionDate and correctionDate`: decode the queue `payloadJson`.
  - `edit with empty reason queues reason ''`.
  - `edit with 2-char reason throws`.
  - `edit of partner's HOUSEHOLD row keeps isOwner false`.
  - `delete queues correctedAmount 0 on original date`.
  - `editing a TRANSFER or BILL_PAYMENT throws`.
- [ ] **Step 2: Add folding tests:**
  - `pendingBalanceDelta moves money between wallets on edit`: synced original 50000 on wallet `w1`, pending replacement 45000 on `w2` gives `{w1: +50000, w2: -45000}`.
  - `foldForDisplay places edited row on its new date`.
- [ ] **Step 3: Run** `/c/Development/flutter/bin/flutter.bat test test/features/finance/local_finance_writer_test.dart test/features/finance/transaction_folding_test.dart`. Expected: FAIL (methods missing). Folding tests may already pass, which is fine; they pin the behavior.
- [ ] **Step 4: Implement** `recordEdit`/`recordDelete` and remove `recordCorrection`. Update `test/core/sync_engine_test.dart:330` to `recordEdit` (or `recordDelete` if it tests a cancel). `finance_home_page.dart` will not compile until Task 3, so make the old `_correctTransaction` call `recordEdit` with the row's own wallet, category and date as a stopgap.
- [ ] **Step 5: Run** `flutter.bat analyze` and the two test files plus `test/core/sync_engine_test.dart`. Expected: clean and PASS.
- [ ] **Step 6: Commit** `feat(finance): recordEdit and recordDelete in local writer`.

---

### Task 3: UI — action sheet, edit form, delete

**Files:**
- Create: `lib/features/finance/presentation/transaction_actions_sheet.dart`
- Modify: `lib/features/finance/presentation/finance_home_page.dart`
  - `_showTransactionDialog` (~755-1330) gains `LocalTransaction? edit`;
  - `_onTransactionTap` (~1336);
  - remove `_correctTransaction` (~1376-1460);
  - long-press callbacks at ~307 and ~510.
- Modify: `test/features/finance/transactions_tab_local_test.dart` (~283-360)
- Modify: `docs/implementation-status.md` (append a section "Ubah transaksi") and `docs/fitur-bekara.md` (replace the description of Koreksi with Ubah/Hapus)

**Interfaces:**
- Consumes: `recordEdit`, `recordDelete` (Task 2).
- Produces:
  ```dart
  enum TransactionAction { edit, attachments, history, delete }
  bool canEditTransaction(DisplayTransaction item); // POSTED, INCOME/EXPENSE, isOwner || scope=='HOUSEHOLD', not cancelled, no failedChange
  Future<TransactionAction?> showTransactionActionsSheet(BuildContext context, DisplayTransaction item);
  Future<String?> confirmDeleteTransaction(BuildContext context); // null = cancelled, '' or reason = confirmed
  ```

**Behavior:**
- **Tap order in `_onTransactionTap`**
  1. A failed row keeps the existing flow.
  2. If `canEditTransaction(item)` is true:
     - when `serverId == null || syncState != 'SYNCED'`, show the snack `waitForSync`;
     - otherwise open the action sheet. Items: Ubah, Lampiran, Lihat riwayat (only when `item.state == DisplayState.corrected`), Hapus transaksi (destructive colour).
  3. Otherwise keep today's behavior (history for non-normal rows, else attachments).
- **Long-press** on an editable row goes straight to Ubah.
- **Edit form**: `_showTransactionDialog(wallets, edit: row)`.
  - Prefill amount, description, date, wallet, category from `row`.
  - Title "Ubah transaksi", button "Simpan perubahan".
  - Hide the kind segmented control and the scope choice. Kind and scope come from `row`, and categories are filtered with `row.kind`/`row.scope`.
  - Hide description-hint suggestions.
  - Add a `TextField` "Alasan (opsional)" and the `HintBox` "Nilai lama tetap tersimpan di riwayat."
  - Wallet: when `row.isOwner`, the dropdown uses the usual `transactionWallets`. When the original wallet is not in that list (e.g. now inactive), add it as an extra item so the prefill shows. When `!row.isOwner`, show the wallet as a read-only `ListTile`/disabled field with `row.walletName`.
  - Same for a category that is not in the filtered list: add it so the prefill shows.
  - On save, call `writer.recordEdit(...)`, then `_afterLocalWrite('Perubahan disimpan.')`. Do not record a description hint.
- **Delete:** `confirmDeleteTransaction` shows an AlertDialog "Hapus transaksi?" with a "Alasan (opsional)" field and the buttons Batal/Hapus. On confirm, call `writer.recordDelete(serverTransactionId: serverId, reason: reason)` and snack "Transaksi dihapus."

- [ ] **Step 1: Write failing widget tests** in `transactions_tab_local_test.dart`, replacing the three correction tests and using the existing `seedLocal`/`testRow`/`pumpLocalHome` helpers.
  - `tap on a pending row asks to wait`: shows "Tunggu sampai transaksi terkirim", no "Ubah transaksi".
  - `tap opens actions; Ubah saves amount and date`:
    1. Tap 'Bensin' (date 2026-11-26), then tap 'Ubah'.
    2. Expect the field with '50000'.
    3. Enter '45000', change the date via the date tile/picker to 25, and tap 'Simpan perubahan'.
    4. Expect 'Dikoreksi' and 'Belum terkirim', and the queue payload contains `"transactionDate":"2026-11-25"` and `"reason":""`.
  - `edit form hides kind and scope choices`: no 'Pemasukan' segment and no 'Pribadi' choice in the sheet.
  - `partner's household row: wallet is read-only` (testRow with `isOwner: false, scope: 'HOUSEHOLD'`).
  - `Hapus transaksi asks then deletes`: confirm 'Hapus' → snack 'Transaksi dihapus.', and the row shows as cancelled (struck through, the existing cancelled rendering).
  - `transfer row has no Ubah`: tap shows no 'Ubah' text.
  - `corrected row offers Lihat riwayat`.
- [ ] **Step 2: Run** `flutter.bat test test/features/finance/transactions_tab_local_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the sheet file, the dialog `edit` mode, the tap/long-press wiring, and the removal of `_correctTransaction` and its old copy ("Koreksi transaksi", "Simpan koreksi", "reversal dan pengganti").
- [ ] **Step 4: Run** `flutter.bat analyze`, then `flutter.bat test`. Expected: analyze clean, all tests pass (was 491 + new). Then `npx supabase test db`, which should still be all green.
- [ ] **Step 5: Update docs** (`implementation-status.md` section; `fitur-bekara.md` Koreksi → Ubah/Hapus; note that migration `202612010007` must be deployed before the APK).
- [ ] **Step 6: Commit** `feat(finance): edit and delete transactions from the list`.
