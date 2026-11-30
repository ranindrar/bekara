# Database Schema — Supabase PostgreSQL

## 1. Standar

Semua tabel domain memakai UUID PK, `created_at`, `updated_at`, `created_by`, dan `version`. Tabel finansial menggunakan soft-state/reversal, bukan hard delete. Semua tabel mengaktifkan RLS.

## 2. Tabel P0

| Tabel | Kolom domain utama | Constraint penting |
|---|---|---|
| `profiles` | id=auth.users.id, name, timezone | satu per auth user |
| `households` | name, currency, timezone, reporting_start_day, owner_id | currency IDR P0 |
| `household_members` | household_id, user_id, role, status | satu membership aktif/user |
| `household_invitations` | token_hash, email, expires_at, used_at | token sekali pakai |
| `member_period_settings` | member_id, start_day, salary_day, frequency | unique member |
| `financial_periods` | household_id, member_id nullable, type, start/end, status | rentang valid, unique scope/range |
| `wallets` | owner_id, household_id, type, opening_balance, is_shared, accepts_transfer, active | owner anggota household |
| `categories` | household_id, owner_id nullable, direction, scope, necessity_type | nama unik dalam scope aktif |
| `transaction_aggregates` | kind, owner_id, household_id, date, scope, privacy_mode, status, version | valid privacy combination |
| `ledger_entries` | aggregate_id, wallet_id, direction, amount, category_id, transfer_id nullable | amount > 0 |
| `transfers` | source_wallet_id, destination_wallet_id, amount, fee_aggregate_id, status | source != destination |
| `transaction_notes` | transaction_id, author_id, note | author anggota household |
| `audit_logs` | actor_id, action, entity, before/after, reason, request_id | append-only |
| `idempotency_records` | actor_id, operation, client_reference_id, payload_hash, response | unique actor/operation/reference |
| `sync_changes` | sequence bigint identity, household_id, entity, entity_id, operation | cursor monotonic |

## 3. Enum/check values

```text
member_role       OWNER, MEMBER
member_status     INVITED, ACTIVE, LEFT, REMOVED
wallet_type       BANK_ACCOUNT, CASH, E_WALLET, SAVING, CREDIT_CARD, PAYLATER, OTHER
transaction_kind  INCOME, EXPENSE, TRANSFER, ADJUSTMENT, REVERSAL, BILL_PAYMENT
direction         DEBIT, CREDIT
transaction_scope PRIVATE, HOUSEHOLD
privacy_mode      PRIVATE_FULL, PRIVATE_SUMMARY, HOUSEHOLD_VISIBLE
period_type       PERSONAL, HOUSEHOLD
period_status     OPEN, REVIEWED, LOCKED
aggregate_status  POSTED, REVERSED
period_type       PERSONAL, HOUSEHOLD
period_status     OPEN, REVIEWED, LOCKED
recurrence        WEEKLY, MONTHLY
```

## 3.1 Tabel Fase 2

| Tabel | Kolom domain utama | Constraint penting |
|---|---|---|
| `member_period_settings` | member_id, start_day | satu setting per member, day 1–31 |
| `financial_periods` | type, member_id, start/end, status, auto_lock_on, snapshots | unique scope/range; personal wajib member |
| `budgets` | period_id, category_id, scope, owner_id, amount | satu budget aktif per target/periode |
| `locked_funds` | wallet_id, owner_id, label, amount, active | soft lock tidak boleh melebihi saldo saat dibuat |
| `recurring_obligations` | frequency, due rule, estimate, wallet/category/scope | weekly atau monthly |
| `obligation_occurrences` | due_date, estimate/actual, status, transaction_id | satu occurrence per series/tanggal |
| `sync_changes` | sequence, household_id, entity/id, operation | cursor monotonic dan tombstone |

## 3.2 Tabel Fase 3

| Tabel | Kolom domain utama | Constraint penting |
|---|---|---|
| `credit_accounts` | wallet, primary holder, type, scope, provider/name, last four, limit, statement/due day, opening liability, status/version | PayLater wajib personal; account hanya CREDIT_CARD/PAYLATER |
| `billing_periods` | period start/end, due, principal, fee, paid, private/household outstanding, issued/status | due setelah cutoff; period unik per account |
| `credit_purchases` | ledger aggregate, owner/category, original/posted date, scope/privacy, principal, financing cost, tenor/refund | tenor 1–36; household wajib visible; reference idempotent |
| `installment_schedules` | bill/purchase, number, due, scope, principal/fee, paid/credited, status | total payment/credit tidak melewati schedule |
| `credit_payments` | account, ledger aggregate, cash wallet, payer, amount/date/reference | amount positif; reference unik per payer |
| `credit_payment_allocations` | payment, bill, installment, scope, principal/fee | allocation positif dan traceable |
| `notification_receipts` | user, event key, read/dismissed | unik per user/event |
| `import_batches` / `import_batch_rows` | actor, source hash, file/count/status, transaction/reference | 1–1000 row; source unik per actor |
| `transaction_attachments` | transaction, private object key, original name, MIME, size, actor, delete/version | maksimum 5 MB; allowed MIME; soft delete |

Drift schema v3 menyimpan cache `local_credit_accounts`, `local_credit_bills`, `local_credit_installments`, dan `local_credit_notifications`. Ledger server tetap sumber kebenaran; cache tidak boleh dipakai untuk menyelesaikan pembayaran offline.

## 4. Indeks minimum

- Ledger: `(wallet_id, created_at)`, `(aggregate_id)`, `(transfer_id)`.
- Transactions: `(household_id, transaction_date desc, id)`, `(owner_id, transaction_date desc)`.
- Period: `(household_id, type, start_date, end_date)`.
- Sync: `(household_id, sequence)`.
- Credit: account `(household_id, scope, status)`, bill/installment `(credit_account_id, due_date, status)`.
- Import/attachment: batch `(household_id, actor_id, created_at)`, active attachment `(transaction_id)`.
- Audit: `(household_id, entity_type, entity_id, created_at desc)`.
- Partial indexes untuk membership, wallet, dan category aktif.

## 5. RLS minimum

- User membaca profil sendiri dan profil anggota household seperlunya.
- User hanya membaca data household aktifnya.
- Wallet balance terlihat semua anggota aktif; detail privat dimasking melalui secure view/RPC.
- Direct insert/update ledger ditolak untuk role mobile.
- Ledger mutation hanya melalui function yang tervalidasi.
- Audit privat tidak boleh membocorkan before/after kepada pasangan.

## 6. Views/functions

`wallet_balances`, `transactions_visible`, `dashboard_balances`, `household_spending`, `personal_spending`, `sync_changes_for_user`; serta RPC yang didefinisikan pada API spec.

Credit wallet adalah liability ledger: purchase/fee melakukan debit sehingga saldo negatif, sedangkan payment/refund melakukan credit. `list_wallets` menyembunyikan credit wallet dari pilihan dompet kas. Bill dan installment adalah read model yang dapat direkonsiliasi terhadap ledger.

### 6.1 `sync_pull` (offline-first, migration `202612010005_sync_pull.sql`)

`sync_pull(cursor_value bigint default 0, result_limit integer default 200) returns jsonb`, hanya untuk `authenticated`:

- Respons: `{transactions: [{sequence, operation: UPSERT|TOMBSTONE, id, row}], wallets, categories, dashboard, nextCursor, hasMore, snapshot}`. `wallets`, `categories`, dan `dashboard` berbentuk sama dengan `list_wallets()`, `list_categories(null)`, dan `dashboard_summary()`.
- `row` (TxRow): `id, clientReferenceId (pemilik saja), kind, status, scope, privacy, ownerId, isOwner, transactionDate, amount (string), direction, description, walletId, walletName, counterpartWalletId, counterpartWalletName, counterpartName, categoryId, categoryName, reversalOfId, correctionOfId, updatedAt, version`. Masking mengikuti `list_transactions` versi `202612010003`.
- Cursor 0 = snapshot semua transaksi yang terlihat (`snapshot: true`, `nextCursor` = sequence terakhir household). Cursor > 0 = halaman `sync_changes` entity `TRANSACTION`; perubahan yang tidak bisa dibaca pemanggil dikirim sebagai `TOMBSTONE`.
- Perubahan `wallets.name`, `categories.name`, dan `profiles.display_name` mencatat ulang `sync_changes` untuk transaksi terkait, supaya nama di HP ikut berubah.
- Kunci periode dihapus di `202612010004_remove_period_lock.sql`: trigger `transaction_period_guard` dan `assert_period_open()` tidak ada lagi; `lock_period`/`review_period` memberi `FEATURE_REMOVED`.

### 6.2 Salinan lokal Drift (schema v5)

- `local_transactions`: satu baris per transaksi server (TxRow) atau perubahan dari HP yang belum dikonfirmasi. `local_id` = id server atau `client_reference_id`; `server_id` unik; `sync_state` `SYNCED`/`PENDING`/`FAILED`; `error_message`; indeks pada tanggal, kategori, dan dompet.
- `local_wallets` (`id`, `payload_json`, `sort_index`), `local_categories` (`id`, `payload_json`), `local_dashboard` (`key = 'current'`, `payload_json`, `synced_at`).
- `pending_mutations` ditambah `owner_user_id` (default `''` untuk antrean app 0.1.0, diadopsi saat login berikutnya) dan `local_transaction_id`.
- `sync_cursors` menyimpan cursor `sync_pull` dan `last_success_at` per household; upgrade ke v5 mengosongkannya sehingga sinkron pertama berupa snapshot.

## 7. Migration order

1. Extensions, enums, helper timestamp/version.
2. Profile dan household.
3. Membership dan invitation.
4. Period settings dan periods.
5. Wallet dan category.
6. Aggregate, ledger, transfer, notes.
7. Idempotency, audit, sync change.
8. Functions dan views.
9. RLS policies.
10. Seed kategori dan integration tests.

## 8. Keputusan lanjutan

- Liability menggunakan wallet khusus yang terikat satu-ke-satu dengan `credit_accounts`; pembuatan wallet kredit generik ditolak.
- Kebijakan transaksi privat pada shared wallet saat personal/household period berbeda status lock.
- Apakah nominal IDR tetap `numeric(19,2)` atau menjadi integer rupiah.
- Retensi audit dan tombstone.
- Batas tepat dua anggota ditegakkan di function atau hanya UI.
