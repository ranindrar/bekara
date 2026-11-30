begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(27);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('70000000-0000-0000-0000-000000000001', 'period-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000002', 'period-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now()),
  ('70000000-0000-0000-0000-000000000003', 'period-outsider@example.test',
    '{"display_name":"Orang Lain"}', false, false, now(), now());
insert into public.households(id, name, timezone, owner_id, reporting_start_day)
values ('70000000-0000-0000-0000-000000000010', 'Rumah Periode', 'UTC',
  '70000000-0000-0000-0000-000000000001', 25);
insert into public.household_members(household_id, user_id, role, status)
values
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');

-- Periods exist with the old start day (25), 3 months forward.
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000001', true);
select public.generate_periods();

create temp table fixture as
select
  (select p.id from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
      and current_date between p.start_date and p.end_date) as current_id,
  (select p.start_date from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
      and current_date between p.start_date and p.end_date) as current_start,
  (select p.end_date from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
      and current_date between p.start_date and p.end_date) as current_end,
  (select p.id from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
      and p.start_date > current_date order by p.start_date offset 1 limit 1) as future_id,
  (select p.start_date from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
      and p.start_date > current_date order by p.start_date offset 1 limit 1) as future_start,
  (select max(p.end_date) from public.financial_periods p
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD') as old_horizon,
  (select p.end_date from public.financial_periods p
    join public.household_members m on m.id = p.member_id
    where m.user_id = '70000000-0000-0000-0000-000000000002' and p.period_type = 'PERSONAL'
      and current_date between p.start_date and p.end_date) as personal_end;

-- One budget in the current period and one in a future period.
insert into public.budgets(household_id, period_id, category_id, scope, amount, created_by)
select '70000000-0000-0000-0000-000000000010', f.current_id, c.id, 'HOUSEHOLD', 100,
  '70000000-0000-0000-0000-000000000001'
from fixture f, lateral (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
  and scope = 'HOUSEHOLD' and direction = 'EXPENSE' order by name limit 1) c;
insert into public.budgets(household_id, period_id, category_id, scope, amount, created_by)
select '70000000-0000-0000-0000-000000000010', f.future_id, c.id, 'HOUSEHOLD', 250,
  '70000000-0000-0000-0000-000000000001'
from fixture f, lateral (select id from public.categories where household_id = '70000000-0000-0000-0000-000000000010'
  and scope = 'HOUSEHOLD' and direction = 'EXPENSE' order by name limit 1) c;

-- Number of places where a period does not start the day after the previous one ends.
create function pg_temp.period_breaks(target_type public.period_type, target_user uuid)
returns integer language sql as $fn$
  select count(*)::integer from (
    select p.start_date, lag(p.end_date) over (order by p.start_date) as previous_end
    from public.financial_periods p
    left join public.household_members m on m.id = p.member_id
    where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = target_type
      and (target_type = 'HOUSEHOLD' or m.user_id = target_user)
  ) x where x.previous_end is not null and x.start_date <> x.previous_end + 1;
$fn$;

select is(pg_temp.period_breaks('HOUSEHOLD', null), 0, 'fixture periods are contiguous');

-- Validation and access.
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000003', true);
select throws_ok($test$ select public.set_household_period_start_day(10) $test$,
  'P0001', 'FORBIDDEN', 'non-member is rejected');
select set_config('request.jwt.claim.sub', '70000000-0000-0000-0000-000000000002', true);
select throws_ok($test$ select public.set_household_period_start_day(0) $test$,
  'P0001', 'VALIDATION_ERROR: start day', 'day 0 is rejected');
select throws_ok($test$ select public.set_household_period_start_day(32) $test$,
  'P0001', 'VALIDATION_ERROR: start day', 'day 32 is rejected');

-- Partner (not owner) changes the day.
select lives_ok($test$ select public.set_household_period_start_day(10) $test$,
  'partner (not owner) can change household start day');
select is((select reporting_start_day::integer from public.households
  where id = '70000000-0000-0000-0000-000000000010'), 10, 'household start day saved');

select is((select (p.start_date, p.end_date)::text from public.financial_periods p, fixture f where p.id = f.current_id),
  (select (f.current_start, f.current_end)::text from fixture f), 'current period keeps its dates');
select is(pg_temp.period_breaks('HOUSEHOLD', null), 0,
  'future periods regenerated without gaps or overlaps');
select ok(exists(select 1 from public.financial_periods p, fixture f
  where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
    and p.start_date = f.current_end + 1), 'transition period starts the day after current period');
select is((select count(*)::integer from public.financial_periods p, fixture f
  where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
    and p.start_date > f.current_end + 1 and extract(day from p.start_date) <> 10), 0,
  'periods after transition start on day 10');
select ok((select max(p.end_date) from public.financial_periods p
  where p.household_id = '70000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD')
  >= (select old_horizon from fixture), 'regenerated periods still cover the old horizon');

select is((select count(*)::integer from public.budgets
  where household_id = '70000000-0000-0000-0000-000000000010' and active), 2, 'no budget lost');
select is((select sum(amount) from public.budgets
  where household_id = '70000000-0000-0000-0000-000000000010' and active), 350::numeric, 'budget amounts kept');
select ok((select f.future_start between p.start_date and p.end_date
  from public.budgets b join public.financial_periods p on p.id = b.period_id, fixture f
  where b.household_id = '70000000-0000-0000-0000-000000000010' and b.amount = 250),
  'future budget moves to covering period');
select is((select b.period_id from public.budgets b where b.household_id = '70000000-0000-0000-0000-000000000010'
  and b.amount = 100), (select current_id from fixture), 'current budget stays');

select is((select count(*)::integer from public.audit_logs
  where household_id = '70000000-0000-0000-0000-000000000010' and action = 'SET_PERIOD_START_DAY'
    and entity_type = 'HOUSEHOLD' and actor_id = '70000000-0000-0000-0000-000000000002'
    and before_value->>'startDay' = '25' and after_value->>'startDay' = '10'), 1, 'audit log records change');
select is(public.get_my_context()->'household'->'periodStartDayChange'->>'byName', 'Pasangan',
  'get_my_context shows who changed it');

-- Personal periods that follow the household day are rebuilt too.
select is(pg_temp.period_breaks('PERSONAL', '70000000-0000-0000-0000-000000000002'), 0,
  'personal periods following household day stay contiguous');
select is((select p.end_date from public.financial_periods p join public.household_members m on m.id = p.member_id
  where m.user_id = '70000000-0000-0000-0000-000000000002' and p.period_type = 'PERSONAL'
    and current_date between p.start_date and p.end_date), (select personal_end from fixture),
  'current personal period keeps its end');

-- Later generation (list_periods, transaction trigger) never overlaps.
select public.list_periods();
select count(*) from (
  select public.ensure_financial_period('70000000-0000-0000-0000-000000000010', '70000000-0000-0000-0000-000000000002',
    'HOUSEHOLD', d::date) from generate_series(current_date - 400, current_date + 200, interval '1 day') d
) generated;
select is(pg_temp.period_breaks('HOUSEHOLD', null), 0, 'no overlaps or gaps after list_periods and ensure');

-- Same day again: no change, no extra audit.
select public.set_household_period_start_day(10);
select is((select count(*)::integer from public.audit_logs
  where household_id = '70000000-0000-0000-0000-000000000010' and action = 'SET_PERIOD_START_DAY'), 1,
  'unchanged day writes no audit');

-- Personal start day uses the same next-period rule.
select lives_ok($test$ select public.set_my_period_start_day(5) $test$, 'partner sets personal start day');
select is((select p.end_date from public.financial_periods p join public.household_members m on m.id = p.member_id
  where m.user_id = '70000000-0000-0000-0000-000000000002' and p.period_type = 'PERSONAL'
    and current_date between p.start_date and p.end_date), (select personal_end from fixture),
  'personal current period kept');
select public.list_periods();
select is(pg_temp.period_breaks('PERSONAL', '70000000-0000-0000-0000-000000000002'), 0,
  'personal periods contiguous after start day change');
select is((select count(*)::integer from public.financial_periods p join public.household_members m on m.id = p.member_id, fixture f
  where m.user_id = '70000000-0000-0000-0000-000000000002' and p.period_type = 'PERSONAL'
    and p.start_date > f.personal_end + 1 and extract(day from p.start_date) <> 5), 0,
  'personal periods after transition start on day 5');

select ok(not has_function_privilege('anon', 'public.set_household_period_start_day(integer)', 'execute'),
  'anon cannot execute set_household_period_start_day');
select ok(not has_function_privilege('authenticated',
  'public.rebuild_future_periods(uuid, uuid, public.period_type, integer, date)', 'execute'),
  'rebuild helper is internal');

select * from finish();
rollback;
