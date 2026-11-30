begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(16);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('71000000-0000-0000-0000-000000000001', 'rebuild-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('72000000-0000-0000-0000-000000000001', 'rebuild-tz@example.test',
    '{"display_name":"Zona"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values
  ('71000000-0000-0000-0000-000000000010', 'Rumah 28', '71000000-0000-0000-0000-000000000001', 28),
  ('71000000-0000-0000-0000-000000000020', 'Rumah 25', '71000000-0000-0000-0000-000000000001', 25);
insert into public.household_members(household_id, user_id, role, status)
values ('71000000-0000-0000-0000-000000000010', '71000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE');
select set_config('request.jwt.claim.sub', '71000000-0000-0000-0000-000000000001', true);

-- Household periods (old day) from October 2026 to April 2027, budget 100 in each
-- period from the one running on 2026-12-01 onwards.
create function pg_temp.seed(target_household uuid, mark text) returns void language plpgsql as $fn$
declare d date;
begin
  for d in select generate_series('2026-10-01'::date, '2027-03-31'::date, interval '1 day')::date loop
    perform public.ensure_financial_period(target_household, '71000000-0000-0000-0000-000000000001', 'HOUSEHOLD', d);
  end loop;
  insert into public.budgets(household_id, period_id, category_id, scope, amount, created_by)
  select target_household, p.id, c.id, 'HOUSEHOLD', 100, '71000000-0000-0000-0000-000000000001'
  from public.financial_periods p,
    lateral (select id from public.categories where household_id = target_household
      and scope = 'HOUSEHOLD' and direction = 'EXPENSE' order by name limit 1) c
  where p.household_id = target_household and p.period_type = 'HOUSEHOLD' and p.end_date >= '2026-12-01';
end;
$fn$;

create function pg_temp.breaks(target_household uuid) returns integer language sql as $fn$
  select count(*)::integer from (
    select p.start_date, lag(p.end_date) over (order by p.start_date) as previous_end
    from public.financial_periods p
    where p.household_id = target_household and p.period_type = 'HOUSEHOLD'
  ) x where x.previous_end is not null and x.start_date <> x.previous_end + 1;
$fn$;

-- Active budget amounts per household period that starts after the running one.
create function pg_temp.future_budgets(target_household uuid)
returns table(start_date date, end_date date, budget_count integer, total numeric) language sql as $fn$
  select p.start_date, p.end_date, count(b.id)::integer, coalesce(sum(b.amount), 0)
  from public.financial_periods p
  left join public.budgets b on b.period_id = p.id and b.active
  where p.household_id = target_household and p.period_type = 'HOUSEHOLD' and p.start_date > '2026-12-01'
  group by p.start_date, p.end_date order by p.start_date;
$fn$;

-- 1. 28 -> 30: each old future period's budget lands in its own new period.
select pg_temp.seed('71000000-0000-0000-0000-000000000010', '28');
update public.financial_periods set status = 'REVIEWED', reviewed_at = now(),
  review_summary = '{"note":"ok"}'::jsonb
where household_id = '71000000-0000-0000-0000-000000000010' and start_date = '2027-01-28';
update public.financial_periods set status = 'LOCKED', locked_at = now(),
  lock_summary = '{"note":"locked"}'::jsonb
where household_id = '71000000-0000-0000-0000-000000000010' and start_date = '2027-02-28';
update public.households set reporting_start_day = 30 where id = '71000000-0000-0000-0000-000000000010';
select lives_ok($test$ select public.rebuild_future_periods('71000000-0000-0000-0000-000000000010', null,
  'HOUSEHOLD', 30, '2026-12-01') $test$, '28 -> 30 rebuild runs');

select is(pg_temp.breaks('71000000-0000-0000-0000-000000000010'), 0, '28 -> 30 periods contiguous');
select is((select array_agg((start_date, end_date)::text order by start_date)
  from pg_temp.future_budgets('71000000-0000-0000-0000-000000000010')),
  array['(2026-12-28,2026-12-29)', '(2026-12-30,2027-01-29)', '(2027-01-30,2027-02-27)',
    '(2027-02-28,2027-03-29)', '(2027-03-30,2027-04-29)'], '28 -> 30 new period dates');
select is((select array_agg(total::integer order by start_date)
  from pg_temp.future_budgets('71000000-0000-0000-0000-000000000010')),
  array[100, 100, 100, 100, 0], 'each old future budget moves to its own new period');
select is((select max(budget_count) from pg_temp.future_budgets('71000000-0000-0000-0000-000000000010')), 1,
  'no new period gets two budgets');
select is((select count(*)::integer from public.budgets
  where household_id = '71000000-0000-0000-0000-000000000010' and active), 5, 'no budget lost or merged');
select is((select sum(b.amount) from public.budgets b join public.financial_periods p on p.id = b.period_id
  where b.household_id = '71000000-0000-0000-0000-000000000010' and b.active
    and p.start_date = '2026-11-28'), 100::numeric, 'running period keeps its budget');

-- 3. Reviewed/locked future periods are reopened with an audit entry.
select is((select count(*)::integer from public.financial_periods
  where household_id = '71000000-0000-0000-0000-000000000010' and start_date > '2026-12-01'
    and (status <> 'OPEN' or review_summary is not null or lock_summary is not null)), 0,
  'future periods are all OPEN after rebuild');
select is((select count(*)::integer from public.audit_logs
  where household_id = '71000000-0000-0000-0000-000000000010' and entity_type = 'PERIOD'
    and action = 'REOPEN_FOR_START_DAY_CHANGE'), 2, 'reopened periods are audited');
select is((select before_value->'review_summary' from public.audit_logs
  where household_id = '71000000-0000-0000-0000-000000000010' and action = 'REOPEN_FOR_START_DAY_CHANGE'
    and before_value->>'status' = 'REVIEWED'), '{"note":"ok"}'::jsonb, 'audit keeps the review summary');

-- 25 -> 10 still works.
select pg_temp.seed('71000000-0000-0000-0000-000000000020', '25');
update public.households set reporting_start_day = 10 where id = '71000000-0000-0000-0000-000000000020';
select public.rebuild_future_periods('71000000-0000-0000-0000-000000000020', null, 'HOUSEHOLD', 10, '2026-12-01');
select is(pg_temp.breaks('71000000-0000-0000-0000-000000000020'), 0, '25 -> 10 periods contiguous');
select is((select array_agg(total::integer order by start_date)
  from pg_temp.future_budgets('71000000-0000-0000-0000-000000000020')),
  array[100, 100, 100, 100, 0], '25 -> 10 budgets move one-to-one');
select is((select count(*)::integer from public.budgets
  where household_id = '71000000-0000-0000-0000-000000000020' and active), 5, '25 -> 10 no budget lost');

-- 2. "Today" is the household's local date, not the UTC date. Pick a time zone
-- whose date differs from the UTC date right now, and a start day that puts a
-- period boundary between the two dates.
create temp table tz_fixture as
select tz, utc_today, local_today, start_day,
  case when start_day between 10 and 20 then 5 else 15 end as new_day
from (
  select tz, (now() at time zone 'UTC')::date as utc_today, (now() at time zone tz)::date as local_today,
    extract(day from greatest((now() at time zone 'UTC')::date, (now() at time zone tz)::date))::integer as start_day
  from (select case when extract(hour from now() at time zone 'UTC') >= 12
    then 'Etc/GMT-14' else 'Etc/GMT+12' end as tz) z
) x;
select ok((select utc_today <> local_today from tz_fixture), 'fixture: household date differs from UTC date');

insert into public.households(id, name, owner_id, reporting_start_day, timezone)
select '72000000-0000-0000-0000-000000000010', 'Rumah Zona', '72000000-0000-0000-0000-000000000001',
  start_day, tz from tz_fixture;
insert into public.household_members(household_id, user_id, role, status)
values ('72000000-0000-0000-0000-000000000010', '72000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE');
select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000001', true);
select count(public.ensure_financial_period('72000000-0000-0000-0000-000000000010',
  '72000000-0000-0000-0000-000000000001', 'HOUSEHOLD', d::date))
from tz_fixture f, generate_series(f.local_today - 40, f.local_today + 100, interval '1 day') d;
create temp table tz_running as
select p.start_date, p.end_date from public.financial_periods p, tz_fixture f
where p.household_id = '72000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
  and f.local_today between p.start_date and p.end_date;

select public.set_household_period_start_day((select new_day from tz_fixture));
select is((select (p.start_date, p.end_date)::text from public.financial_periods p, tz_fixture f
  where p.household_id = '72000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
    and f.local_today between p.start_date and p.end_date),
  (select (start_date, end_date)::text from tz_running), 'running period in household time keeps its dates');
select is((select p.end_date from public.financial_periods p, tz_running r
  where p.household_id = '72000000-0000-0000-0000-000000000010' and p.period_type = 'HOUSEHOLD'
    and p.start_date = r.end_date + 1),
  (select b.end_date from tz_running r, tz_fixture f, public.period_bounds(r.end_date + 1, f.new_day) b),
  'period after the running one follows the new day');

select * from finish();
rollback;
