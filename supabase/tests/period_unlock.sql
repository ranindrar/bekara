begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(9);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('70000000-0000-0000-0000-000000000001', 'unlock-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000002', 'unlock-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('70000000-0000-0000-0000-000000000010', 'Rumah Tanpa Kunci',
  '70000000-0000-0000-0000-000000000001', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values ('70000000-0000-0000-0000-000000000020', '70000000-0000-0000-0000-000000000010',
  '70000000-0000-0000-0000-000000000001', 'Kas', 'CASH', 1000, true, true,
  '70000000-0000-0000-0000-000000000001');

select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);

-- The household period that contains a date 90 days ago is due for auto-lock.
select public.ensure_financial_period('70000000-0000-0000-0000-000000000010',
  '70000000-0000-0000-0000-000000000001', 'HOUSEHOLD', current_date - 90);
update public.financial_periods set auto_lock_on = current_date - 1
  where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD'
    and current_date - 90 between start_date and end_date;

select lives_ok($test$
  select public.post_transaction(jsonb_build_object(
    'clientReferenceId', '71000000-0000-0000-0000-000000000001',
    'walletId', '70000000-0000-0000-0000-000000000020',
    'categoryId', (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
      and scope = 'HOUSEHOLD' and direction = 'EXPENSE' limit 1),
    'kind', 'EXPENSE', 'amount', '50', 'description', 'Belanja lama',
    'transactionDate', current_date - 90, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'))
$test$, 'transaction dated in a past-due period is accepted');

select is((select status::text from public.financial_periods
  where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD'
    and current_date - 90 between start_date and end_date), 'OPEN', 'period stays OPEN after insert');

select throws_like($test$
  select public.lock_period((select id from public.financial_periods
    where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD' limit 1))
$test$, '%FEATURE_REMOVED%', 'lock_period raises FEATURE_REMOVED');
select throws_like($test$
  select public.review_period((select id from public.financial_periods
    where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD' limit 1))
$test$, '%FEATURE_REMOVED%', 'review_period raises FEATURE_REMOVED');

select lives_ok($test$ select public.list_periods() $test$, 'list_periods still works');
select is((select count(*)::int from public.financial_periods
  where household_id = '70000000-0000-0000-0000-000000000010' and status <> 'OPEN'), 0,
  'list_periods does not auto-lock past periods');

select lives_ok($test$
  select public.correct_transaction(jsonb_build_object(
    'clientReferenceId', '71000000-0000-0000-0000-000000000002',
    'transactionId', (select id from public.transaction_aggregates where description = 'Belanja lama'),
    'correctedAmount', '45', 'reason', 'Salah ketik', 'correctionDate', current_date - 90))
$test$, 'old transaction can be corrected');

-- A period left LOCKED by an older server still accepts budgets.
update public.financial_periods set status = 'LOCKED', locked_at = now()
  where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD'
    and current_date - 90 between start_date and end_date;
select lives_ok($test$
  select public.upsert_budget(jsonb_build_object(
    'periodId', (select id from public.financial_periods
      where household_id = '70000000-0000-0000-0000-000000000010' and period_type = 'HOUSEHOLD'
        and current_date - 90 between start_date and end_date),
    'categoryId', (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
      and scope = 'HOUSEHOLD' and direction = 'EXPENSE' limit 1),
    'scope', 'HOUSEHOLD', 'amount', '500'))
$test$, 'budget for a formerly LOCKED period is accepted');

select is(public.auto_lock_due_periods(), 0, 'auto_lock_due_periods does nothing');

select * from finish();
rollback;
