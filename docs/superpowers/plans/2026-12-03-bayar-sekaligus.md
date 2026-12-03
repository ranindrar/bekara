# Bayar sekaligus + tagihan rutin transfer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tagihan rutin bisa berjenis Transfer, dan semua pos jatuh tempo dibayar dengan satu ketukan tanpa transaksi ganda.

**Architecture:** Satu migration memperluas `recurring_obligations` (`kind`, `destination_wallet_id`) dan RPC `upsert_recurring_obligation`, `list_recurring_obligations`, `confirm_obligation_payment` (cabang transfer + idempoten). App mengonfirmasi per pos lewat RPC yang sama dengan referensi deterministik; logika batch ada di satu kelas domain murni yang mudah diuji.

**Tech Stack:** Flutter/Riverpod, supabase_flutter, `uuid` ^4.6.0, pgTAP (jalankan sebagai `begin; <migration>; <test>; rollback` via docker psql, bukan `db reset`).

**Spec:** `docs/superpowers/specs/2026-12-03-bayar-sekaligus-design.md`

## Global Constraints

- Kerja di worktree baru `D:\Project\Bekara-bayar-sekaligus`, branch `feat/bayar-sekaligus` dari `main` (`b42f59a`). Repo utama jangan disentuh.
- Teks UI bahasa Indonesia. Tanpa deploy production; tanpa push.
- Migration baru bernama `supabase/migrations/202612030001_obligation_transfer.sql`.
- Transfer rutin selalu `scope = 'HOUSEHOLD'`, `privacy = 'HOUSEHOLD_VISIBLE'`; dompet sumber harus milik pembuat; tujuan bukan `CREDIT_CARD`/`PAYLATER`, aktif, satu household, ≠ sumber.
- Konfirmasi transfer hanya online. Estimasi nominal bawaan; nominal dan tanggal bisa diubah di lembar.
- `post_transfer` dan `post_transaction` idempoten per `(actor, clientReferenceId)` dengan hash payload; payload yang sama persis harus menghasilkan jawaban tersimpan.
- DB lokal Supabase dibagi antar-worktree: jangan `db reset`.

## Review Focus

- Coba ulang konfirmasi setelah balasan hilang (occurrence sudah PAID, referensi sama) → sukses idempoten, bukan galat "occurrence resolved".
- Konfirmasi pos transfer oleh anggota yang bukan pemilik dompet sumber → `FORBIDDEN`, pos tetap PENDING, pos lain tetap diproses.
- Satu pos gagal di tengah batch → pos sesudahnya tetap diproses; hasil per pos benar.
- Dompet tujuan dinonaktifkan setelah tagihan dibuat → konfirmasi gagal dengan galat jelas, bukan transaksi setengah jadi.
- Ubah tagihan EXPENSE menjadi TRANSFER (dan sebaliknya) membersihkan kategori/tujuan sehingga constraint lolos.

---

### Task 1: Migration + pgTAP

**Files:**
- Create: `supabase/migrations/202612030001_obligation_transfer.sql`
- Create: `supabase/tests/obligation_transfer.sql`

**Interfaces:**
- Produces (JSON yang dikonsumsi app): `list_recurring_obligations()` baris tambah `kind` (`EXPENSE|TRANSFER`), `destinationWalletId` (uuid|null), `destinationWallet` (nama|null); `categoryId`/`category` bisa null untuk TRANSFER. `upsert_recurring_obligation(payload)` menerima `kind` (default `EXPENSE`) dan `destinationWalletId`. `confirm_obligation_payment(payload)` payload tetap `occurrenceId, actualAmount, transactionDate, clientReferenceId`.

- [ ] **Step 1: Tulis `supabase/tests/obligation_transfer.sql` (gagal dulu).** Ikuti pola `supabase/tests/privacy_transfer.sql` (household Randy+Sari, dua dompet Randy, satu dompet Sari, dompet kredit). Test (nama deskriptif, masing-masing satu assertion):
  - `upsert TRANSFER tanpa destinationWalletId → VALIDATION_ERROR`
  - `upsert TRANSFER dengan tujuan = sumber → VALIDATION_ERROR`
  - `upsert TRANSFER ke dompet kredit → FORBIDDEN`
  - `upsert TRANSFER valid → baris punya kind TRANSFER, scope HOUSEHOLD, category_id null`
  - `upsert EXPENSE tanpa kategori → NOT_FOUND`
  - `upsert update TRANSFER→EXPENSE membersihkan destination_wallet_id`
  - `list menampilkan kind, destinationWalletId, destinationWallet untuk TRANSFER dan kategori null`
  - `confirm TRANSFER: saldo sumber turun, tujuan naik, occurrence PAID, transaction_id terisi`
  - `confirm ulang referensi sama setelah PAID → sukses, transaction id sama, tidak ada baris ledger baru`
  - `confirm ulang referensi berbeda setelah PAID → VALIDATION_ERROR`
  - `confirm TRANSFER oleh Sari (bukan pemilik sumber) → FORBIDDEN, occurrence tetap PENDING`
  - `confirm TRANSFER saat tujuan nonaktif → galat, occurrence tetap PENDING, tidak ada ledger`
  - `confirm EXPENSE tetap bekerja seperti sebelumnya`
- [ ] **Step 2: Jalankan, pastikan gagal.** Perintah: `docker exec -i <container db lokal> psql -U postgres -v ON_ERROR_STOP=0` dengan `begin; \i migration; \i test; rollback`. Cari nama container dengan `docker ps`. Expected: gagal karena kolom/fungsi belum ada.
- [ ] **Step 3: Tulis migration.**
  - `alter table recurring_obligations add column kind text not null default 'EXPENSE' check (kind in ('EXPENSE','TRANSFER')), add column destination_wallet_id uuid references wallets(id)`; `alter column category_id drop not null`; tambah check `(kind='EXPENSE' and category_id is not null and destination_wallet_id is null) or (kind='TRANSFER' and destination_wallet_id is not null and category_id is null and destination_wallet_id <> wallet_id and scope='HOUSEHOLD')`.
  - `create or replace upsert_recurring_obligation`: salin versi `202608060003` lalu tambahkan `kind`; untuk TRANSFER paksa `scope = 'HOUSEHOLD'`, `privacy = 'HOUSEHOLD_VISIBLE'`, validasi sumber milik `actor` dan tujuan seperti Global Constraints (VALIDATION_ERROR untuk tujuan kosong/sama; FORBIDDEN untuk dompet kredit; NOT_FOUND untuk tidak aktif/asing); untuk EXPENSE kategori wajib, tujuan null. Update menulis `kind`, `category_id`, `destination_wallet_id` bersama.
  - `create or replace list_recurring_obligations`: `left join categories`, `left join wallets d`, tambah tiga field baru.
  - `create or replace confirm_obligation_payment`: sebelum cek status, jika `occurrence.status = 'PAID'` dan `transaction_aggregates.client_reference_id` dari `occurrence.transaction_id` sama dengan `payload->>'clientReferenceId'` → kembalikan `jsonb_build_object('id', occurrence.transaction_id, 'occurrenceId', occurrence.id, 'releasedAmount', '0')` tanpa efek samping; jika PAID dengan referensi lain → `VALIDATION_ERROR: occurrence resolved`. Cabang TRANSFER memanggil `post_transfer` (`sourceWalletId`, `destinationWalletId`, `amount`, `transactionDate`, `clientReferenceId`, `description` = nama tagihan); pemilik sumber diperiksa oleh `post_transfer` (`FORBIDDEN`). Cabang EXPENSE tidak berubah. Pertahankan `revoke ... from public, anon; grant execute ... to authenticated` untuk tiga fungsi.
- [ ] **Step 4: Jalankan lagi, semua lulus; jalankan juga `supabase/tests/phase2_cashflow.sql` dan `privacy_transfer.sql` untuk regresi (keduanya harus tetap lulus).**
- [ ] **Step 5: Commit** — `feat(db): transfer-type recurring obligations, idempotent confirm`.

### Task 2: Service + logika batch (domain murni)

**Files:**
- Modify: `lib/features/cash_flow/data/cash_flow_service.dart` (`saveObligation`, `confirmObligation`)
- Create: `lib/features/cash_flow/domain/obligation_batch.dart`
- Test: `test/obligation_batch_test.dart`
- Modify: `test/features/cash_flow_sheets_test.dart` (fake service mengikuti signature baru)

**Interfaces:**
- Produces:
  - `CashFlowService.saveObligation({..., String kind = 'EXPENSE', String? categoryId, String? destinationWalletId})` — `categoryId` kini nullable; payload memuat `kind` dan `destinationWalletId`.
  - `CashFlowService.confirmObligation({required String occurrenceId, required String actualAmount, required DateTime transactionDate, required String clientReferenceId})`.
  - `class ObligationBatch` (file domain, tanpa Flutter/Supabase):
    - `static List<Map<String, dynamic>> due(List<Map<String, dynamic>> occurrences, DateTime today)` → status `PENDING`, `dueDate <= today` (tanggal saja), urut `dueDate` lalu `name`.
    - `static String referenceFor({required String occurrenceId, required DateTime date, required String amount})` → UUID v5 deterministik (`const Uuid().v5(Namespace.url.value, 'bekara-obligation|$occurrenceId|yyyy-MM-dd|$amount')`).
    - `static Future<List<ObligationResult>> payAll(List<ObligationPayment> items, Future<void> Function(ObligationPayment) pay)` → memproses berurutan, menangkap galat per item, tidak berhenti di galat pertama.
    - `class ObligationPayment { String occurrenceId, name, amount; DateTime date; String get reference }`, `class ObligationResult { ObligationPayment payment; String? error; bool get ok }`.

- [ ] **Step 1: Tulis `test/obligation_batch_test.dart`:**
  - `due returns only PENDING on or before today, ordered by date then name` (termasuk pos besok dan pos PAID tidak ikut).
  - `referenceFor is stable for same inputs and differs when amount, date or occurrence differs`.
  - `payAll continues after a failure and reports per item` (item 2 melempar → hasil `[ok, error, ok]`, pemanggilan 3 kali).
  - `payAll with empty list returns empty`.
- [ ] **Step 2: Jalankan `C:\Development\flutter\bin\flutter.bat test test/obligation_batch_test.dart`; harus gagal (berkas belum ada).**
- [ ] **Step 3: Implement `obligation_batch.dart`** sesuai Interfaces; ubah `cash_flow_service.dart` (hapus `_uuid.v4()` di `confirmObligation`, pakai `clientReferenceId` argumen; perluas payload `saveObligation`). Perbarui fake di `cash_flow_sheets_test.dart` dan semua pemanggil `confirmObligation` di `cash_flow_page.dart` (ketukan per pos memakai `ObligationBatch.referenceFor(... date: tanggal, amount: nominal)`).
- [ ] **Step 4: Jalankan seluruh `flutter test test/obligation_batch_test.dart test/features/cash_flow_sheets_test.dart` dan `flutter analyze`; harus lulus bersih.**
- [ ] **Step 5: Commit** — `feat(cash-flow): obligation batch logic and stable payment reference`.

### Task 3: Form tagihan — pilihan jenis + dompet tujuan

**Files:**
- Modify: `lib/features/cash_flow/presentation/cash_flow_page.dart` (`_showObligationDialog`, baris daftar)
- Test: `test/features/cash_flow_sheets_test.dart`

**Interfaces:**
- Consumes: `saveObligation` baru (Task 2); `TransactionSelection.transferDestinationGroups(wallets, userId, sourceWalletId)` untuk grup "Dompetku" / "Dompet pasangan" (lihat `lib/features/finance/domain/transaction_selection.dart`).

- [ ] **Step 1: Tulis test widget** di `cash_flow_sheets_test.dart`:
  - `obligation sheet defaults to Pengeluaran and shows category`
  - `choosing Transfer hides category and untuk-scope, shows Dompet tujuan and saves kind TRANSFER with destinationWalletId, categoryId null`
  - `Transfer sheet lists partner wallets under Dompet pasangan`
  - `Transfer with the same source and destination is rejected with inline error` (teks: `Dompet tujuan harus berbeda.`)
  - `baris daftar transfer menampilkan "→ <nama dompet tujuan>"`
- [ ] **Step 2: Jalankan, pastikan gagal.**
- [ ] **Step 3: Implement.** Tambah `ChoiceCards` "Jenis" (Pengeluaran | Transfer) di atas form. Untuk Transfer: sembunyikan kategori dan "Untuk" (scope dipaksa `HOUSEHOLD`), label dompet sumber jadi "Dari dompet", tampilkan dropdown "Ke dompet" berkelompok. Subjudul sheet untuk Transfer: `Pengingat transfer; transfer tercatat saat dibayar.` Sumber hanya dompet milik pengguna untuk Transfer. Baris daftar: subtitle diawali `→ <destinationWallet> · ` bila `kind == 'TRANSFER'`; konfirmasi tekan-per-pos tetap lewat `_resolveOccurrence`.
- [ ] **Step 4: Jalankan test + `flutter analyze`; lulus.**
- [ ] **Step 5: Commit** — `feat(cash-flow): transfer-type recurring obligation form`.

### Task 4: Bagian "Jatuh tempo" + lembar Bayar sekaligus

**Files:**
- Modify: `lib/features/cash_flow/presentation/cash_flow_page.dart`
- Test: `test/features/cash_flow_sheets_test.dart`

**Interfaces:**
- Consumes: `ObligationBatch.due/payAll/referenceFor`, `ObligationPayment`, `ObligationResult`, `confirmObligation` (Task 2).
- Produces: `_showPayAllSheet(List<Map<String,dynamic>> dueItems)` (privat di state halaman).

- [ ] **Step 1: Tulis test widget:**
  - `no Jatuh tempo section when nothing is due`
  - `Jatuh tempo lists due items, all checked, button shows count and total` (`Bayar 3 pos · Rp4.100.000`)
  - `unchecking an item updates the button count and total`
  - `button is disabled with 'Perlu koneksi untuk membayar' when offline` (ikuti cara test lain menyimulasikan offline di test halaman ini; bila tidak ada, sediakan provider status koneksi yang sudah dipakai app dan override di test)
  - `confirm calls confirmObligation once per checked item with the chosen date and edited amount, using ObligationBatch.referenceFor`
  - `result shows failure for one item and keeps it listed while successful items disappear` (fake melempar untuk item kedua)
  - `retry after failure reuses the same reference for the unchanged item`
- [ ] **Step 2: Jalankan, pastikan gagal.**
- [ ] **Step 3: Implement.** Di atas "Tagihan rutin": `SectionHeader('Jatuh tempo')` + kartu berisi baris `CheckboxListTile` (nama, `dueDate`, `→ tujuan` untuk transfer, nominal) dan tombol `Bayar N pos · <Rp total>` (`formatRupiah`). Tombol membuka `BekaraSheet`: tanggal (default hari ini, `showDatePicker`), baris per pos dengan `TextField` nominal terisi `estimatedAmount` (validasi `FinanceValidation.normalizeAmount`), saklar coret pos, tombol primer `Bayar`. Saat berjalan: nonaktifkan kontrol; setelah `payAll` tampilkan hasil per pos (✓ / pesan galat dari `_attempt`/pemetaan galat yang sudah ada), muat ulang data; pos gagal tetap di daftar. Memakai utilitas sheet yang ada (`BekaraSheet`, `SheetErrorText`, `_sheetError`), bukan widget baru.
- [ ] **Step 4: Jalankan test file ini + seluruh `flutter test` + `flutter analyze`; semua lulus.**
- [ ] **Step 5: Commit** — `feat(cash-flow): Bayar sekaligus for due obligations`.

### Task 5: Dokumentasi + verifikasi akhir

**Files:**
- Modify: `docs/implementation-status.md` (bagian paket: catat Bayar sekaligus selesai, migration `202612030001` BELUM deploy)

- [ ] **Step 1: Jalankan `flutter test` penuh, `flutter analyze`, dan semua pgTAP lokal via `begin; <semua migration baru>; <tiap test>; rollback`.** Expected: semua lulus (sebelum: 564 flutter, 369 pgTAP; jumlah baru lebih besar).
- [ ] **Step 2: `flutter build apk --debug` berhasil.**
- [ ] **Step 3: Perbarui status, commit** — `docs: bayar sekaligus status`. Merge ke `main` lokal setelah review; deploy production (backup + `db push --remote --dry-run` dulu) hanya atas persetujuan pemilik.
