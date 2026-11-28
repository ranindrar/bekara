begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(22);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('50000000-0000-0000-0000-000000000001', 'visibility-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('50000000-0000-0000-0000-000000000002', 'visibility-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('50000000-0000-0000-0000-000000000010', 'Rumah Visibilitas',
  '50000000-0000-0000-0000-000000000001', 25);
insert into public.household_members(household_id, user_id, role, status)
values
  ('50000000-0000-0000-0000-000000000010', '50000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('50000000-0000-0000-0000-000000000010', '50000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');

-- Owner creates one hidden private wallet, one visible private wallet, and one shared wallet.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000001', true);
select lives_ok($test$
  select public.create_wallet(jsonb_build_object('name', 'Tabungan Rahasia', 'walletType', 'SAVING',
    'openingBalance', '700', 'isShared', false, 'partnerVisible', false))
$test$, 'owner creates hidden private wallet');
select public.create_wallet(jsonb_build_object('name', 'Dompet Terbuka', 'walletType', 'CASH',
  'openingBalance', '200', 'isShared', false));
select public.create_wallet(jsonb_build_object('name', 'Kas Bersama', 'walletType', 'BANK_ACCOUNT',
  'openingBalance', '100', 'isShared', true, 'acceptsHouseholdTransfer', true, 'partnerVisible', false));

select is((select partner_visible from public.wallets where name = 'Dompet Terbuka'), true,
  'private wallet is visible to partner by default');
select is((select count(*)::int from jsonb_array_elements(public.list_wallets())), 3,
  'owner still lists all own wallets');
select is((select (e->>'partnerVisible')::boolean from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Tabungan Rahasia'), false, 'list_wallets exposes partnerVisible to owner');
select is((public.dashboard_summary()->>'totalBalance')::numeric, 1000::numeric,
  'owner total balance includes hidden wallet');

-- Household-visible expense from the hidden wallet, used to check wallet-name masking.
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '51000000-0000-0000-0000-000000000001',
  'walletId', (select id from public.wallets where name = 'Tabungan Rahasia'),
  'categoryId', (select id from public.categories where household_id = '50000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' limit 1),
  'kind', 'EXPENSE', 'amount', '50', 'description', 'Belanja bersama dari tabungan',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));

-- Partner view through RPCs.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000002', true);
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Tabungan Rahasia'), 0, 'partner does not list hidden wallet');
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Dompet Terbuka'), 1, 'partner lists visible private wallet');
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Kas Bersama'), 1, 'shared wallet ignores partnerVisible=false');
select is((public.dashboard_summary()->>'totalBalance')::numeric, 300::numeric,
  'partner total balance excludes hidden wallet');
select is((public.forecast_summary()->>'cashBalance')::numeric, 300::numeric,
  'partner forecast excludes hidden wallet');
select is((select e->>'wallet_name' from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'description' = 'Belanja bersama dari tabungan'), 'Dompet pribadi',
  'household transaction masks hidden wallet name');
select ok(position('Tabungan Rahasia' in public.export_my_data()::text) = 0,
  'partner export omits hidden wallet');
select ok(not exists (
  select 1 from jsonb_array_elements(public.sync_changes(0, 200)->'changes') c
  where c->>'entity' = 'WALLET' and c->>'operation' <> 'TOMBSTONE'
    and (c->>'entityId')::uuid = (select id from public.wallets where name = 'Tabungan Rahasia')
), 'partner sync feed only tombstones hidden wallet');
select throws_ok($test$
  select public.update_wallet((select id from public.wallets where name = 'Tabungan Rahasia'), 1,
    '{"partnerVisible": true}'::jsonb)
$test$, 'P0001', 'FORBIDDEN', 'partner cannot change visibility of owner wallet');

-- Partner view through direct table access (RLS).
set local role authenticated;
select is((select count(*)::int from public.wallets where name = 'Tabungan Rahasia'), 0,
  'RLS hides hidden wallet row from partner');
select is((select count(*)::int from public.wallet_balances where name = 'Tabungan Rahasia'), 0,
  'RLS hides hidden wallet balance from partner');
select is((select count(*)::int from public.wallets where name = 'Dompet Terbuka'), 1,
  'RLS keeps visible private wallet readable');
reset role;
set local role postgres;

-- Owner reveals the wallet again; partner sees it.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000001', true);
select lives_ok($test$
  select public.update_wallet((select id from public.wallets where name = 'Tabungan Rahasia'),
    (select version from public.wallets where name = 'Tabungan Rahasia'), '{"partnerVisible": true}'::jsonb)
$test$, 'owner can reveal wallet');
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000002', true);
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Tabungan Rahasia'), 1, 'partner lists wallet after reveal');
select is((public.dashboard_summary()->>'totalBalance')::numeric, 950::numeric,
  'partner total balance includes revealed wallet');

-- Transfers are household-visible by design; a hidden source wallet is shown only as 'Dompet pribadi'.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000001', true);
select public.update_wallet((select id from public.wallets where name = 'Tabungan Rahasia'),
  (select version from public.wallets where name = 'Tabungan Rahasia'), '{"partnerVisible": false}'::jsonb);
select lives_ok($test$
  select public.post_transfer(jsonb_build_object(
    'clientReferenceId', '51000000-0000-0000-0000-000000000002',
    'sourceWalletId', (select id from public.wallets where name = 'Tabungan Rahasia'),
    'destinationWalletId', (select id from public.wallets where name = 'Kas Bersama'),
    'amount', '25', 'description', 'Setor ke kas', 'transactionDate', current_date))
$test$, 'owner transfers from hidden wallet to shared wallet');
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000002', true);
select is((select e->>'wallet_name' from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'description' = 'Setor ke kas'), 'Dompet pribadi',
  'transfer from hidden wallet masks source wallet name');

select * from finish();
rollback;
