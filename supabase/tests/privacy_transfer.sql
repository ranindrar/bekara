begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(19);

-- Household A: Randy (owner) and Sari (partner). Household B: a stranger.
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('60000000-0000-0000-0000-000000000001', 'privacy-randy@example.test',
    '{"display_name":"Randy"}', false, false, now(), now()),
  ('60000000-0000-0000-0000-000000000002', 'privacy-sari@example.test',
    '{"display_name":"Sari"}', false, false, now(), now()),
  ('60000000-0000-0000-0000-000000000003', 'privacy-other@example.test',
    '{"display_name":"Orang Lain"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values
  ('60000000-0000-0000-0000-000000000010', 'Rumah Transparan', '60000000-0000-0000-0000-000000000001', 1),
  ('60000000-0000-0000-0000-000000000011', 'Rumah Lain', '60000000-0000-0000-0000-000000000003', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE'),
  ('60000000-0000-0000-0000-000000000011', '60000000-0000-0000-0000-000000000003', 'OWNER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values
  ('60000000-0000-0000-0000-000000000020', '60000000-0000-0000-0000-000000000010',
    '60000000-0000-0000-0000-000000000001', 'BCA', 'BANK_ACCOUNT', 1000, false, false,
    '60000000-0000-0000-0000-000000000001'),
  ('60000000-0000-0000-0000-000000000022', '60000000-0000-0000-0000-000000000011',
    '60000000-0000-0000-0000-000000000003', 'Bank Lain', 'BANK_ACCOUNT', 0, false, true,
    '60000000-0000-0000-0000-000000000003');

-- ---------- Private transactions are always summaries ----------
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000001', true);

select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000001',
  'walletId', '60000000-0000-0000-0000-000000000020',
  'categoryId', (select id from public.categories where household_id = '60000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'kind', 'EXPENSE', 'amount', '250', 'description', 'Kado rahasia',
  'transactionDate', current_date, 'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_FULL'));
select is((select privacy::text from public.transaction_aggregates where description = 'Kado rahasia'),
  'PRIVATE_SUMMARY', 'new PRIVATE_FULL input is stored as summary');

select public.create_credit_account(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000002',
  'accountType', 'CREDIT_CARD', 'scope', 'PRIVATE', 'providerName', 'KartuRandy',
  'accountName', 'Kartu Randy', 'creditLimit', '5000',
  'openingLiability', '0', 'statementDay', '8', 'dueDay', '20'));
select public.post_credit_purchase(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000003',
  'accountId', (select id from public.credit_accounts where provider_name = 'KartuRandy'),
  'categoryId', (select id from public.categories where household_id = '60000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'principal', '300', 'financingCost', '0', 'tenor', 1,
  'description', 'Belanja kartu pribadi', 'transactionDate', current_date,
  'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_FULL'));
select is((select privacy::text from public.credit_purchases where description = 'Belanja kartu pribadi')
    || '/' || (select privacy::text from public.transaction_aggregates where description = 'Belanja kartu pribadi'),
  'PRIVATE_SUMMARY/PRIVATE_SUMMARY', 'credit purchase PRIVATE_FULL is stored as summary');

-- A legacy PRIVATE_FULL row (written before the migration) is simulated by bypassing the trigger.
alter table public.transaction_aggregates disable trigger coerce_private_full;
insert into public.transaction_aggregates(id, household_id, owner_id, kind, transaction_date, scope, privacy,
  description, client_reference_id, created_by)
values ('61000000-0000-0000-0000-000000000009', '60000000-0000-0000-0000-000000000010',
  '60000000-0000-0000-0000-000000000001', 'EXPENSE', current_date, 'PRIVATE', 'PRIVATE_FULL',
  'Rahasia lama', gen_random_uuid(), '60000000-0000-0000-0000-000000000001');
insert into public.ledger_entries(aggregate_id, wallet_id, category_id, direction, amount)
values ('61000000-0000-0000-0000-000000000009', '60000000-0000-0000-0000-000000000020',
  (select id from public.categories where household_id = '60000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1), 'DEBIT', 77);
alter table public.transaction_aggregates enable trigger coerce_private_full;

select is(public.convert_private_full() >= 1, true, 'conversion reports legacy rows');
select is((select privacy::text from public.transaction_aggregates where id = '61000000-0000-0000-0000-000000000009'),
  'PRIVATE_SUMMARY', 'legacy PRIVATE_FULL row becomes summary');

-- Partner view: amount and date only.
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000002', true);
select is((select e->>'amount' from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'id' = '61000000-0000-0000-0000-000000000009'), '77.00', 'partner sees legacy private amount');
select is((select count(*)::int from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'amount' = '250.00' and e->>'transaction_date' = current_date::text), 1,
  'partner sees private amount and date');
select is((select jsonb_build_array(e->'description', e->'category_name', e->'wallet_name')
  from jsonb_array_elements(public.list_transactions(50)) e where e->>'amount' = '250.00'),
  '[null, null, null]'::jsonb, 'partner sees no description, category, or wallet');
select is((select e->>'wallet_name' from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'amount' = '300.00'), 'Kredit pribadi', 'private credit purchase stays "Kredit pribadi" for partner');



-- ---------- Transfers to the partner's wallets ----------
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, partner_visible, created_by)
values
  ('60000000-0000-0000-0000-000000000021', '60000000-0000-0000-0000-000000000010',
    '60000000-0000-0000-0000-000000000002', 'Mandiri Sari', 'BANK_ACCOUNT', 0, false, false, false,
    '60000000-0000-0000-0000-000000000002'),
  ('60000000-0000-0000-0000-000000000023', '60000000-0000-0000-0000-000000000010',
    '60000000-0000-0000-0000-000000000001', 'Dana Darurat', 'SAVING', 0, false, false, true,
    '60000000-0000-0000-0000-000000000001');

select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000001', true);
select lives_ok($test$
  select public.post_transfer(jsonb_build_object(
    'clientReferenceId', '62000000-0000-0000-0000-000000000001',
    'sourceWalletId', '60000000-0000-0000-0000-000000000020',
    'destinationWalletId', '60000000-0000-0000-0000-000000000021',
    'amount', '100', 'description', 'Uang belanja Sari', 'transactionDate', current_date))
$test$, 'transfer to partner private wallet is accepted');
select is((select scope::text || '/' || privacy::text from public.transaction_aggregates
  where description = 'Uang belanja Sari'), 'HOUSEHOLD/HOUSEHOLD_VISIBLE',
  'cross-owner transfer is stored household-visible');
select is((select balance from public.wallet_balances where id = '60000000-0000-0000-0000-000000000021'),
  100::numeric, 'partner wallet receives the money');
select is((select count(*)::int from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'description' = 'Uang belanja Sari'), 1, 'sender sees exactly one row');
select is((select jsonb_build_array(e->>'direction', e->>'wallet_name', e->>'counterpart_name',
    e->>'counterpart_wallet_name')
  from jsonb_array_elements(public.list_transactions(50)) e where e->>'description' = 'Uang belanja Sari'),
  '["DEBIT", "BCA", "Sari", "Mandiri Sari"]'::jsonb, 'sender row: outgoing to Sari, Mandiri Sari');

select public.post_transfer(jsonb_build_object(
  'clientReferenceId', '62000000-0000-0000-0000-000000000002',
  'sourceWalletId', '60000000-0000-0000-0000-000000000020',
  'destinationWalletId', '60000000-0000-0000-0000-000000000023',
  'amount', '10', 'description', 'Sisihkan darurat', 'transactionDate', current_date));
select is((select jsonb_build_array(e->>'direction', e->>'counterpart_name', e->>'counterpart_wallet_name')
  from jsonb_array_elements(public.list_transactions(50)) e where e->>'description' = 'Sisihkan darurat'),
  '["DEBIT", null, "Dana Darurat"]'::jsonb, 'own-wallet transfer has no counterpart person');

select throws_ok($test$
  select public.post_transfer(jsonb_build_object(
    'clientReferenceId', '62000000-0000-0000-0000-000000000003',
    'sourceWalletId', '60000000-0000-0000-0000-000000000020',
    'destinationWalletId', '60000000-0000-0000-0000-000000000022',
    'amount', '5', 'transactionDate', current_date))
$test$, 'P0001', 'NOT_FOUND: wallet', 'transfer to a wallet in another household is rejected');
select throws_ok($test$
  select public.post_transfer(jsonb_build_object(
    'clientReferenceId', '62000000-0000-0000-0000-000000000004',
    'sourceWalletId', '60000000-0000-0000-0000-000000000020',
    'destinationWalletId', (select wallet_id from public.credit_accounts where provider_name = 'KartuRandy'),
    'amount', '5', 'transactionDate', current_date))
$test$, 'P0001', 'FORBIDDEN: credit wallet', 'transfer to a credit wallet is rejected');

-- Receiver side.
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000002', true);
select is((select count(*)::int from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'description' = 'Uang belanja Sari'), 1, 'receiver sees exactly one row');
select is((select jsonb_build_array(e->>'direction', e->>'wallet_name', e->>'counterpart_name',
    e->>'counterpart_wallet_name', e->>'amount')
  from jsonb_array_elements(public.list_transactions(50)) e where e->>'description' = 'Uang belanja Sari'),
  '["CREDIT", "Mandiri Sari", "Randy", "BCA", "100.00"]'::jsonb,
  'receiver row: incoming from Randy, BCA, full detail');

select public.post_transfer(jsonb_build_object(
  'clientReferenceId', '62000000-0000-0000-0000-000000000005',
  'sourceWalletId', '60000000-0000-0000-0000-000000000021',
  'destinationWalletId', '60000000-0000-0000-0000-000000000020',
  'amount', '40', 'description', 'Kembalian', 'transactionDate', current_date));
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000001', true);
select is((select jsonb_build_array(e->>'direction', e->>'wallet_name', e->>'counterpart_name',
    e->>'counterpart_wallet_name')
  from jsonb_array_elements(public.list_transactions(50)) e where e->>'description' = 'Kembalian'),
  '["CREDIT", "BCA", "Sari", "Mandiri Sari"]'::jsonb, 'partner transfer back shows as incoming to owner');

select * from finish();
rollback;
