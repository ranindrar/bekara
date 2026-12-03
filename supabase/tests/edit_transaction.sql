begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(31);

-- Household H: Adi (owner) and Bela (partner). Household X: a stranger.
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('70000000-0000-0000-0000-000000000001', 'edit-adi@example.test', '{"display_name":"Adi"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000002', 'edit-bela@example.test', '{"display_name":"Bela"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000003', 'edit-x@example.test', '{"display_name":"X"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values
  ('70000000-0000-0000-0000-000000000010', 'Rumah Ubah', '70000000-0000-0000-0000-000000000001', 1),
  ('70000000-0000-0000-0000-000000000011', 'Rumah Lain', '70000000-0000-0000-0000-000000000003', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE'),
  ('70000000-0000-0000-0000-000000000011', '70000000-0000-0000-0000-000000000003', 'OWNER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, active, created_by)
values
  ('70000000-0000-0000-0000-000000000020', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'Adi BCA', 'BANK_ACCOUNT', 1000, false, false, true,
    '70000000-0000-0000-0000-000000000001'),
  ('70000000-0000-0000-0000-000000000021', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'Adi Tunai', 'CASH', 1000, false, false, true,
    '70000000-0000-0000-0000-000000000001'),
  ('70000000-0000-0000-0000-000000000022', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000002', 'Bela BRI', 'BANK_ACCOUNT', 1000, false, false, true,
    '70000000-0000-0000-0000-000000000002'),
  ('70000000-0000-0000-0000-000000000023', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'Adi Lama', 'CASH', 1000, false, false, true,
    '70000000-0000-0000-0000-000000000001'),
  ('70000000-0000-0000-0000-000000000024', '70000000-0000-0000-0000-000000000011',
    '70000000-0000-0000-0000-000000000003', 'Bank X', 'BANK_ACCOUNT', 0, false, false, true,
    '70000000-0000-0000-0000-000000000003');

create temporary table ids(name text primary key, id uuid) on commit drop;
grant all on ids to public;
insert into ids select 'food', id from public.categories
  where household_id = '70000000-0000-0000-0000-000000000010' and scope = 'HOUSEHOLD'
    and direction = 'EXPENSE' and name = 'Makanan' limit 1;
insert into ids select 'transport', id from public.categories
  where household_id = '70000000-0000-0000-0000-000000000010' and scope = 'HOUSEHOLD'
    and direction = 'EXPENSE' and name = 'Transportasi' limit 1;
insert into ids select 'income', id from public.categories
  where household_id = '70000000-0000-0000-0000-000000000010' and scope = 'HOUSEHOLD'
    and direction = 'INCOME' limit 1;

-- Adi records a household expense (100, 2026-11-30) and a private one.
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '71000000-0000-0000-0000-000000000001',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '100', 'description', 'Makan siang',
  'transactionDate', '2026-11-30', 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'lunch', id from public.transaction_aggregates where description = 'Makan siang';
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '71000000-0000-0000-0000-000000000002',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '50', 'description', 'Rahasia Adi',
  'transactionDate', '2026-11-30', 'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_SUMMARY'));
insert into ids select 'secret', id from public.transaction_aggregates where description = 'Rahasia Adi';
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '71000000-0000-0000-0000-000000000003',
  'walletId', '70000000-0000-0000-0000-000000000023', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '30', 'description', 'Pakai dompet lama',
  'transactionDate', '2026-11-29', 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'old_wallet_tx', id from public.transaction_aggregates where description = 'Pakai dompet lama';
update public.wallets set active = false where id = '70000000-0000-0000-0000-000000000023';
insert into public.transaction_attachments(household_id, transaction_id, object_key, original_name,
  content_type, file_size, created_by)
values ('70000000-0000-0000-0000-000000000010', (select id from ids where name = 'lunch'),
  '70000000-0000-0000-0000-000000000010/70000000-0000-0000-0000-000000000001/struk.jpg',
  'struk.jpg', 'image/jpeg', 100, '70000000-0000-0000-0000-000000000001');

-- ---------- Edit amount, date, wallet, category; empty reason ----------
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000001',
  'transactionId', (select id from ids where name = 'lunch'),
  'correctedAmount', '80', 'reason', '', 'description', '',
  'transactionDate', '2026-12-02', 'correctionDate', '2026-12-02',
  'walletId', '70000000-0000-0000-0000-000000000021',
  'categoryId', (select id from ids where name = 'transport')));
insert into ids select 'lunch_rev', id from public.transaction_aggregates
  where reversal_of_id = (select id from ids where name = 'lunch');
insert into ids select 'lunch_new', id from public.transaction_aggregates
  where correction_of_id = (select id from ids where name = 'lunch');

select is((select a.transaction_date::text || '/' || e.amount::text
    from public.transaction_aggregates a join public.ledger_entries e on e.aggregate_id = a.id
    where a.id = (select id from ids where name = 'lunch_new')),
  '2026-12-02/80.00', 'replacement has the new amount on the new date');
select is((select transaction_date::text from public.transaction_aggregates
    where id = (select id from ids where name = 'lunch_rev')),
  '2026-11-30', 'reversal stays on the original date');
select is((select coalesce(sum(case e.direction when 'CREDIT' then e.amount else -e.amount end), 0)
    from public.transaction_aggregates a join public.ledger_entries e on e.aggregate_id = a.id
    where a.household_id = '70000000-0000-0000-0000-000000000010' and a.transaction_date = '2026-11-30'
      and a.id in ((select id from ids where name = 'lunch'), (select id from ids where name = 'lunch_rev'))),
  0::numeric, 'the original day nets to zero');
select is((select balance from public.wallet_balances where id = '70000000-0000-0000-0000-000000000020'),
  950::numeric, 'old wallet gets the money back (only the private 50 remains)');
select is((select balance from public.wallet_balances where id = '70000000-0000-0000-0000-000000000021'),
  920::numeric, 'new wallet is charged 80');
select is((select category_id from public.ledger_entries
    where aggregate_id = (select id from ids where name = 'lunch_new')),
  (select id from ids where name = 'transport'), 'category change applied');
select is((select description from public.transaction_aggregates
    where id = (select id from ids where name = 'lunch_rev')),
  null, 'empty reason is accepted and the reversal has no reason');
select is((select description from public.transaction_aggregates
    where id = (select id from ids where name = 'lunch_new')),
  'Makan siang', 'empty description keeps the old one');
select is((select before_value->>'amount' || '/' || (before_value->>'transactionDate')
    from public.audit_logs where entity_id = (select id from ids where name = 'lunch')
      and action = 'CORRECT'),
  '100.00/2026-11-30', 'audit keeps the old amount and date');
select is((select transaction_id from public.transaction_attachments where original_name = 'struk.jpg'),
  (select id from ids where name = 'lunch_new'), 'attachment follows the replacement');

-- ---------- Idempotent resend ----------
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000001',
  'transactionId', (select id from ids where name = 'lunch'),
  'correctedAmount', '80', 'reason', '', 'description', '',
  'transactionDate', '2026-12-02', 'correctionDate', '2026-12-02',
  'walletId', '70000000-0000-0000-0000-000000000021',
  'categoryId', (select id from ids where name = 'transport')));
select is((select count(*)::int from public.transaction_aggregates
    where reversal_of_id = (select id from ids where name = 'lunch')),
  1, 'resending the same edit does not reverse twice');

-- ---------- Partner edits a household transaction ----------
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000002', true);
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000002', 'transactionId', %L,
  'correctedAmount', '70', 'walletId', '70000000-0000-0000-0000-000000000022'))$q$,
  (select id from ids where name = 'lunch_new')),
  'P0001', 'FORBIDDEN: wallet', 'partner cannot move it to the partner''s own wallet');
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000003',
  'transactionId', (select id from ids where name = 'lunch_new'),
  'correctedAmount', '70', 'transactionDate', '2026-12-02', 'correctionDate', '2026-12-02'));
select is((select owner_id::text || '/' || created_by::text from public.transaction_aggregates
    where correction_of_id = (select id from ids where name = 'lunch_new')),
  '70000000-0000-0000-0000-000000000001/70000000-0000-0000-0000-000000000002',
  'owner stays Adi, Bela is recorded as the editor');
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000004', 'transactionId', %L,
  'correctedAmount', '10'))$q$, (select id from ids where name = 'secret')),
  'P0001', 'FORBIDDEN', 'partner cannot edit a private transaction');

-- ---------- Validation of new wallet / category ----------
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000005', 'transactionId', %L,
  'correctedAmount', '10', 'walletId', '70000000-0000-0000-0000-000000000024'))$q$,
  (select id from ids where name = 'secret')),
  'P0001', 'NOT_FOUND: wallet', 'wallet of another household is refused');
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000006', 'transactionId', %L,
  'correctedAmount', '10', 'walletId', '70000000-0000-0000-0000-000000000023'))$q$,
  (select id from ids where name = 'secret')),
  'P0001', 'WALLET_INACTIVE', 'moving to an inactive wallet is refused');
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000007', 'transactionId', %L,
  'correctedAmount', '10', 'categoryId', %L))$q$,
  (select id from ids where name = 'secret'), (select id from ids where name = 'income')),
  'P0001', 'VALIDATION_ERROR: category', 'income category on an expense is refused');
select lives_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000008', 'transactionId', %L,
  'correctedAmount', '35', 'walletId', '70000000-0000-0000-0000-000000000023'))$q$,
  (select id from ids where name = 'old_wallet_tx')),
  'unchanged inactive wallet can still be edited');

-- ---------- Delete ----------
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000009',
  'transactionId', (select id from ids where name = 'secret'), 'correctedAmount', '0'));
select is((select status::text || '/' || (select count(*) from public.transaction_aggregates
      where correction_of_id = (select id from ids where name = 'secret'))::text
    from public.transaction_aggregates where id = (select id from ids where name = 'secret')),
  'REVERSED/0', 'delete reverses without a replacement');

-- ---------- Bill payments are refused ----------
insert into public.transaction_aggregates(id, household_id, owner_id, kind, transaction_date, scope, privacy,
  description, client_reference_id, created_by)
values ('73000000-0000-0000-0000-000000000001', '70000000-0000-0000-0000-000000000010',
  '70000000-0000-0000-0000-000000000001', 'BILL_PAYMENT', '2026-11-30', 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE',
  'Bayar kartu', gen_random_uuid(), '70000000-0000-0000-0000-000000000001');
insert into public.ledger_entries(aggregate_id, wallet_id, direction, amount)
values ('73000000-0000-0000-0000-000000000001', '70000000-0000-0000-0000-000000000020', 'DEBIT', 10);
select throws_ok($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000010',
  'transactionId', '73000000-0000-0000-0000-000000000001', 'correctedAmount', '5'))$q$,
  'P0001', 'VALIDATION_ERROR', 'bill payments cannot be edited here');

-- ---------- Credit purchases are refused ----------
select public.create_credit_account(jsonb_build_object(
  'clientReferenceId', '74000000-0000-0000-0000-000000000001',
  'accountType', 'CREDIT_CARD', 'scope', 'HOUSEHOLD', 'providerName', 'KartuAdi',
  'accountName', 'Kartu Adi', 'creditLimit', '5000',
  'openingLiability', '0', 'statementDay', '8', 'dueDay', '20'));
select public.post_credit_purchase(jsonb_build_object(
  'clientReferenceId', '74000000-0000-0000-0000-000000000002',
  'accountId', (select id from public.credit_accounts where provider_name = 'KartuAdi'),
  'categoryId', (select id from ids where name = 'food'),
  'principal', '300', 'financingCost', '30', 'tenor', 3,
  'description', 'Kulkas cicilan', 'transactionDate', '2026-11-30',
  'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000012', 'transactionId', %L,
  'correctedAmount', '250', 'walletId', '70000000-0000-0000-0000-000000000020'))$q$,
  (select purchase_aggregate_id from public.credit_purchases where description = 'Kulkas cicilan')),
  'P0001', 'VALIDATION_ERROR: credit', 'a credit purchase cannot be edited or moved to cash');
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000013', 'transactionId', %L,
  'correctedAmount', '0'))$q$,
  (select fee_aggregate_id from public.credit_purchases where description = 'Kulkas cicilan')),
  'P0001', 'VALIDATION_ERROR: credit', 'its financing fee cannot be deleted here');

-- ---------- Legacy 0.1.0 payload ----------
select lives_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '72000000-0000-0000-0000-000000000011', 'transactionId', %L,
  'correctedAmount', '33', 'reason', 'Salah ketik', 'description', '',
  'correctionDate', '2026-11-29', 'walletId', '', 'categoryId', ''))$q$,
  -- the edit above replaced it; the legacy app edits the newest replacement
  (select id from public.transaction_aggregates
    where correction_of_id = (select id from ids where name = 'old_wallet_tx'))),
  'legacy payload is still accepted');
select is((select transaction_date::text from public.transaction_aggregates
    where client_reference_id is not null and description = 'Pakai dompet lama' and status = 'POSTED'),
  '2026-11-29', 'legacy correctionDate is used as the replacement date');


-- ---------- Date guard (replacement may not be later than today + 1) ----------
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000001',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Guard satu',
  'transactionDate', (current_date - 2)::text, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'guard1', id from public.transaction_aggregates where description = 'Guard satu';
select throws_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000011', 'transactionId', %L,
  'correctedAmount', '20', 'transactionDate', %L))$q$,
  (select id from ids where name = 'guard1'), (current_date + 30)::text),
  'P0001', 'VALIDATION_ERROR: date', 'today + 30 is rejected');
select lives_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000012', 'transactionId', %L,
  'correctedAmount', '20', 'transactionDate', %L))$q$,
  (select id from ids where name = 'guard1'), current_date::text),
  'today is accepted');
select is((select a.transaction_date from public.transaction_aggregates a
    where a.correction_of_id = (select id from ids where name = 'guard1')),
  current_date, 'the replacement is dated today');
select is((select transaction_date from public.transaction_aggregates
    where reversal_of_id = (select id from ids where name = 'guard1')),
  current_date - 2, 'reversal stays on the original date');

select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000002',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Guard dua',
  'transactionDate', (current_date - 2)::text, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'guard2', id from public.transaction_aggregates where description = 'Guard dua';
select lives_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000013', 'transactionId', %L,
  'correctedAmount', '15', 'transactionDate', %L))$q$,
  (select id from ids where name = 'guard2'), (current_date - 1)::text),
  'yesterday is accepted');

select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000003',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Guard tiga',
  'transactionDate', (current_date - 2)::text, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'guard3', id from public.transaction_aggregates where description = 'Guard tiga';
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000014', 'transactionId', (select id from ids where name = 'guard3'),
  'correctedAmount', '12'));
select is((select a.transaction_date from public.transaction_aggregates a
    where a.correction_of_id = (select id from ids where name = 'guard3')),
  current_date - 2, 'a payload without date keeps the original date');

select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000004',
  'walletId', '70000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Guard empat',
  'transactionDate', (current_date - 2)::text, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
insert into ids select 'guard4', id from public.transaction_aggregates where description = 'Guard empat';
select lives_ok(format($q$select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '75000000-0000-0000-0000-000000000015', 'transactionId', %L,
  'correctedAmount', '0', 'transactionDate', %L))$q$,
  (select id from ids where name = 'guard4'), (current_date + 30)::text),
  'delete (amount 0) does not check the date');

select * from finish();
rollback;
