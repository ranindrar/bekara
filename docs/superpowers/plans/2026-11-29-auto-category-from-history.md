# Kategori Otomatis dari Riwayat — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Saat mengetik keterangan transaksi, tampilkan satu chip saran (kategori · dompet · cakupan) dari riwayat pengguna sendiri, berjalan offline; import CSV memberi kategori per baris dari riwayat yang sama.

**Architecture:** Logika murni (normalisasi, peringkat, validasi) di `lib/features/finance/domain/description_hints.dart`. Tabel Drift baru `LocalDescriptionHints` (schema v4) diisi saat transaksi disimpan dan di-*seed* paling sering sekali sehari dari RPC server baru `my_description_hints` yang hanya mengembalikan transaksi milik pemanggil. Form dan import hanya membaca dari tabel lokal.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Riverpod, Drift (build_runner), Supabase PostgreSQL + pgTAP.

**Spec:** `docs/superpowers/specs/2026-11-29-auto-category-from-history-design.md`

## Global Constraints

- Hanya riwayat **milik pengguna sendiri**; tidak pernah transaksi pasangan.
- Hanya transaksi `INCOME`/`EXPENSE`; transfer dan pembayaran kredit tidak menghasilkan maupun menerima saran.
- Saran **tidak pernah diterapkan tanpa ketukan** pengguna (form). Import: kategori per baris terlihat dan bisa diubah sebelum Commit.
- Saran minimal 3 huruf (setelah normalisasi).
- Riwayat seed: 12 bulan terakhir; seed paling sering sekali per 24 jam **per pengguna**.
- Hint `useCount == 1` dengan `lastUsedAt` lebih dari 365 hari lalu diabaikan.
- Jangan pernah mencatat isi keterangan transaksi di log (`AppLogger`).
- Kegagalan saran/hint (DB, jaringan) tidak boleh menggagalkan atau memperlambat penyimpanan transaksi.
- Migration hanya dijalankan di Supabase **lokal**. Deploy ke production adalah langkah terpisah yang membutuhkan persetujuan pengguna (di luar rencana ini).
- Perintah: Flutter `C:\Development\flutter\bin\flutter.bat`, Dart `C:\Development\flutter\bin\dart.bat`, Supabase `npx supabase` (butuh Docker Desktop untuk `db reset`/`test db`).
- Branch `feat/auto-category` di worktree `D:\Project\Bekara-auto-category`, dibangun di atas `feat/warm-theme`.

## Review Focus

1. **Ganti akun di HP yang sama** — akun baru harus langsung di-seed hari itu juga, bukan menunggu 24 jam karena akun sebelumnya sudah seed. → Task 4, test `seed runs for a second user on the same day`.
2. **Keterangan hanya angka/tanda baca** ("12345", "-", "") — tidak disimpan sebagai hint dan tidak memunculkan saran. → Task 1 `normalize strips digits and punctuation`, Task 2 `record ignores descriptions without letters`.
3. **Hint menunjuk kategori yang diarsip, kategori pribadi di cakupan household, atau dompet pasangan/tersembunyi** — kategori tidak disarankan; dompet dihilangkan dari saran. → Task 1 tes validasi.
4. **Offline saat seed** — form tetap jalan, timestamp seed tidak ditulis sehingga dicoba lagi nanti. → Task 4 `fetch failure leaves seed due`.
5. **Penyimpanan hint gagal setelah transaksi berhasil** — sheet tetap tertutup sebagai sukses. → Task 5 `hint store failure does not fail the save`.

---

## File Structure

| File | Tanggung jawab |
|---|---|
| Create `lib/features/finance/domain/description_hints.dart` | `DescriptionHint`, `HintSuggestion`, normalisasi, peringkat, saran form, kategori import |
| Modify `lib/core/database/app_database.dart` (+ regen `app_database.g.dart`) | Tabel `LocalDescriptionHints`, schema v4 |
| Create `lib/features/finance/data/description_hint_store.dart` | Baca/tulis hint di Drift, seeder harian, provider |
| Create `supabase/migrations/202611290001_description_hints.sql` | RPC `my_description_hints` |
| Create `supabase/tests/description_hints.sql` | pgTAP untuk RPC |
| Modify `lib/features/finance/data/finance_service.dart` | `descriptionHints()` |
| Create `lib/features/finance/presentation/hint_suggestion_chip.dart` | Widget chip |
| Modify `lib/features/finance/presentation/finance_home_page.dart` | Pasang chip di sheet "Catat transaksi", catat hint saat simpan, picu seed |
| Modify `lib/features/importer/data/import_service.dart` | Kategori per baris |
| Modify `lib/features/credit/presentation/credit_page.dart` (`_showImport`) | Preview kategori per baris, catat hint setelah commit |
| Modify `docs/implementation-status.md` | Status fitur |

---

### Task 1: Logika saran (domain murni)

**Files:**
- Create: `lib/features/finance/domain/description_hints.dart`
- Test: `test/description_hints_test.dart`

**Interfaces:**
- Consumes: `TransactionSelection.categories(categories, kind, scope)` dan `TransactionSelection.transactionWallets(wallets, userId)` dari `lib/features/finance/domain/transaction_selection.dart`; `CsvImportRow` (`rowNumber`, `kind`, `description`) dari `lib/features/importer/domain/csv_import_parser.dart`.
- Produces:
  ```dart
  class DescriptionHint {
    const DescriptionHint({required this.kind, required this.descriptionKey,
      required this.categoryId, required this.walletId, required this.scope,
      required this.privacyMode, required this.useCount, required this.lastUsedAt});
    final String kind, descriptionKey, categoryId, walletId, scope, privacyMode;
    final int useCount;
    final DateTime lastUsedAt;
  }
  class HintSuggestion {
    const HintSuggestion({required this.categoryId, required this.categoryName,
      required this.walletId, required this.walletName, required this.scope,
      required this.privacyMode});
    final String categoryId, categoryName, scope, privacyMode;
    final String? walletId, walletName; // null = dompet tidak disarankan
  }
  abstract final class DescriptionHints {
    static const minLetters = 3;
    static String normalize(String text);
    static List<DescriptionHint> rank(Iterable<DescriptionHint> hints, String text,
      {required String kind, required DateTime now});
    static HintSuggestion? suggest({required Iterable<DescriptionHint> hints,
      required String text, required String kind,
      required List<Map<String, dynamic>> categories,
      required List<Map<String, dynamic>> wallets,
      required String userId, required DateTime now});
    static Map<int, String> importCategories({required List<CsvImportRow> rows,
      required Iterable<DescriptionHint> hints,
      required List<Map<String, dynamic>> categories,
      required String scope, required DateTime now}); // rowNumber -> categoryId, hanya yang cocok
  }
  ```

- [ ] **Step 1: Write the failing tests** in `test/description_hints_test.dart`:

```dart
DescriptionHint hint(String key, {String kind = 'EXPENSE', String category = 'c-rumah',
    String wallet = 'w-bca', String scope = 'HOUSEHOLD', String privacy = 'HOUSEHOLD_VISIBLE',
    int count = 1, DateTime? last}) => DescriptionHint(kind: kind, descriptionKey: key,
    categoryId: category, walletId: wallet, scope: scope, privacyMode: privacy,
    useCount: count, lastUsedAt: last ?? DateTime(2026, 11, 1));
final now = DateTime(2026, 11, 29);
final categories = [
  {'id': 'c-rumah', 'name': 'Belanja Rumah', 'direction': 'EXPENSE', 'scope': 'HOUSEHOLD', 'active': true},
  {'id': 'c-skin', 'name': 'Perawatan', 'direction': 'EXPENSE', 'scope': 'PRIVATE', 'active': true},
  {'id': 'c-old', 'name': 'Lama', 'direction': 'EXPENSE', 'scope': 'HOUSEHOLD', 'active': false},
  {'id': 'c-gaji', 'name': 'Gaji', 'direction': 'INCOME', 'scope': 'HOUSEHOLD', 'active': true},
];
final wallets = [
  {'id': 'w-bca', 'name': 'BCA', 'ownerId': 'me', 'isShared': false, 'active': true},
  {'id': 'w-istri', 'name': 'Dana Istri', 'ownerId': 'partner', 'isShared': false, 'active': true},
];
```

Tests (name → assertion):
- `normalize strips digits and punctuation` — `normalize('Indomaret 12/11 Susu!')` == `'indomaret susu'`; `normalize('  GO-JEK  ')` == `'go jek'`; `normalize('12345')` == `''`; `normalize('-')` == `''`.
- `rank orders exact, then prefix, then first word, then useCount, then recency` — hints `indomaret susu`(count 1), `indomaret`(count 1), `indomaret point`(count 5), `alfamart`; `rank(hints, 'indomaret', kind: 'EXPENSE', now: now).map(key)` == `['indomaret', 'indomaret point', 'indomaret susu']` (exact first; `alfamart` excluded).
- `rank matches when typed text extends the stored key` — hint `indomaret`; `rank(…, 'indomaret 12/11 susu', …)` returns it (import case).
- `rank filters by kind` — EXPENSE hint `gaji`, `rank(…, 'gaji', kind: 'INCOME', …)` is empty.
- `rank drops single-use hints older than 365 days` — `hint('indomaret', last: DateTime(2025, 11, 1))` excluded; same with `count: 2` included.
- `suggest needs three letters` — `suggest(text: 'in', …)` is null; `'ind'` returns suggestion.
- `suggest returns category, wallet and household privacy` — hint `indomaret` → `categoryName == 'Belanja Rumah'`, `walletName == 'BCA'`, `scope == 'HOUSEHOLD'`, `privacyMode == 'HOUSEHOLD_VISIBLE'`.
- `suggest skips archived or scope-mismatched categories and falls through` — ranked first hint uses `c-old`, second uses `c-rumah` → suggestion `categoryId == 'c-rumah'`; a lone hint with `c-skin` + scope `HOUSEHOLD` → null.
- `suggest omits a wallet the user may not use` — hint wallet `w-istri` → `walletId == null`, category still suggested.
- `suggest keeps private privacy mode` — scope `PRIVATE`, privacy `PRIVATE_SUMMARY`, category `c-skin` → `privacyMode == 'PRIVATE_SUMMARY'`; invalid privacy `'X'` → `'PRIVATE_FULL'`.
- `importCategories assigns only matching rows within batch scope` — rows `#1 'INDOMARET 0112 JKT'` EXPENSE, `#2 'Transfer masuk'` INCOME, `#3 'Netflix'` EXPENSE; hints `indomaret`(HOUSEHOLD, c-rumah), `netflix`(PRIVATE, c-skin); scope `HOUSEHOLD` → `{1: 'c-rumah'}`.

- [ ] **Step 2: Run test to verify it fails**

Run: `C:\Development\flutter\bin\flutter.bat test test/description_hints_test.dart`
Expected: FAIL — `description_hints.dart` not found.

- [ ] **Step 3: Implement `lib/features/finance/domain/description_hints.dart`**

`normalize`: lowercase, replace every run of characters that are not a Unicode letter (`RegExp(r'[^\p{L}]+', unicode: true)`) with one space, trim. Matching in `rank` (both sides normalized; candidate only if `hint.kind == kind` and not stale):

```
score 3: key == typed
score 2: key.startsWith(typed) || typed.startsWith(key)
score 1: first word of key == first word of typed
sort: score desc, useCount desc, lastUsedAt desc
```

`suggest`: null if `normalize(text)` has fewer than `minLetters` letters. Walk `rank` results; first hint whose `categoryId` is in `TransactionSelection.categories(categories, kind, hint.scope)` wins. Wallet kept only if in `TransactionSelection.transactionWallets(wallets, userId)`. Privacy: `HOUSEHOLD` → `'HOUSEHOLD_VISIBLE'`; `PRIVATE` → hint value if `PRIVATE_FULL`/`PRIVATE_SUMMARY`, else `'PRIVATE_FULL'`.
`importCategories`: per row, `rank` with `kind: row.kind`, keep only hints with `scope == scope`, first whose category is in `TransactionSelection.categories(categories, row.kind, scope)`.

- [ ] **Step 4: Run test to verify it passes** — same command, Expected: all PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/finance/domain/description_hints.dart test/description_hints_test.dart
git commit -m "feat(finance): description hint matching and suggestion rules"
```

---

### Task 2: Tabel Drift v4 dan penyimpanan hint

**Files:**
- Modify: `lib/core/database/app_database.dart` (tabel baru, `@DriftDatabase(tables: …)`, `schemaVersion => 4`, `if (from < 4) await migrator.createTable(localDescriptionHints);`)
- Regenerate: `lib/core/database/app_database.g.dart`
- Create: `lib/features/finance/data/description_hint_store.dart`
- Test: `test/description_hint_store_test.dart`

**Interfaces:**
- Consumes: `DescriptionHint`, `DescriptionHints.normalize` (Task 1); `appDatabaseProvider` (`lib/core/providers/core_providers.dart`).
- Produces:
  ```dart
  // app_database.dart
  class LocalDescriptionHints extends Table {
    TextColumn get ownerId => text()();
    TextColumn get kind => text()();
    TextColumn get descriptionKey => text()();
    TextColumn get categoryId => text()();
    TextColumn get walletId => text()();
    TextColumn get scope => text()();
    TextColumn get privacyMode => text()();
    IntColumn get useCount => integer().withDefault(const Constant(1))();
    DateTimeColumn get lastUsedAt => dateTime()();
    @override
    Set<Column<Object>> get primaryKey =>
        {ownerId, kind, descriptionKey, categoryId, walletId, scope};
  }
  // description_hint_store.dart
  class DescriptionHintStore {
    DescriptionHintStore(this.database);
    final AppDatabase database;
    Future<void> record({required String ownerId, required String kind,
      required String description, required String categoryId,
      required String walletId, required String scope,
      required String privacyMode, required DateTime at});
    Future<void> mergeSeed(String ownerId, List<Map<String, dynamic>> rows);
    Future<List<DescriptionHint>> forOwner(String ownerId);
  }
  final descriptionHintStoreProvider = Provider<DescriptionHintStore>(
    (ref) => DescriptionHintStore(ref.watch(appDatabaseProvider)));
  ```
  Seed row shape (dari Task 3): `{'description': String, 'kind': String, 'categoryId': String, 'walletId': String, 'scope': String, 'privacy': String, 'useCount': int, 'lastUsed': 'yyyy-MM-dd'}`.

- [ ] **Step 1: Write the failing tests** (`AppDatabase(NativeDatabase.memory())`, seperti `test/backup_service_test.dart`):
- `record inserts then increments the same combination` — record `'Indomaret 12/11'` twice → one hint, key `'indomaret'`, `useCount == 2`, `lastUsedAt` == second `at`.
- `record ignores descriptions without letters and transfers` — `description: '12345'` and `kind: 'TRANSFER'` → `forOwner` empty.
- `forOwner returns only that owner's hints` — record for `'a'` and `'b'` → `forOwner('a')` has 1 row.
- `mergeSeed keeps the larger count and later date` — local `useCount 3, at 2026-11-20`; seed same combo `useCount 2, lastUsed '2026-11-25'` → `useCount 3`, `lastUsedAt == DateTime(2026, 11, 25)`.
- `mergeSeed sums raw descriptions that normalize to one key` — seed `'Indomaret 01'`(2) + `'INDOMARET'`(3) → one hint `useCount 5`.
- `clearUserScopedData removes hints` — record, `database.clearUserScopedData()`, `forOwner` empty.
- `schema version is 4` — `database.schemaVersion == 4`.

- [ ] **Step 2: Run test to verify it fails** — `flutter.bat test test/description_hint_store_test.dart`, Expected: FAIL (store/table not defined).

- [ ] **Step 3: Add table + migration in `app_database.dart`, run codegen**

Run: `C:\Development\flutter\bin\dart.bat run build_runner build --delete-conflicting-outputs`
Expected: `app_database.g.dart` regenerated, no errors.

- [ ] **Step 4: Implement `DescriptionHintStore`**

`record`: return early if `kind` not INCOME/EXPENSE or `normalize(description)` empty; read existing row by PK, insert or update (`useCount + 1`, `lastUsedAt = at`) inside `database.transaction`. `mergeSeed`: normalize, group rows by PK summing `useCount` and taking max `lastUsed`, then upsert `useCount = max(existing, seeded)`, `lastUsedAt = max(existing, seeded)`; skip empty keys and non INCOME/EXPENSE kinds.

- [ ] **Step 5: Run tests** — same command plus `flutter.bat test test/backup_service_test.dart test/core/local_data_owner_test.dart`. Expected: all PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/core/database/ lib/features/finance/data/description_hint_store.dart test/description_hint_store_test.dart
git commit -m "feat(local): store description hints in drift schema v4"
```

---

### Task 3: RPC server `my_description_hints`

**Files:**
- Create: `supabase/migrations/202611290001_description_hints.sql`
- Create: `supabase/tests/description_hints.sql`
- Modify: `lib/features/finance/data/finance_service.dart` (tambah `descriptionHints()`)

**Interfaces:**
- Produces: `public.my_description_hints(since_date date default (current_date - 365)) returns jsonb` — array objek camelCase seperti bentuk seed di Task 2. `FinanceService.descriptionHints() => _list('my_description_hints');` returning `Future<List<Map<String, dynamic>>>`.

- [ ] **Step 1: Write pgTAP test `supabase/tests/description_hints.sql`** mengikuti pola `supabase/tests/wallet_visibility.sql` (dua user, satu household, `set_config('request.jwt.claim.sub', …)`, posting lewat `public.post_transaction`). Assertions:
  - `anon` tidak punya EXECUTE; `authenticated` punya EXECUTE.
  - Pemilik memposting dua EXPENSE "Indomaret" (kategori, dompet, cakupan sama) → satu baris dengan `useCount = 2`.
  - Pasangan memposting EXPENSE HOUSEHOLD "Indomaret" → tidak muncul di hasil pemilik; hasil pasangan hanya berisi transaksinya sendiri.
  - Transaksi pemilik yang di-reverse (`public.reverse_transaction`) tidak muncul.
  - Transfer pemilik tidak muncul.
  - Transaksi dengan `transaction_date` sebelum `since_date` tidak muncul (panggil dengan `since_date` = hari ini).
  - Transaksi tanpa keterangan tidak muncul.

- [ ] **Step 2: Run to verify it fails**

Run: `npx supabase db reset` lalu `npx supabase test db`
Expected: `description_hints.sql` FAIL (function does not exist); file lain PASS.

- [ ] **Step 3: Write migration**

```sql
create or replace function public.my_description_hints(since_date date default (current_date - 365))
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'description', h.description, 'kind', h.kind, 'categoryId', h.category_id,
    'walletId', h.wallet_id, 'scope', h.scope, 'privacy', h.privacy,
    'useCount', h.use_count, 'lastUsed', h.last_used)), '[]'::jsonb)
  from (
    select a.description, a.kind::text kind, e.category_id, e.wallet_id,
      a.scope::text scope, a.privacy::text privacy,
      count(*)::int use_count, max(a.transaction_date) last_used
    from public.transaction_aggregates a
    join public.ledger_entries e on e.aggregate_id = a.id
    where a.owner_id = auth.uid()
      and a.household_id = public.my_active_household_id()
      and a.kind in ('INCOME', 'EXPENSE') and a.status = 'POSTED'
      and a.description is not null and e.category_id is not null
      and a.transaction_date >= since_date
    group by 1, 2, 3, 4, 5, 6
    order by use_count desc, last_used desc
    limit 2000
  ) h;
$$;
revoke all on function public.my_description_hints(date) from public, anon;
grant execute on function public.my_description_hints(date) to authenticated;
```

- [ ] **Step 4: Verify** — `npx supabase db reset`, `npx supabase test db`, `npx supabase db lint`. Expected: semua file PASS (termasuk 136 assertion lama), lint tanpa temuan.

- [ ] **Step 5: Add `FinanceService.descriptionHints()`** dan jalankan `flutter.bat analyze` — Expected: No issues found.

- [ ] **Step 6: Commit**

```bash
git add supabase/migrations/202611290001_description_hints.sql supabase/tests/description_hints.sql lib/features/finance/data/finance_service.dart
git commit -m "feat(db): my_description_hints rpc limited to own transactions"
```

---

### Task 4: Seed harian per pengguna

**Files:**
- Modify: `lib/features/finance/data/description_hint_store.dart` (tambah seeder + provider)
- Test: `test/description_hint_seeder_test.dart`

**Interfaces:**
- Consumes: `DescriptionHintStore` (Task 2), `FinanceService.descriptionHints()` (Task 3), `ThemePreferences` (`read`/`write` string, `lib/app/theme/theme_preferences.dart`), `currentUserIdProvider`, `localDataOwnerProvider`, `financeServiceProvider`.
- Produces:
  ```dart
  class DescriptionHintSeeder {
    DescriptionHintSeeder({required this.store, required this.preferences,
      required this.fetch, DateTime Function()? clock});
    static const interval = Duration(hours: 24);
    static String keyFor(String ownerId) => 'hints.lastSeedAt.$ownerId';
    Future<bool> seedIfDue(String ownerId); // true bila seed dijalankan dan berhasil
  }
  final descriptionHintSeedProvider = FutureProvider<void>((ref) async { … });
  ```

- [ ] **Step 1: Write the failing tests** (`InMemoryThemePreferences`, store in-memory, `fetch` palsu yang menghitung panggilan):
  - `seeds when never seeded and records the time` — returns true, store has seeded hint, `preferences.read(keyFor('a'))` == ISO time of clock.
  - `skips within 24 hours` — second call 23 jam kemudian returns false, fetch called once; 25 jam kemudian returns true.
  - `seed runs for a second user on the same day` — `seedIfDue('a')` then `seedIfDue('b')` → both true, fetch called twice.
  - `fetch failure leaves seed due` — fetch throws → returns false, key not written, next call fetches again.

- [ ] **Step 2: Run to verify it fails** — `flutter.bat test test/description_hint_seeder_test.dart`, Expected: FAIL.

- [ ] **Step 3: Implement seeder and provider**

Provider: watch `currentUserIdProvider`; if null return; `await ref.watch(localDataOwnerProvider.future)`; build seeder with `ref.read(descriptionHintStoreProvider)`, `ref.read(themePreferencesProvider)`, `fetch: ref.read(financeServiceProvider).descriptionHints`; whole body in `try/catch` that logs `AppLogger` dengan pesan tetap (tanpa payload) dan tidak melempar.

- [ ] **Step 4: Run tests** — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/finance/data/description_hint_store.dart test/description_hint_seeder_test.dart
git commit -m "feat(finance): seed description hints from server once a day per user"
```

---

### Task 5: Chip saran di form "Catat transaksi"

**Files:**
- Create: `lib/features/finance/presentation/hint_suggestion_chip.dart`
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (sheet `Catat transaksi` ~baris 540–900; `build` FinanceHomePage untuk memicu seed)
- Test: `test/features/finance_sheets_test.dart` (tambah test; tambah override `descriptionHintStoreProvider` di `_host`, kategori kedua `c2 'Belanja Rumah'` di `_FakeFinance.categories`, dan `postTransaction` palsu yang mengembalikan `FinancialMutationResult.committed`)

**Interfaces:**
- Consumes: `DescriptionHints.suggest`, `HintSuggestion` (Task 1); `descriptionHintStoreProvider`, `DescriptionHintStore.forOwner/record` (Task 2); `descriptionHintSeedProvider` (Task 4).
- Produces: `class HintSuggestionChip extends StatelessWidget { const HintSuggestionChip({required this.suggestion, required this.onApply, super.key}); }` — key `ValueKey('hint-suggestion')`, label persis `Saran: {categoryName} · {walletName} · {Household|Pribadi}` (segmen dompet dihilangkan bila `walletName == null`).

- [ ] **Step 1: Write the failing widget tests** (store in-memory berisi hint EXPENSE `indomaret` → `c2`, `w1`, HOUSEHOLD):
  - `typing a known description shows a suggestion without changing fields` — buka sheet, ketik `Indom` di field `Keterangan` → `find.text('Saran: Belanja Rumah · BCA · Household')` findsOneWidget; dropdown kategori masih `Makanan`.
  - `tapping the suggestion fills category, wallet and scope` — tap `ValueKey('hint-suggestion')` → dropdown kategori menampilkan `Belanja Rumah`; chip hilang.
  - `no suggestion under three letters or in transfer mode` — `In` → chip tidak ada; pilih Transfer lalu ketik `Indomaret` → chip tidak ada.
  - `saving records the description hint` — isi nominal `25000`, keterangan `Indomaret susu`, Simpan → `store.forOwner('me')` berisi key `indomaret susu`.
  - `hint store failure does not fail the save` — override store dengan fake yang `record` melempar → sheet tertutup, tidak ada pesan galat.

- [ ] **Step 2: Run to verify it fails** — `flutter.bat test test/features/finance_sheets_test.dart`, Expected: test baru FAIL, test lama PASS.

- [ ] **Step 3: Implement**

- Sebelum `BekaraSheet.show`: `hints = await store.forOwner(userId)` dalam `try/catch` → `[]` bila gagal.
- Variabel sheet `HintSuggestion? suggestion`; hitung ulang di `onChanged` field Keterangan dan saat jenis berubah; `null` saat mode Transfer; sembunyikan bila sudah sama dengan pilihan sekarang (kategori, cakupan, dan dompet bila ada).
- Chip ditempatkan tepat di bawah field Keterangan. `onApply`: set `categoryId`, `scope`, `privacyMode`, dan `walletId` bila tidak null, lalu `suggestion = null`.
- Setelah `_attemptFinancial` sukses untuk non-transfer: `record(...)` dalam `try/catch` yang hanya log pesan tetap, sebelum `return true`.
- Di `build` `_FinanceHomePageState`: `ref.watch(descriptionHintSeedProvider);` (nilai diabaikan).

- [ ] **Step 4: Run tests** — `flutter.bat test`, Expected: semua PASS (termasuk 107 test lama).

- [ ] **Step 5: Commit**

```bash
git add lib/features/finance/presentation/ test/features/finance_sheets_test.dart
git commit -m "feat(finance): suggest category, wallet and scope from description"
```

---

### Task 6: Kategori per baris saat import CSV

**Files:**
- Modify: `lib/features/importer/data/import_service.dart`
- Modify: `lib/features/credit/presentation/credit_page.dart` (`_showImport`, ~baris 1055–1160)
- Test: `test/import_rows_payload_test.dart`

**Interfaces:**
- Consumes: `DescriptionHints.importCategories` (Task 1); `DescriptionHintStore.forOwner/record` (Task 2); `currentUserIdProvider`.
- Produces:
  ```dart
  // ImportService
  static List<Map<String, dynamic>> rowsPayload({required CsvImportPreview preview,
    required String walletId, required String expenseCategoryId,
    required String incomeCategoryId, required String scope,
    required String privacyMode, Map<int, String> rowCategoryIds = const {},
    required String Function() newReference});
  Future<Map<String, dynamic>> commit({…parameter lama…, Map<int, String> rowCategoryIds = const {}});
  ```
  `commit` memakai `rowsPayload` dengan `newReference: _uuid.v4`.

- [ ] **Step 1: Write the failing test** `test/import_rows_payload_test.dart`:
  - `row category overrides the batch default` — preview dua EXPENSE (#1, #2) dan satu INCOME (#3), `rowCategoryIds: {1: 'c-rumah'}` → baris #1 `categoryId == 'c-rumah'`, #2 `== expenseCategoryId`, #3 `== incomeCategoryId`.
  - `payload keeps existing fields` — `walletId`, `kind`, `amount`, `description`, `transactionDate` (`yyyy-MM-dd`), `privacyMode == 'HOUSEHOLD_VISIBLE'` untuk scope HOUSEHOLD, `clientReferenceId` dari `newReference`.

- [ ] **Step 2: Run to verify it fails** — `flutter.bat test test/import_rows_payload_test.dart`, Expected: FAIL.

- [ ] **Step 3: Implement `rowsPayload` dan ubah `commit`.** Run test — Expected: PASS.

- [ ] **Step 4: Update `_showImport`**

- Muat hint `forOwner(ref.read(currentUserIdProvider)!)` dengan `try/catch` → `[]`.
- `assigned = DescriptionHints.importCategories(rows, hints, _categories, scope, now)`, dihitung ulang saat cakupan berubah; `overrides` (Map) dari pilihan pengguna; kategori akhir = `{...assigned, ...overrides}`.
- Ganti preview 5 baris dengan `ListView.builder` (maxHeight 260) untuk semua baris: keterangan, nominal, dan dropdown kategori (`TransactionSelection.categories(_categories, row.kind, scope)`, nilai = override ?? assigned ?? default).
- Teks ringkasan di atas daftar: `'${assigned.length} dari ${preview.rows.length} baris terkategori dari riwayat'`.
- Kirim `rowCategoryIds` ke `commit`. Setelah sukses dan `duplicate != true`, `record(...)` tiap baris dalam `try/catch`.

- [ ] **Step 5: Verify** — `flutter.bat analyze` (No issues found), `flutter.bat test` (semua PASS).

- [ ] **Step 6: Commit**

```bash
git add lib/features/importer/data/import_service.dart lib/features/credit/presentation/credit_page.dart test/import_rows_payload_test.dart
git commit -m "feat(import): per-row categories from description history"
```

---

### Task 7: Verifikasi akhir dan status

**Files:**
- Modify: `docs/implementation-status.md` (bagian baru "Kategori otomatis dari riwayat — <tanggal>")

- [ ] **Step 1: Verifikasi penuh** — `flutter.bat analyze` (No issues found); `flutter.bat test` (semua PASS, catat jumlah); `npx supabase db reset` + `npx supabase test db` (semua PASS, catat jumlah assertion); `npx supabase db lint` (tanpa temuan); `flutter.bat build apk --debug` (sukses).
- [ ] **Step 2: Smoke emulator** (Pixel_9 + Supabase lokal + `tool/seed_local_demo.mjs`): (a) catat transaksi "Indomaret" lalu buka form lagi, ketik "indo" → chip muncul, ketuk → field terisi; (b) mode pesawat, catat "Pertamina" → transaksi berikutnya "perta" memunculkan saran; (c) import CSV contoh dengan baris yang cocok → ringkasan dan kategori per baris benar; (d) logout suami, login istri → tidak ada saran milik suami.
- [ ] **Step 3: Tulis hasil di `docs/implementation-status.md`**: tabel Area/Status/Hasil, angka test, hasil smoke, dan baris "Deploy remote `202611290001` — PENDING (menunggu persetujuan)".
- [ ] **Step 4: Commit**

```bash
git add docs/implementation-status.md
git commit -m "docs: record auto category verification"
```
