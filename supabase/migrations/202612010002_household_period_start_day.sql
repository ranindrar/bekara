-- Account package: any active household member can change the household
-- period start day. A change applies from the next period: the running period
-- keeps its dates, periods that have not started yet are rebuilt with the new
-- day (no gaps, no overlaps) and their budgets move along.
-- set_my_period_start_day gets the same rule for personal periods.

-- 1. Reuse the period that already contains a date; a new period is clipped
--    so it never overlaps its neighbours (needed once start days change).
create or replace function public.ensure_financial_period(
  target_household uuid,
  target_owner uuid,
  target_scope public.transaction_scope,
  target_date date
)
returns public.financial_periods language plpgsql security definer set search_path = '' as $$
declare
  selected_member public.household_members;
  selected_member_id uuid;
  requested_day integer;
  bounds record;
  selected_type public.period_type;
  new_start date;
  new_end date;
  previous_end date;
  next_start date;
  result public.financial_periods;
begin
  if target_scope = 'HOUSEHOLD' then
    selected_type := 'HOUSEHOLD';
    select h.reporting_start_day into requested_day from public.households h where h.id = target_household;
  else
    selected_type := 'PERSONAL';
    select * into selected_member from public.household_members m
      where m.household_id = target_household and m.user_id = target_owner and m.status = 'ACTIVE';
    if selected_member.id is null then raise exception 'FORBIDDEN'; end if;
    selected_member_id := selected_member.id;
    select coalesce(s.start_day, h.reporting_start_day) into requested_day
    from public.households h left join public.member_period_settings s on s.member_id = selected_member.id
    where h.id = target_household;
  end if;

  select * into result from public.financial_periods p
  where p.household_id = target_household and p.period_type = selected_type
    and p.member_id is not distinct from selected_member_id
    and target_date between p.start_date and p.end_date
  order by p.start_date desc
  limit 1;
  if result.id is not null then return result; end if;

  select * into bounds from public.period_bounds(target_date, requested_day);
  new_start := bounds.start_date;
  new_end := bounds.end_date;
  select max(p.end_date) into previous_end from public.financial_periods p
  where p.household_id = target_household and p.period_type = selected_type
    and p.member_id is not distinct from selected_member_id and p.end_date < target_date;
  if previous_end is not null and previous_end >= new_start then new_start := previous_end + 1; end if;
  select min(p.start_date) into next_start from public.financial_periods p
  where p.household_id = target_household and p.period_type = selected_type
    and p.member_id is not distinct from selected_member_id and p.start_date > target_date;
  if next_start is not null and next_start <= new_end then new_end := next_start - 1; end if;

  insert into public.financial_periods(
    household_id, member_id, period_type, start_date, end_date, auto_lock_on
  ) values (
    target_household, selected_member_id, selected_type, new_start, new_end,
    (new_end + 1 + interval '2 months')::date
  ) on conflict (household_id, member_id, period_type, start_date) do nothing;

  select * into result from public.financial_periods p
  where p.household_id = target_household and p.period_type = selected_type
    and p.member_id is not distinct from selected_member_id
    and p.start_date = new_start;
  return result;
end;
$$;

-- 2. Rebuild the periods that have not started yet with a new start day.
--    The caller must make sure the period running on `today` (household local
--    date) exists first. Old future periods map one-to-one, in date order, onto
--    the new periods (n-th old -> n-th new), so two old budgets never merge.
--    Future periods that were reviewed or locked are reopened (and audited)
--    first, since their dates change.
create or replace function public.rebuild_future_periods(
  target_household uuid,
  target_member uuid,
  target_type public.period_type,
  new_day integer,
  today date
)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  current_period public.financial_periods;
  horizon date;
  cursor_start date;
  bounds record;
  old_ids uuid[];
  kept_ids uuid[] := '{}';
  covering public.financial_periods;
  reopened public.financial_periods;
  moving uuid[];
  created integer := 0;
begin
  if today is null then raise exception 'VALIDATION_ERROR: today'; end if;
  select * into current_period from public.financial_periods p
  where p.household_id = target_household and p.period_type = target_type
    and p.member_id is not distinct from target_member
    and today between p.start_date and p.end_date
  order by p.start_date desc
  limit 1;
  if current_period.id is null then raise exception 'NOT_FOUND: current period'; end if;

  -- Reopen reviewed/locked future periods; keep what they held in the audit log.
  for reopened in
    select * from public.financial_periods p
    where p.household_id = target_household and p.period_type = target_type
      and p.member_id is not distinct from target_member
      and p.start_date > current_period.end_date and p.status <> 'OPEN'
    order by p.start_date
    for update
  loop
    update public.financial_periods set status = 'OPEN', reviewed_at = null, reviewed_by = null,
      locked_at = null, locked_by = null, review_summary = null, lock_summary = null,
      updated_at = now(), version = version + 1
    where id = reopened.id;
    insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, before_value, after_value)
    values (target_household, auth.uid(), 'PERIOD', reopened.id, 'REOPEN_FOR_START_DAY_CHANGE',
      jsonb_build_object('status', reopened.status, 'startDate', reopened.start_date,
        'endDate', reopened.end_date, 'review_summary', reopened.review_summary,
        'lock_summary', reopened.lock_summary, 'reviewed_by', reopened.reviewed_by,
        'locked_by', reopened.locked_by),
      jsonb_build_object('status', 'OPEN'));
  end loop;

  select coalesce(array_agg(p.id order by p.start_date), '{}') into old_ids
  from public.financial_periods p
  where p.household_id = target_household and p.period_type = target_type
    and p.member_id is not distinct from target_member
    and p.start_date > current_period.end_date;

  select greatest(max(p.end_date), (today + interval '3 months')::date) into horizon
  from public.financial_periods p
  where p.household_id = target_household and p.period_type = target_type
    and p.member_id is not distinct from target_member;

  -- Transition period first (from the day after the running period to the
  -- day before the next new start day), then regular periods. At least as
  -- many new periods are built as there were old ones.
  cursor_start := current_period.end_date + 1;
  while cursor_start <= horizon or cardinality(kept_ids) < cardinality(old_ids) loop
    select * into bounds from public.period_bounds(cursor_start, new_day);
    update public.financial_periods p set
      end_date = bounds.end_date,
      auto_lock_on = (bounds.end_date + 1 + interval '2 months')::date,
      updated_at = now(), version = p.version + 1
    where p.household_id = target_household and p.period_type = target_type
      and p.member_id is not distinct from target_member and p.start_date = cursor_start
    returning * into covering;
    if covering.id is null then
      insert into public.financial_periods(
        household_id, member_id, period_type, start_date, end_date, auto_lock_on
      ) values (
        target_household, target_member, target_type, cursor_start, bounds.end_date,
        (bounds.end_date + 1 + interval '2 months')::date
      ) returning * into covering;
      created := created + 1;
    end if;
    kept_ids := kept_ids || covering.id;
    cursor_start := bounds.end_date + 1;
    covering := null;
  end loop;

  -- Move budgets: n-th old future period -> n-th new period. Moving budgets
  -- are deactivated first so the one-active-budget index never sees a
  -- transient clash while budgets swap between reused period rows.
  select coalesce(array_agg(b.id), '{}') into moving
  from public.budgets b
  join unnest(old_ids) with ordinality o(id, n) on b.period_id = o.id
  where b.active and kept_ids[o.n] <> o.id;
  update public.budgets set active = false where id = any(moving);
  update public.budgets b set period_id = kept_ids[o.n], active = b.active or b.id = any(moving),
    updated_at = now(), version = b.version + 1
  from unnest(old_ids) with ordinality o(id, n)
  where b.period_id = o.id and kept_ids[o.n] <> o.id;

  -- Old periods that were not reused are now empty: delete them.
  insert into public.sync_changes(household_id, entity, entity_id, operation)
  select target_household, 'PERIOD', o.id, 'TOMBSTONE'
  from unnest(old_ids) o(id) where not (o.id = any(kept_ids));
  delete from public.financial_periods p
  where p.id = any(old_ids) and not (p.id = any(kept_ids));

  return created;
end;
$$;

-- 3. Household start day, editable by any active member.
create or replace function public.set_household_period_start_day(requested_day integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  member_record public.household_members;
  household public.households;
  previous_day integer;
  today date;
  follower record;
begin
  if requested_day is null or requested_day not between 1 and 31 then
    raise exception 'VALIDATION_ERROR: start day';
  end if;
  select * into member_record from public.household_members
    where user_id = actor and status = 'ACTIVE';
  if member_record.id is null then raise exception 'FORBIDDEN'; end if;
  select * into household from public.households where id = member_record.household_id for update;
  previous_day := household.reporting_start_day;
  -- "Today" is the household's local date, not the server (UTC) date.
  today := (now() at time zone household.timezone)::date;

  if previous_day <> requested_day then
    -- Running periods are created with the old day before it changes.
    perform public.ensure_financial_period(household.id, actor, 'HOUSEHOLD', today);
    for follower in
      select m.id, m.user_id from public.household_members m
      left join public.member_period_settings s on s.member_id = m.id
      where m.household_id = household.id and m.status = 'ACTIVE' and s.id is null
    loop
      perform public.ensure_financial_period(household.id, follower.user_id, 'PRIVATE', today);
    end loop;

    update public.households set reporting_start_day = requested_day, updated_at = now(), version = version + 1
      where id = household.id returning * into household;

    perform public.rebuild_future_periods(household.id, null, 'HOUSEHOLD', requested_day, today);
    -- Personal periods of members without their own start day follow the household.
    for follower in
      select m.id from public.household_members m
      left join public.member_period_settings s on s.member_id = m.id
      where m.household_id = household.id and m.status = 'ACTIVE' and s.id is null
    loop
      perform public.rebuild_future_periods(household.id, follower.id, 'PERSONAL', requested_day, today);
    end loop;

    insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, before_value, after_value)
    values (household.id, actor, 'HOUSEHOLD', household.id, 'SET_PERIOD_START_DAY',
      jsonb_build_object('startDay', previous_day), jsonb_build_object('startDay', requested_day));
  end if;

  return jsonb_build_object('startDay', household.reporting_start_day, 'version', household.version);
end;
$$;

-- 4. Personal start day: same next-period rule.
create or replace function public.set_my_period_start_day(requested_day integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  member_record public.household_members;
  household public.households;
  previous_day integer;
  today date;
  result public.member_period_settings;
begin
  if requested_day is null or requested_day not between 1 and 31 then
    raise exception 'VALIDATION_ERROR: start day';
  end if;
  select * into member_record from public.household_members
    where user_id = auth.uid() and status = 'ACTIVE';
  if member_record.id is null then raise exception 'FORBIDDEN'; end if;
  -- Same household lock as set_household_period_start_day, so period rebuilds
  -- of one household never run concurrently.
  select * into household from public.households where id = member_record.household_id for update;
  today := (now() at time zone household.timezone)::date;
  select coalesce(
    (select s.start_day from public.member_period_settings s where s.member_id = member_record.id),
    household.reporting_start_day) into previous_day;
  perform public.ensure_financial_period(member_record.household_id, auth.uid(), 'PRIVATE', today);

  insert into public.member_period_settings(household_id, member_id, start_day, created_by)
  values (member_record.household_id, member_record.id, requested_day, auth.uid())
  on conflict (member_id) do update set start_day = excluded.start_day,
    updated_at = now(), version = public.member_period_settings.version + 1
  returning * into result;

  if previous_day <> requested_day then
    perform public.rebuild_future_periods(member_record.household_id, member_record.id, 'PERSONAL',
      requested_day, today);
  end if;
  return jsonb_build_object('startDay', result.start_day, 'version', result.version);
end;
$$;

revoke all on function public.rebuild_future_periods(uuid, uuid, public.period_type, integer, date)
  from public, anon, authenticated;
revoke all on function public.set_household_period_start_day(integer) from public, anon;
grant execute on function public.set_household_period_start_day(integer) to authenticated;
