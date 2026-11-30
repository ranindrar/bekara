begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(17);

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

-- Wallets are always visible to household members. An old client (APK 0.1.0) may still send
-- partnerVisible=false; the request is accepted but no longer hides anything.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000001', true);
select lives_ok($test$
  select public.create_wallet(jsonb_build_object('name', 'Tabungan Rahasia', 'walletType', 'SAVING',
    'openingBalance', '700', 'isShared', false, 'partnerVisible', false))
$test$, 'old client can still send partnerVisible=false');
select public.create_wallet(jsonb_build_object('name', 'Dompet Terbuka', 'walletType', 'CASH',
  'openingBalance', '200', 'isShared', false));
select public.create_wallet(jsonb_build_object('name', 'Kas Bersama', 'walletType', 'BANK_ACCOUNT',
  'openingBalance', '100', 'isShared', true, 'acceptsHouseholdTransfer', true));

select is((select count(*)::int from jsonb_array_elements(public.list_wallets())), 3,
  'owner lists all own wallets');
select is((select (e->>'partnerVisible')::boolean from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Tabungan Rahasia'), true, 'list_wallets reports every wallet as visible');
select is((public.dashboard_summary()->>'totalBalance')::numeric, 1000::numeric,
  'owner total balance includes all wallets');

select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '51000000-0000-0000-0000-000000000001',
  'walletId', (select id from public.wallets where name = 'Tabungan Rahasia'),
  'categoryId', (select id from public.categories where household_id = '50000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' limit 1),
  'kind', 'EXPENSE', 'amount', '50', 'description', 'Belanja bersama dari tabungan',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));

-- Partner view through RPCs: the partner_visible=false wallet is still visible everywhere.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000002', true);
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Tabungan Rahasia'), 1, 'partner lists wallet with partner_visible=false');
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Dompet Terbuka'), 1, 'partner lists private wallet');
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Kas Bersama'), 1, 'partner lists shared wallet');
select is((public.dashboard_summary()->>'totalBalance')::numeric, 950::numeric,
  'partner total balance includes every wallet');
select is((public.forecast_summary()->>'cashBalance')::numeric, 950::numeric,
  'partner forecast includes every wallet');
select is((select e->>'wallet_name' from jsonb_array_elements(public.list_transactions(50)) e
  where e->>'description' = 'Belanja bersama dari tabungan'), 'Tabungan Rahasia',
  'household transaction shows the wallet name');
select ok(position('Tabungan Rahasia' in public.export_my_data()::text) > 0,
  'partner export includes the wallet');
select ok(not exists (
  select 1 from jsonb_array_elements(public.sync_changes(0, 200)->'changes') c
  where c->>'entity' = 'WALLET' and c->>'operation' = 'TOMBSTONE'
), 'partner sync feed sends no wallet tombstones');
select throws_ok($test$
  select public.update_wallet((select id from public.wallets where name = 'Tabungan Rahasia'), 1,
    '{"name": "Diubah"}'::jsonb)
$test$, 'P0001', 'FORBIDDEN', 'partner cannot change the owner wallet');

-- Partner view through direct table access (RLS).
set local role authenticated;
select is((select count(*)::int from public.wallets where name = 'Tabungan Rahasia'), 1,
  'RLS shows partner_visible=false wallet row to partner');
select is((select count(*)::int from public.wallet_balances where name = 'Tabungan Rahasia'), 1,
  'RLS shows its balance to partner');
reset role;
set local role postgres;

-- An old client toggling the eye icon changes nothing for the partner.
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000001', true);
select lives_ok($test$
  select public.update_wallet((select id from public.wallets where name = 'Dompet Terbuka'),
    (select version from public.wallets where name = 'Dompet Terbuka'), '{"partnerVisible": false}'::jsonb)
$test$, 'old client can still call update_wallet with partnerVisible');
select set_config('request.jwt.claim.sub', '50000000-0000-0000-0000-000000000002', true);
select is((select count(*)::int from jsonb_array_elements(public.list_wallets()) e
  where e->>'name' = 'Dompet Terbuka'), 1, 'wallet stays visible after an old-client hide');

select * from finish();
rollback;
