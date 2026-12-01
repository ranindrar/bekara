# Kelola kategori Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pengaturan → Kategori menjadi layar daftar tempat kategori bisa ditambah, diubah (nama + sifat), disembunyikan, dan ditampilkan lagi.

**Architecture:** Satu migration baru menambah kolom `categories.locked`, RPC `update_category` dan `list_all_categories`, serta cek nama kembar di `create_category`. `list_categories` **tidak diubah** (pull sync membandingkannya persis). Aplikasi memanggil RPC baru secara online lewat `FinanceService`, lalu memicu sync supaya cache lokal (`localCategoriesProvider`) ikut segar.

**Tech Stack:** Flutter, Riverpod 2, Supabase plpgsql, pgTAP (`npx supabase test db`, Docker harus jalan; `npx supabase db reset` menerapkan migration lokal). Flutter: `C:\Development\flutter\bin\flutter.bat`.

**Spec:** `docs/superpowers/specs/2026-12-02-category-management-design.md`

## Global Constraints

- Worktree `D:\Project\Bekara-category`, branch `feat/category-management`. Commit, **jangan push, jangan deploy migration ke produksi**.
- Migration file: `supabase/migrations/202612020001_category_management.sql` (branch `feat/edit-transaction` memakai `202612010007`).
- Semua teks UI dan pesan error dalam Bahasa Indonesia.
- Kategori terkunci: **"Gaji"** (bawaan) dan **"Biaya kredit"** — tidak bisa ganti nama, tidak bisa disembunyikan. Sifat (necessity) juga tidak bisa diubah.
- HOUSEHOLD: semua anggota aktif household boleh ubah/sembunyikan/tampilkan. PRIVATE: hanya `owner_id = auth.uid()`.
- Nama kembar: sama household, sama `direction`, `lower(btrim(name))` sama, dibandingkan dengan kategori aktif **dan** tersembunyi yang terlihat oleh pemanggil (HOUSEHOLD + PRIVATE miliknya), selain dirinya sendiri.
- Sembunyikan ditolak bila ada `recurring_obligations` aktif (`active = true`) di household yang memakai kategori itu.
- Sifat hanya untuk EXPENSE: `REQUIRED` = "Wajib", `FLEXIBLE` = "Fleksibel", `FINANCIAL` = "Keuangan".
- Nama 2–80 karakter setelah trim (klien sudah memakai min 2 untuk Tambah).
- Concurrency lewat `version`, error `NOT_FOUND_OR_VERSION_CONFLICT` (sudah dipetakan ke "Data sudah berubah. Muat ulang lalu coba lagi.").

## Error codes (server → pesan klien)

| Raise di server | Pesan di aplikasi |
|---|---|
| `CATEGORY_LOCKED` | `Kategori ini dipakai fitur lain dan tidak bisa diubah.` |
| `CATEGORY_NAME_TAKEN` | `Nama kategori sudah dipakai.` |
| `CATEGORY_IN_USE: <nama1>, <nama2>` | `Dipakai di tagihan rutin: <nama1>, <nama2>. Ganti kategorinya dulu.` |

Nama tagihan diurutkan menurut nama, digabung dengan `', '`.

## Review Focus

1. Kategori bawaan (`owner_id = null`) diubah oleh **pasangan** (bukan pemilik household) → harus berhasil. Test di Task 1.
2. "Biaya kredit" yang dibuat oleh `credit_finance_category` (`system_category = false`) → tetap terkunci. Test di Task 1.
3. Ganti nama hanya beda huruf besar/kecil pada dirinya sendiri ("makanan" → "Makanan") → boleh, bukan nama kembar. Test di Task 1.
4. Pesan `CATEGORY_IN_USE` dengan nama tagihan berisi koma/huruf kecil sampai ke layar utuh (klien tidak boleh membaca dari `toString()` yang di-uppercase). Test di Task 2.
5. Setelah sembunyikan, form transaksi tidak lagi menawarkan kategori itu, tetapi transaksi lama tetap menampilkan namanya → layar memicu sync setelah aksi berhasil. Test di Task 3 (sync dipanggil).

---

### Task 1: Migration + pgTAP

**Files:**
- Create: `supabase/migrations/202612020001_category_management.sql`
- Test: `supabase/tests/category_management.sql` (gaya `supabase/tests/household_members.sql`: `begin; … select plan(n); … select * from finish(); rollback;`, uuid sendiri `72000000-0000-0000-0000-0000000000xx`, user di-set dengan `set_config('request.jwt.claim.sub', …, true)`)

**Interfaces:**
- Produces:
  - Kolom `public.categories.locked boolean not null default false`.
  - `public.update_category(category_id uuid, expected_version integer, patch jsonb) returns jsonb` — `patch` boleh berisi `name` (text), `necessityType` (`REQUIRED|FLEXIBLE|FINANCIAL`), `active` (boolean); kunci yang tidak ada = tidak diubah. Mengembalikan objek berbentuk elemen `list_all_categories()`.
  - `public.list_all_categories() returns jsonb` — array objek `{id, name, direction, scope, necessityType, systemCategory, locked, active, version}`, kategori household aktif pemanggil, HOUSEHOLD + PRIVATE miliknya, aktif maupun tersembunyi, urut `direction, lower(name)`.
  - `create_category(payload jsonb)` tetap sama bentuknya, plus raise `CATEGORY_NAME_TAKEN`.

- [ ] **Step 1: Tulis test pgTAP yang gagal.** Fixture: household O (pemilik) + P (pasangan aktif) + household lain S. Insert household memicu seed 8 kategori. Buat kategori PRIVATE milik O, kategori HOUSEHOLD buatan O, panggil `credit_finance_category(household, O, 'HOUSEHOLD')`, dan satu `recurring_obligations` aktif bernama `'Listrik'` + `'wifi rumah'` di kategori "Tagihan". Assertions (nama test boleh disesuaikan, nilainya tidak):
  - `list_all_categories()` sebagai O: memuat 8 bawaan + PRIVATE O + HOUSEHOLD O + "Biaya kredit"; sebagai P: tidak memuat PRIVATE O.
  - `locked` = true untuk "Gaji" dan "Biaya kredit"; false untuk "Makanan".
  - P ganti nama "Makanan" (bawaan) → "Makanan & Jajan": berhasil, `version` naik 1.
  - P ganti nama HOUSEHOLD buatan O: berhasil.
  - P ubah PRIVATE O: `throws_ok … 'NOT_FOUND_OR_VERSION_CONFLICT'`.
  - User household S ubah "Makanan" household O: `NOT_FOUND_OR_VERSION_CONFLICT`.
  - Ganti nama "Gaji" atau set `active=false` pada "Biaya kredit": `CATEGORY_LOCKED`.
  - Ganti nama "Belanja" → "hiburan": `CATEGORY_NAME_TAKEN` (ada "Hiburan", EXPENSE).
  - Ganti nama "Belanja" → "Gaji": berhasil (beda direction).
  - Ganti nama "Hiburan" → "HIBURAN": berhasil (dirinya sendiri).
  - Nama tersembunyi tetap dihitung: sembunyikan HOUSEHOLD O, lalu `create_category` dengan nama sama → `CATEGORY_NAME_TAKEN`.
  - `create_category` nama `'  makanan & jajan '` setelah rename → `CATEGORY_NAME_TAKEN`.
  - Sembunyikan "Tagihan": `throws_ok … 'P0001', 'CATEGORY_IN_USE: Listrik, wifi rumah'`. Setelah obligation `'Listrik'` dan `'wifi rumah'` di-set `active=false`: berhasil, `list_categories(null)` tidak lagi memuatnya, `list_all_categories()` memuatnya dengan `active=false`.
  - Tampilkan lagi (`{"active": true}`): muncul lagi di `list_categories(null)`.
  - `necessityType` pada kategori INCOME ("Pendapatan lain"): `VALIDATION_ERROR`. Nilai di luar tiga pilihan: `VALIDATION_ERROR`.
  - Nama 1 karakter atau 81 karakter: `VALIDATION_ERROR`.
  - `expected_version` lama: `NOT_FOUND_OR_VERSION_CONFLICT`.
  - Transaksi lama tetap memakai kategori tersembunyi: `post_transaction` dengan "Belanja", sembunyikan "Belanja", baris `transaction_aggregates` masih ber-`category_id` itu dan `list_transactions` masih menampilkan nama barunya.
  - `anon` tidak punya EXECUTE pada `update_category(uuid,integer,jsonb)` dan `list_all_categories()`.
  - Household baru (insert households lagi) → "Gaji" barunya `locked = true`.

- [ ] **Step 2: Jalankan** `npx supabase test db` dari root worktree. Expected: `category_management.sql` gagal (fungsi belum ada).

- [ ] **Step 3: Tulis migration.**
  - `alter table public.categories add column locked boolean not null default false;`
  - Backfill: `locked = true` untuk `system_category and name = 'Gaji' and direction = 'INCOME'`, dan semua `name = 'Biaya kredit' and direction = 'EXPENSE'`.
  - `create or replace` `seed_household_categories()` dengan baris yang sama, "Gaji" ber-`locked = true`.
  - `create or replace` `credit_finance_category(...)`: isi sama, insert menambah `locked = true`. Lookup tetap berdasarkan nama (sekarang aman karena terkunci).
  - `create or replace` `create_category(payload)`: badan sama + cek nama kembar (aturan Global Constraints) sebelum insert → `raise exception 'CATEGORY_NAME_TAKEN'`.
  - `update_category`: `security definer set search_path = ''`, pola `update_wallet`. Urutan cek: baris ada di household aktif dan terlihat (HOUSEHOLD, atau PRIVATE milik actor) dan `version = expected_version`, kalau tidak → `NOT_FOUND_OR_VERSION_CONFLICT`; `locked` dan patch menyentuh `name`/`active`/`necessityType` → `CATEGORY_LOCKED`; validasi nama/necessity → `VALIDATION_ERROR`; nama kembar → `CATEGORY_NAME_TAKEN`; `active=false` + obligation aktif → `CATEGORY_IN_USE: ` + `string_agg(name, ', ' order by name)`. Update `updated_at = now(), version = version + 1`. Trigger `sync_category_reemit` yang sudah ada menangani rename.
  - `list_all_categories()`: `language sql stable security definer set search_path = ''`.
  - `revoke all … from public, anon; grant execute … to authenticated;` untuk dua fungsi baru (pola `202608050005_phase1_function_hardening.sql`).

- [ ] **Step 4: Terapkan dan jalankan.** `npx supabase db reset`, lalu `npx supabase test db`. Expected: semua file lulus, termasuk `sync_pull.sql` (perbandingan `list_categories(null)` tidak berubah) dan `phase3_credit.sql`.

- [ ] **Step 5: Commit** `feat(db): update_category, list_all_categories, locked categories`.

### Task 2: FinanceService + pesan error

**Files:**
- Modify: `lib/features/finance/data/finance_service.dart`
- Modify: `lib/features/finance/domain/finance_validation.dart` (`friendlyError`)
- Test: `test/finance_validation_test.dart`

**Interfaces:**
- Consumes: RPC Task 1.
- Produces (di `FinanceService`):
  - `Future<List<Map<String, dynamic>>> allCategories()` → `list_all_categories`.
  - `Future<void> updateCategory({required String id, required int expectedVersion, String? name, String? necessityType, bool? active})` → `update_category` dengan `patch` hanya berisi argumen non-null; `name` divalidasi `FinanceValidation.requiredText(name, 'Nama kategori', minLength: 2)`.

- [ ] **Step 1: Tulis test yang gagal** di `test/finance_validation_test.dart`:
  - `friendlyError(Exception('CATEGORY_LOCKED'))` == `'Kategori ini dipakai fitur lain dan tidak bisa diubah.'`
  - `friendlyError(Exception('CATEGORY_NAME_TAKEN'))` == `'Nama kategori sudah dipakai.'`
  - `friendlyError(const PostgrestException(message: 'CATEGORY_IN_USE: Listrik, wifi rumah', code: 'P0001'))` == `'Dipakai di tagihan rutin: Listrik, wifi rumah. Ganti kategorinya dulu.'`
  - `friendlyError(Exception('VALIDATION_ERROR'))` tetap `'Data belum valid. Periksa kembali input Anda.'`

- [ ] **Step 2: Jalankan** `flutter.bat test test/finance_validation_test.dart`. Expected: 3 test baru FAIL.

- [ ] **Step 3: Implementasi.** Di `friendlyError`, cabang baru sebelum cabang `VALIDATION_ERROR`. Untuk `CATEGORY_IN_USE`, ambil teks asli dari `error is PostgrestException ? error.message : error.toString()` (jangan dari string yang di-uppercase) dan potong setelah `'CATEGORY_IN_USE: '`. Tambahkan dua method `FinanceService` di atas.

- [ ] **Step 4: Jalankan** test yang sama. Expected: PASS.

- [ ] **Step 5: Commit** `feat: category update calls and messages`.

### Task 3: Layar Kategori

**Files:**
- Create: `lib/features/finance/presentation/categories_page.dart`
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (`onCategory` membuka `CategoriesPage`; pindahkan isi `_showCategoryDialog` ke halaman baru sebagai sheet Tambah)
- Modify: `docs/implementation-status.md` (entri "Kelola kategori — 2 Desember 2026 (branch `feat/category-management`)", migration belum di-deploy)
- Test: `test/features/finance/categories_page_test.dart` (fake `FinanceService` lewat override `financeServiceProvider`, pola `test/features/finance_sheets_test.dart`)

**Interfaces:**
- Consumes: `FinanceService.allCategories`, `updateCategory`, `createCategory`; `syncEngineProvider` (`requestSync()`), `FinanceValidation.friendlyError`, `BekaraSheet.show`, `SheetError`, `ChoiceCards`.
- Produces: `class CategoriesPage extends ConsumerStatefulWidget` (`const CategoriesPage({super.key})`).

**Perilaku layar:**
- AppBar "Kategori". Bagian "Pengeluaran" lalu "Pemasukan" (aktif saja), lalu bagian "Tersembunyi" (hanya muncul bila ada). Tombol Tambah (FAB atau di AppBar) membuka sheet "Tambah kategori" yang sama seperti sekarang.
- Baris: nama, subjudul sifat untuk EXPENSE ("Wajib"/"Fleksibel"/"Keuangan") ditambah "· Pribadi" untuk scope PRIVATE. Kategori `locked` menampilkan ikon gembok dan subjudul "Dipakai fitur lain", tanpa aksi.
- Ketuk baris aktif (tidak terkunci) → sheet "Ubah kategori": field Nama, pilihan Sifat (hanya EXPENSE), tombol utama "Simpan", tombol sekunder "Sembunyikan". Sembunyikan meminta konfirmasi: judul "Sembunyikan kategori?", isi "Transaksi lama tetap memakai kategori ini. Kategori tidak bisa dipilih lagi untuk transaksi baru."
- Ketuk baris tersembunyi → aksi "Tampilkan lagi".
- Gagal → pesan `friendlyError` di sheet (`SheetError`) atau SnackBar. Berhasil → muat ulang daftar dan panggil `requestSync()`. Snackbar sukses: "Kategori disimpan", "Kategori disembunyikan", "Kategori ditampilkan lagi".
- Offline / gagal memuat → teks "Daftar kategori butuh internet." dan tombol "Coba lagi".

- [ ] **Step 1: Tulis widget test yang gagal:**
  - `shows expense, income and hidden sections` — fake mengembalikan "Makanan" (EXPENSE, REQUIRED), "Gaji" (INCOME, locked), "Hiburan" (active=false) → teks "Pengeluaran", "Pemasukan", "Tersembunyi", "Wajib", "Dipakai fitur lain" ada.
  - `rename sends name and version` — ketuk "Makanan", isi "Makanan & Jajan", Simpan → fake menerima `id`, `expectedVersion: 1`, `name: 'Makanan & Jajan'`, `active: null`; `requestSync` dipanggil sekali.
  - `locked row has no edit sheet` — ketuk "Gaji" → tidak ada teks "Ubah kategori".
  - `hide asks first then sends active false` — Sembunyikan → dialog "Sembunyikan kategori?" → konfirmasi → fake menerima `active: false`.
  - `hide refused shows obligation names` — fake melempar `PostgrestException(message: 'CATEGORY_IN_USE: Listrik, wifi rumah')` → teks "Dipakai di tagihan rutin: Listrik, wifi rumah. Ganti kategorinya dulu." tampil.
  - `show again sends active true` — ketuk "Hiburan" → "Tampilkan lagi" → fake menerima `active: true`.
  - `load failure offers retry` — `allCategories` melempar → "Daftar kategori butuh internet." dan "Coba lagi".
  - Test di `test/features/settings_tab_test.dart` / `finance_home_nav_test.dart` yang mengharapkan sheet "Tambah kategori" dari Pengaturan → Kategori: ubah supaya mengharapkan `CategoriesPage`.

- [ ] **Step 2: Jalankan** `flutter.bat test test/features/finance/categories_page_test.dart`. Expected: FAIL (halaman belum ada).

- [ ] **Step 3: Implementasi** `CategoriesPage` dan sambungkan `onCategory` lewat `Navigator.push`. Hapus `_showCategoryDialog` dari `finance_home_page.dart` bila tidak ada pemanggil lain.

- [ ] **Step 4: Jalankan** `flutter.bat analyze`, lalu `flutter.bat test`. Expected: analyze bersih, semua test lulus (baseline 491 + baru). Lalu `npx supabase test db` tetap hijau.

- [ ] **Step 5: Tambah entri** di `docs/implementation-status.md`, lalu **commit** `feat: manage categories screen`.
