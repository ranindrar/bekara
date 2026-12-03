begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(3);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values ('73000000-0000-0000-0000-000000000001', 'fc-randy@example.test', '{"display_name":"Randy"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('73000000-0000-0000-0000-000000000010', 'Rumah Forecast', '73000000-0000-0000-0000-000000000001', 1);
insert into public.household_members(household_id, user_id, role, status)
values ('73000000-0000-0000-0000-000000000010', '73000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values
  ('73000000-0000-0000-0000-000000000020', '73000000-0000-0000-0000-000000000010',
    '73000000-0000-0000-0000-000000000001', 'BCA', 'BANK_ACCOUNT', 1000, false, false, '73000000-0000-0000-0000-000000000001'),
  ('73000000-0000-0000-0000-000000000021', '73000000-0000-0000-0000-000000000010',
    '73000000-0000-0000-0000-000000000001', 'Dana Darurat', 'SAVING', 0, false, false, '73000000-0000-0000-0000-000000000001');

select set_config('request.jwt.claim.sub', '73000000-0000-0000-0000-000000000001', true);

create temp table base on commit drop as
  select (public.forecast_summary()->>'availableCash')::numeric as available;
grant all on base to public;

select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'TRANSFER', 'name', 'Tabung', 'walletId', '73000000-0000-0000-0000-000000000020',
  'destinationWalletId', '73000000-0000-0000-0000-000000000021',
  'estimatedAmount', '200', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));

select is((public.forecast_summary()->>'availableCash')::numeric, (select available from base),
  'PENDING TRANSFER obligation does not reduce availableCash');
select is((public.forecast_summary()->>'unbudgetedObligations')::numeric, 0::numeric,
  'PENDING TRANSFER obligation is not counted as unbudgeted obligation');

select public.upsert_recurring_obligation(jsonb_build_object(
  'kind', 'EXPENSE', 'name', 'Listrik', 'walletId', '73000000-0000-0000-0000-000000000020',
  'categoryId', (select id from public.categories where household_id = '73000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'estimatedAmount', '300', 'frequency', 'MONTHLY', 'nextDueDate', current_date, 'scope', 'HOUSEHOLD'));

select is((public.forecast_summary()->>'availableCash')::numeric, (select available from base) - 300,
  'PENDING EXPENSE obligation without budget still reduces availableCash');

select * from finish();
rollback;
