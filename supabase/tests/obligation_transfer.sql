begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(20);

-- Household: Randy (owner) and Sari (partner).
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('70000000-0000-0000-0000-000000000001', 'oblig-randy@example.test', '{"display_name":"Randy"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000002', 'oblig-sari@example.test', '{"display_name":"Sari"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('70000000-0000-0000-0000-000000000010', 'Rumah Tagihan', '70000000-0000-0000-0000-000000000001', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values
  ('70000000-0000-0000-0000-000000000020', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'BCA', 'BANK_ACCOUNT', 1000, false, false, '70000000-0000-0000-0000-000000000001'),
  ('70000000-0000-0000-0000-000000000021', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000002', 'Mandiri Sari', 'BANK_ACCOUNT', 0, false, false, '70000000-0000-0000-0000-000000000002'),
  ('70000000-0000-0000-0000-000000000023', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'Dana Darurat', 'SAVING', 0, false, false, '70000000-0000-0000-0000-000000000001'),
  ('70000000-0000-0000-0000-000000000024', '70000000-0000-0000-0000-000000000010',
    '70000000-0000-0000-0000-000000000001', 'Tabungan Beku', 'SAVING', 0, false, false, '70000000-0000-0000-0000-000000000001');

select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);
select public.create_credit_account(jsonb_build_object(
  'clientReferenceId', '71000000-0000-0000-0000-000000000001',
  'accountType', 'CREDIT_CARD', 'scope', 'PRIVATE', 'providerName', 'KartuTagihan',
  'accountName', 'Kartu Tagihan', 'creditLimit', '5000',
  'openingLiability', '0', 'statementDay', '8', 'dueDay', '20'));

-- ---------- upsert validation ----------
select throws_ok($test$
  select public.upsert_recurring_obligation(jsonb_build_object(
    'kind', 'TRANSFER', 'name', 'Tabung Gagal', 'walletId', '70000000-0000-0000-0000-000000000020',
    'estimatedAmount', '100', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'))
$test$, 'P0001', 'VALIDATION_ERROR', 'upsert TRANSFER without destination is rejected');

select throws_ok($test$
  select public.upsert_recurring_obligation(jsonb_build_object(
    'kind', 'TRANSFER', 'name', 'Tabung Gagal', 'walletId', '70000000-0000-0000-0000-000000000020',
    'destinationWalletId', '70000000-0000-0000-0000-000000000020',
    'estimatedAmount', '100', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'))
$test$, 'P0001', 'VALIDATION_ERROR', 'upsert TRANSFER with destination equal to source is rejected');

select throws_ok($test$
  select public.upsert_recurring_obligation(jsonb_build_object(
    'kind', 'TRANSFER', 'name', 'Tabung Gagal', 'walletId', '70000000-0000-0000-0000-000000000020',
    'destinationWalletId', (select wallet_id from public.credit_accounts where provider_name = 'KartuTagihan'),
    'estimatedAmount', '100', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'))
$test$, 'P0001', 'FORBIDDEN: credit wallet', 'upsert TRANSFER to a credit wallet is rejected');

select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000002', true);
select throws_ok($test$
  select public.upsert_recurring_obligation(jsonb_build_object(
    'kind', 'TRANSFER', 'name', 'Sumber Orang', 'walletId', '70000000-0000-0000-0000-000000000020',
    'destinationWalletId', '70000000-0000-0000-0000-000000000021',
    'estimatedAmount', '100', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'))
$test$, 'P0001', 'FORBIDDEN', 'upsert TRANSFER from a wallet the caller does not own is rejected');
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);

select throws_ok($test$
  select public.upsert_recurring_obligation(jsonb_build_object(
    'kind', 'EXPENSE', 'name', 'Tanpa Kategori', 'walletId', '70000000-0000-0000-0000-000000000020',
    'estimatedAmount', '100', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'))
$test$, 'P0001', 'NOT_FOUND: category', 'upsert EXPENSE without category is rejected');

-- ---------- upsert TRANSFER ----------
select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'TRANSFER', 'name', 'Tabung Bulanan', 'walletId', '70000000-0000-0000-0000-000000000020',
  'destinationWalletId', '70000000-0000-0000-0000-000000000023',
  'estimatedAmount', '200', 'frequency', 'MONTHLY', 'nextDueDate', current_date,
  'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_SUMMARY'));
select is((select kind || '/' || scope::text || '/' || privacy::text || '/' || (category_id is null)::text
    || '/' || (destination_wallet_id = '70000000-0000-0000-0000-000000000023')::text
  from public.recurring_obligations where name = 'Tabung Bulanan'),
  'TRANSFER/HOUSEHOLD/HOUSEHOLD_VISIBLE/true/true', 'upsert TRANSFER forces household scope and clears category');

-- ---------- update TRANSFER -> EXPENSE ----------
select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'TRANSFER', 'name', 'Ubah Jenis', 'walletId', '70000000-0000-0000-0000-000000000020',
  'destinationWalletId', '70000000-0000-0000-0000-000000000023',
  'estimatedAmount', '30', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));
select public.upsert_recurring_obligation(jsonb_build_object(
  'id', (select id from public.recurring_obligations where name = 'Ubah Jenis'), 'expectedVersion', 1,
  'kind', 'EXPENSE', 'name', 'Ubah Jenis', 'walletId', '70000000-0000-0000-0000-000000000020',
  'categoryId', (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'estimatedAmount', '30', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));
select is((select kind || '/' || (destination_wallet_id is null)::text || '/' || (category_id is not null)::text
  from public.recurring_obligations where name = 'Ubah Jenis'),
  'EXPENSE/true/true', 'update TRANSFER to EXPENSE clears destination_wallet_id');

-- ---------- list ----------
select is((select jsonb_build_array(e->>'kind', e->>'destinationWalletId', e->>'destinationWallet',
    e->'categoryId', e->'category')
  from jsonb_array_elements(public.list_recurring_obligations()) e
  where e->>'name' = 'Tabung Bulanan' order by e->>'dueDate' limit 1),
  '["TRANSFER", "70000000-0000-0000-0000-000000000023", "Dana Darurat", null, null]'::jsonb,
  'list shows kind and destination for TRANSFER with null category');

-- ---------- confirm TRANSFER ----------
create temp table occ on commit drop as
  select o.name, (select x.id from public.obligation_occurrences x where x.obligation_id = o.id
    order by x.due_date limit 1) occurrence_id
  from public.recurring_obligations o;
grant all on occ to public;

select public.confirm_obligation_payment(jsonb_build_object(
  'occurrenceId', (select occurrence_id from occ where name = 'Tabung Bulanan'),
  'actualAmount', '200', 'transactionDate', current_date,
  'clientReferenceId', '72000000-0000-0000-0000-000000000001'));
select is((select balance from public.wallet_balances where id = '70000000-0000-0000-0000-000000000020'),
  800::numeric, 'confirm TRANSFER lowers source balance');
select is((select balance from public.wallet_balances where id = '70000000-0000-0000-0000-000000000023'),
  200::numeric, 'confirm TRANSFER raises destination balance');
select is((select status::text || '/' || (transaction_id is not null)::text from public.obligation_occurrences
  where id = (select occurrence_id from occ where name = 'Tabung Bulanan')),
  'PAID/true', 'confirm TRANSFER marks occurrence PAID with transaction id');

-- ---------- idempotent confirm ----------
create temp table ledger_before on commit drop as select count(*)::int n from public.ledger_entries;
grant all on ledger_before to public;
select is((public.confirm_obligation_payment(jsonb_build_object(
    'occurrenceId', (select occurrence_id from occ where name = 'Tabung Bulanan'),
    'actualAmount', '200', 'transactionDate', current_date,
    'clientReferenceId', '72000000-0000-0000-0000-000000000001')))->>'id',
  (select transaction_id::text from public.obligation_occurrences
    where id = (select occurrence_id from occ where name = 'Tabung Bulanan')),
  'repeat confirm with same reference returns the same transaction id');
select is((select count(*)::int from public.ledger_entries), (select n from ledger_before),
  'repeat confirm with same reference adds no ledger rows');
select throws_ok($test$
  select public.confirm_obligation_payment(jsonb_build_object(
    'occurrenceId', (select occurrence_id from occ where name = 'Tabung Bulanan'),
    'actualAmount', '200', 'transactionDate', current_date,
    'clientReferenceId', '72000000-0000-0000-0000-000000000002'))
$test$, 'P0001', 'VALIDATION_ERROR: occurrence resolved', 'confirm with a different reference after PAID is rejected');

-- ---------- confirm by non-owner of source ----------
select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'TRANSFER', 'name', 'Bayar Sari', 'walletId', '70000000-0000-0000-0000-000000000020',
  'destinationWalletId', '70000000-0000-0000-0000-000000000021',
  'estimatedAmount', '50', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));
select public.list_recurring_obligations();
insert into occ select o.name, (select x.id from public.obligation_occurrences x where x.obligation_id = o.id
    order by x.due_date limit 1)
  from public.recurring_obligations o where o.name not in (select name from occ);

select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000002', true);
select throws_ok($test$
  select public.confirm_obligation_payment(jsonb_build_object(
    'occurrenceId', (select occurrence_id from occ where name = 'Bayar Sari'),
    'actualAmount', '50', 'transactionDate', current_date,
    'clientReferenceId', '72000000-0000-0000-0000-000000000003'))
$test$, 'P0001', 'FORBIDDEN', 'confirm TRANSFER by non-owner of source is rejected');
select is((select status::text from public.obligation_occurrences
  where id = (select occurrence_id from occ where name = 'Bayar Sari')), 'PENDING',
  'occurrence stays PENDING after rejected confirm by non-owner');
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);

-- ---------- confirm TRANSFER to an inactive destination ----------
select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'TRANSFER', 'name', 'Ke Beku', 'walletId', '70000000-0000-0000-0000-000000000020',
  'destinationWalletId', '70000000-0000-0000-0000-000000000024',
  'estimatedAmount', '25', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));
select public.list_recurring_obligations();
insert into occ select o.name, (select x.id from public.obligation_occurrences x where x.obligation_id = o.id
    order by x.due_date limit 1)
  from public.recurring_obligations o where o.name not in (select name from occ);
update public.wallets set active = false where id = '70000000-0000-0000-0000-000000000024';

select throws_ok($test$
  select public.confirm_obligation_payment(jsonb_build_object(
    'occurrenceId', (select occurrence_id from occ where name = 'Ke Beku'),
    'actualAmount', '25', 'transactionDate', current_date,
    'clientReferenceId', '72000000-0000-0000-0000-000000000004'))
$test$, 'P0001', 'NOT_FOUND: wallet', 'confirm TRANSFER to an inactive destination fails');
select is((select status::text from public.obligation_occurrences
  where id = (select occurrence_id from occ where name = 'Ke Beku')), 'PENDING',
  'occurrence stays PENDING when destination is inactive');
select is((select count(*)::int from public.ledger_entries where wallet_id = '70000000-0000-0000-0000-000000000024'),
  0, 'no ledger rows when destination is inactive');

-- ---------- confirm EXPENSE unchanged ----------
select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'EXPENSE', 'name', 'Listrik', 'walletId', '70000000-0000-0000-0000-000000000020',
  'categoryId', (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'estimatedAmount', '60', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));
select public.list_recurring_obligations();
insert into occ select o.name, (select x.id from public.obligation_occurrences x where x.obligation_id = o.id
    order by x.due_date limit 1)
  from public.recurring_obligations o where o.name not in (select name from occ);
select public.confirm_obligation_payment(jsonb_build_object(
  'occurrenceId', (select occurrence_id from occ where name = 'Listrik'),
  'actualAmount', '55', 'transactionDate', current_date,
  'clientReferenceId', '72000000-0000-0000-0000-000000000005'));
select is((select balance from public.wallet_balances where id = '70000000-0000-0000-0000-000000000020'),
  745::numeric, 'confirm EXPENSE lowers wallet balance by actual amount');

select * from finish();
rollback;
