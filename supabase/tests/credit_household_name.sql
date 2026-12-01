begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(2);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('80000000-0000-0000-0000-000000000001', 'creditname-owner@example.test',
    '{"display_name":"Randy"}', false, false, now(), now()),
  ('80000000-0000-0000-0000-000000000002', 'creditname-partner@example.test',
    '{"display_name":"Sari"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('80000000-0000-0000-0000-000000000010', 'Rumah Kartu', '80000000-0000-0000-0000-000000000001', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('80000000-0000-0000-0000-000000000010', '80000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('80000000-0000-0000-0000-000000000010', '80000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');

-- Owner: one HOUSEHOLD card and one PRIVATE PayLater, one purchase each.
select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000001', true);
select public.create_credit_account(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000001',
  'accountType', 'CREDIT_CARD', 'scope', 'HOUSEHOLD', 'providerName', 'KartuKeluarga',
  'accountName', 'Kartu Keluarga', 'creditLimit', '5000',
  'openingLiability', '0', 'statementDay', '8', 'dueDay', '20'));
select public.create_credit_account(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000002',
  'accountType', 'PAYLATER', 'scope', 'PRIVATE', 'providerName', 'PayLaterRandy',
  'accountName', 'PayLater Randy', 'creditLimit', '5000',
  'openingLiability', '0', 'statementDay', '8', 'dueDay', '20'));
select public.post_credit_purchase(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000003',
  'accountId', (select id from public.credit_accounts where provider_name = 'KartuKeluarga'),
  'categoryId', (select id from public.categories where household_id = '80000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'principal', '300', 'financingCost', '0', 'tenor', 1,
  'description', 'Belanja kartu keluarga', 'transactionDate', current_date,
  'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
select public.post_credit_purchase(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000004',
  'accountId', (select id from public.credit_accounts where provider_name = 'PayLaterRandy'),
  'categoryId', (select id from public.categories where household_id = '80000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1),
  'principal', '200', 'financingCost', '0', 'tenor', 1,
  'description', 'Belanja paylater pribadi', 'transactionDate', current_date,
  'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_SUMMARY'));

-- Partner sees the household card by name and id, the private PayLater as "Kredit pribadi".
select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000002', true);
select is(
  (select jsonb_build_array(r->>'walletName', r->>'walletId')
   from (select public.sync_tx_row(purchase_aggregate_id) r from public.credit_purchases
     where description = 'Belanja kartu keluarga') x),
  (select jsonb_build_array(a.account_name, w.id::text)
   from public.credit_accounts a join public.wallets w on w.id = a.wallet_id
   where a.provider_name = 'KartuKeluarga'),
  'partner sees the household credit card name and wallet id');
select is(
  (select jsonb_build_array(r->>'walletName', r->>'walletId')
   from (select public.sync_tx_row(purchase_aggregate_id) r from public.credit_purchases
     where description = 'Belanja paylater pribadi') x),
  '["Kredit pribadi", null]'::jsonb,
  'partner sees a private PayLater purchase as "Kredit pribadi" without wallet id');

select * from finish();
rollback;
