begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(10);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('60000000-0000-0000-0000-000000000001', 'hints-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('60000000-0000-0000-0000-000000000002', 'hints-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('60000000-0000-0000-0000-000000000010', 'Rumah Saran',
  '60000000-0000-0000-0000-000000000001', 25);
insert into public.household_members(household_id, user_id, role, status)
values
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');

select ok(not has_function_privilege('anon', 'public.my_description_hints(date)', 'EXECUTE'),
  'anon cannot read description hints');
select ok(has_function_privilege('authenticated', 'public.my_description_hints(date)', 'EXECUTE'),
  'authenticated can read description hints');

create temporary table hint_expense_category as
  select id from public.categories where household_id = '60000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' limit 1;
grant select on hint_expense_category to authenticated;

-- Owner: two identical expenses, one reversed expense, one transfer, one without description.
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000001', true);
select public.create_wallet(jsonb_build_object('name', 'BCA Pemilik', 'walletType', 'BANK_ACCOUNT',
  'openingBalance', '1000', 'isShared', false));
select public.create_wallet(jsonb_build_object('name', 'Tunai Pemilik', 'walletType', 'CASH',
  'openingBalance', '0', 'isShared', false));
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-00000000000' || n,
  'walletId', (select id from public.wallets where name = 'BCA Pemilik'),
  'categoryId', (select id from hint_expense_category),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Indomaret',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'))
from generate_series(1, 2) n;
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000003',
  'walletId', (select id from public.wallets where name = 'BCA Pemilik'),
  'categoryId', (select id from hint_expense_category),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Salah catat',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
select public.reverse_transaction(
  (select id from public.transaction_aggregates where description = 'Salah catat'),
  current_date, 'test', '61000000-0000-0000-0000-000000000004');
select public.post_transfer(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000005',
  'sourceWalletId', (select id from public.wallets where name = 'BCA Pemilik'),
  'destinationWalletId', (select id from public.wallets where name = 'Tunai Pemilik'),
  'amount', '5', 'description', 'Tarik tunai', 'transactionDate', current_date));
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000006',
  'walletId', (select id from public.wallets where name = 'BCA Pemilik'),
  'categoryId', (select id from hint_expense_category),
  'kind', 'EXPENSE', 'amount', '10', 'description', '',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));

-- Partner: a household-visible expense with the same description.
select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000002', true);
select public.create_wallet(jsonb_build_object('name', 'Dana Pasangan', 'walletType', 'CASH',
  'openingBalance', '1000', 'isShared', false));
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '61000000-0000-0000-0000-000000000007',
  'walletId', (select id from public.wallets where name = 'Dana Pasangan'),
  'categoryId', (select id from hint_expense_category),
  'kind', 'EXPENSE', 'amount', '10', 'description', 'Indomaret',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));

select is(jsonb_array_length(public.my_description_hints()), 1,
  'partner sees only their own transaction');
select is((select e->>'walletId' from jsonb_array_elements(public.my_description_hints()) e),
  (select id::text from public.wallets where name = 'Dana Pasangan'),
  'partner hint uses partner wallet');

select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000001', true);
select is(jsonb_array_length(public.my_description_hints()), 1,
  'owner gets one grouped hint, without partner, reversed, transfer or blank rows');
select is((select (e->>'useCount')::int from jsonb_array_elements(public.my_description_hints()) e),
  2, 'identical expenses are counted together');
select is((select e->>'description' from jsonb_array_elements(public.my_description_hints()) e),
  'Indomaret', 'hint carries the raw description');
select is((select e->>'walletId' from jsonb_array_elements(public.my_description_hints()) e),
  (select id::text from public.wallets where name = 'BCA Pemilik'),
  'owner hint uses owner wallet');
select is((select e->>'lastUsed' from jsonb_array_elements(public.my_description_hints()) e),
  current_date::text, 'hint carries the last used date');
select is(public.my_description_hints(current_date + 1), '[]'::jsonb,
  'transactions before since_date are excluded');

select * from finish();
rollback;
