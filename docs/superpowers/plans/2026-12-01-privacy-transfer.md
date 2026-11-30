# Paket Privasi Transparan + Transfer ke Dompet Pasangan Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pasangan selalu melihat nominal dan tanggal semua transaksi serta semua dompet. Hanya ada dua cakupan saat mencatat: Keluarga (bawaan) dan Pribadi (ringkasan). Transfer bisa ke dompet mana pun milik pasangan, dan kedua pihak melihat transfer itu dengan arah yang benar.

**Architecture:** Satu migration `202612010003_privacy_transfer.sql`:
- trigger `before insert or update of privacy` pada `transaction_aggregates`, `credit_purchases`, dan `recurring_obligations` memetakan `PRIVATE_FULL` → `PRIVATE_SUMMARY` (semua fungsi tulis, termasuk RPC lama dan import, ikut tanpa diubah), plus migrasi data;
- `wallet_visible_to_me(...)` selalu `true` (semua pemakainya sudah membatasi ke household), `list_wallets` melaporkan `partnerVisible = true`;
- `post_transfer` menerima tujuan dompet aktif non-kredit mana pun di household yang sama; transfer lintas pemilik selalu `HOUSEHOLD`/`HOUSEHOLD_VISIBLE`;
- `list_transactions` memilih entri `CREDIT` untuk penerima transfer lintas pemilik dan menambah `counterpart_name` serta `counterpart_wallet_name`.

App: form Catat tanpa dropdown privasi (Pribadi = `PRIVATE_SUMMARY` + keterangan), belanja kredit tanpa pilihan privasi, halaman Dompet tanpa ikon mata, Tambah dompet tanpa sakelar visibilitas dan dengan label kepemilikan baru, tujuan transfer dikelompokkan "Dompetku"/"Dompet pasangan", baris transfer "Ke <nama> · <dompet>" / "Masuk dari <nama> · <dompet>".

**Tech Stack:** Flutter, Riverpod 2, Supabase Postgres + pgTAP.

**Spec:** `docs/superpowers/specs/2026-12-01-privacy-transfer-design.md`

## Global Constraints

- Worktree `D:\Project\Bekara-privacy`, branch `feat/privacy` dari `main`. Flutter `C:\Development\flutter\bin\flutter.bat`; Supabase `npx supabase` (lokal saja).
- **Tidak menyentuh production** (tidak ada `--linked`, `db push`, `config push`, rilis). Tidak push.
- Migration baru hanya `202612010003_privacy_transfer.sql`. `202612010001`/`0002` tidak diubah.
- **Kompatibel dengan APK 0.1.0:** RPC lama tetap menerima `privacyMode: PRIVATE_FULL` (disimpan sebagai ringkasan), `create_wallet`/`update_wallet` tetap menerima `partnerVisible` (diabaikan untuk visibilitas), bentuk respons `list_transactions`/`list_wallets` hanya bertambah kolom.
- Kolom `wallets.partner_visible` dan nilai enum `PRIVATE_FULL` tidak dihapus.
- Kredit pribadi tetap tampil "Kredit pribadi" untuk pasangan.
- Teks UI bahasa Indonesia. Commit per task, pesan diakhiri baris `Co-Authored-By`.

## Review Focus

1. **Tidak ada lagi uang tanpa jejak.** Data lama `PRIVATE_FULL` menjadi ringkasan; input baru `PRIVATE_FULL` (app lama, kredit, import, koreksi) disimpan ringkasan. → pgTAP `old PRIVATE_FULL becomes summary`, `new PRIVATE_FULL stored as summary`, `credit purchase PRIVATE_FULL stored as summary`.
2. **Ringkasan tetap menutup rincian.** Pasangan melihat nominal dan tanggal, tanpa keterangan, kategori, dompet. → pgTAP `partner sees amount but not description/category/wallet`.
3. **Transfer lintas pemilik tidak dobel dan tidak hilang.** Tepat satu baris per pihak; pengirim `DEBIT` dengan `counterpart_name` penerima; penerima `CREDIT` dengan `counterpart_name` pengirim. → pgTAP `sender sees one DEBIT row`, `receiver sees one CREDIT row`.
4. **Batas household dan dompet kredit.** → pgTAP `transfer to other household rejected`, `transfer to credit wallet rejected`.

---

### Task 1: Privasi ringkasan di server

**Files:**
- Create: `supabase/migrations/202612010003_privacy_transfer.sql`
- Create: `supabase/tests/privacy_transfer.sql`

**Interfaces:**
- Produces: `public.coerce_private_full()` trigger function; trigger `coerce_private_full` pada tiga tabel. Data `PRIVATE_FULL` lama → `PRIVATE_SUMMARY`.

- [ ] **Step 1: pgTAP gagal** (fixture: household A dengan pemilik + pasangan, household B terpisah). Data lama disimulasikan dengan `alter table ... disable trigger coerce_private_full` → insert `PRIVATE_FULL` → enable:
  - `legacy PRIVATE_FULL row is listed to partner as summary` (`list_transactions` tidak lagi mengecualikan `PRIVATE_FULL`) dan `migration statement converts legacy rows`;
  - `new PRIVATE_FULL stored as summary` (`post_transaction` dengan `privacyMode: PRIVATE_FULL`); `credit purchase PRIVATE_FULL stored as summary`;
  - `partner sees amount` dan `partner sees no description/category/wallet` via `list_transactions`.
- [ ] **Step 2:** `npx supabase db reset && npx supabase test db` → FAIL.
- [ ] **Step 3:** migration bagian privasi.
- [ ] **Step 4:** PASS. **Step 5: Commit** `feat(db): private transactions are always summaries`

### Task 2: Dompet selalu terlihat

**Files:** Modify migration; Modify `supabase/tests/wallet_visibility.sql` (dibalik: dompet `partner_visible=false` tetap terlihat di `list_wallets`, `dashboard_summary`, `forecast_summary`, RLS, export, sync tanpa tombstone, nama dompet di transaksi keluarga).

- [ ] Step 1 test gagal → Step 3 `wallet_visible_to_me` → `true`, `list_wallets` `partnerVisible: true` → Step 4 PASS → **Commit** `feat(db): wallets always visible to household members`

### Task 3: Transfer ke dompet pasangan

**Files:** Modify migration; Modify `supabase/tests/privacy_transfer.sql`.

**Interfaces:**
- `post_transfer(payload)` (signature sama): sumber milik pemanggil; tujuan aktif, household sama, bukan `CREDIT_CARD`/`PAYLATER` (→ `FORBIDDEN: credit wallet`); lintas pemilik → `HOUSEHOLD`/`HOUSEHOLD_VISIBLE`.
- `list_transactions(result_limit)` tambah `counterpart_name` (nama pemilik dompet sisi lain bila pemiliknya beda, selain itu null) dan `counterpart_wallet_name` (nama dompet sisi lain transfer). Baris transfer: entri `CREDIT` bila pemanggil pemilik dompet tujuan dan bukan pengirim, selain itu entri `DEBIT`.

- [ ] Step 1 test gagal: `transfer to partner private wallet accepted`, `sender sees one DEBIT row with counterpart`, `receiver sees one CREDIT row with counterpart`, `both see full detail`, `balances move`, `transfer to other household rejected`, `transfer to credit wallet rejected` → Step 3 → Step 4 PASS → **Commit** `feat(db): transfers to partner wallets visible to both sides`

### Task 4: Form Catat dan pengirim privasi di app

**Files:** `lib/features/finance/presentation/finance_home_page.dart`, `lib/features/credit/presentation/credit_page.dart`, `lib/features/cash_flow/data/cash_flow_service.dart`, `lib/features/finance/domain/description_hints.dart`; tests `test/features/finance_sheets_test.dart`, `test/features/credit_sheets_test.dart`, `test/description_hints_test.dart`.

- Cakupan: Keluarga (pertama, bawaan) / Pribadi. Pribadi → `HintBox` "Pasangan tetap melihat nominal dan tanggal. Keterangan, kategori, dan dompet disembunyikan." Tidak ada dropdown "Privasi". Privasi yang dikirim: Pribadi → `PRIVATE_SUMMARY`.
- Belanja kredit: bagian "Privasi" dihapus, selalu `PRIVATE_SUMMARY`. Semua `PRIVATE_FULL` di app diganti `PRIVATE_SUMMARY`.

- [ ] Widget test gagal: `Pribadi shows summary note and no privacy dropdown`, `private save sends PRIVATE_SUMMARY`, credit sheet `no privacy choice`. → implementasi → PASS → **Commit** `feat(app): Catat has Keluarga/Pribadi only`

### Task 5: Dompet tanpa sembunyikan

**Files:** `finance_home_page.dart` (`_WalletList`, `_showWalletDialog`), `dashboard_tab.dart`, `finance_service.dart`; tests `finance_sheets_test.dart`, `dashboard_tab_test.dart`.

- Hapus ikon mata dan `setWalletPartnerVisibility`. Label dompet pribadi sendiri: "Pribadi · selalu terlihat pasangan". Tambah dompet: tanpa sakelar; pilihan "Dompet pribadi" / "Dipakai berdua (mis. uang tunai di rumah)"; petunjuk "Total keluarga di Beranda sudah menggabungkan semua dompet kalian, jadi pilih \"Dipakai berdua\" hanya untuk uang yang benar-benar dipegang bersama."

- [ ] Widget test gagal: `wallet list has no eye toggle`, `wallet sheet has no visibility switch and new labels`. → implementasi → PASS → **Commit** `feat(app): wallets always visible, clearer ownership choice`

### Task 6: Tujuan transfer dan baris transfer

**Files:** `lib/features/finance/domain/transaction_selection.dart`, `lib/features/finance/domain/transaction_grouping.dart`, `finance_home_page.dart`; tests `test/transaction_selection_test.dart`, `test/transaction_tone_test.dart`.

**Interfaces:**
- `TransactionSelection.transferDestinations(wallets, userId, sourceWalletId)` → semua dompet aktif selain sumber (dompet kredit tidak ada di `list_wallets`).
- `TransactionSelection.transferDestinationGroups(...)` → `({List mine, List partner})`: `mine` = milik sendiri atau bersama; `partner` = pribadi milik orang lain.
- `String? transactionSubtitle(Map row)`: transfer dengan `counterpart_name` → `DEBIT`: "Ke <nama> · <counterpart_wallet_name>"; `CREDIT`: "Masuk dari <nama> · <counterpart_wallet_name>"; transfer antar dompet sendiri → "<dompet> → <tujuan>"; lainnya `wallet_name`. `transactionTitle` transfer tanpa keterangan → "Transfer". Nada nominal transfer tetap netral (uang tetap di dalam keluarga).
- Dropdown tujuan: header nonaktif "Dompetku" / "Dompet pasangan"; tujuan dompet pasangan menampilkan petunjuk "Transfer ke dompet pasangan terlihat oleh kalian berdua."

- [ ] Unit test gagal (grouping, subtitle, judul) + widget test (dropdown berkelompok, baris transfer) → implementasi → PASS → **Commit** `feat(app): transfer to partner wallets`

### Task 7: Catatan offline-first + verifikasi akhir

- Tambah catatan ke Global Constraints `docs/superpowers/plans/2026-11-30-offline-first.md`.
- `flutter.bat analyze`, `flutter.bat test`, `npx supabase db reset && npx supabase test db`; review `git diff main...feat/privacy`. **Commit** `docs: offline-first note for privacy package`
