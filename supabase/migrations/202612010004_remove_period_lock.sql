-- Offline-first: period review/lock and auto-lock are removed.
-- Spec: docs/superpowers/specs/2026-11-30-offline-first-design.md
--
-- Every period stays OPEN, so transactions dated in any past period are accepted (sheet import,
-- offline entries). Columns and the period_status enum stay so APK 0.1.0 keeps working:
-- list_periods still answers, review_period/lock_period raise FEATURE_REMOVED.

drop trigger if exists transaction_period_guard on public.transaction_aggregates;
drop function if exists public.assert_period_open();

update public.financial_periods set status = 'OPEN',
  reviewed_at = null, reviewed_by = null, review_summary = null,
  locked_at = null, locked_by = null, lock_summary = null,
  updated_at = now(), version = version + 1
where status <> 'OPEN';

create or replace function public.auto_lock_due_periods()
returns integer language plpgsql security definer set search_path = '' as $$
begin
  return 0;
end;
$$;

create or replace function public.review_period(period_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  raise exception 'FEATURE_REMOVED';
end;
$$;

create or replace function public.lock_period(period_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  raise exception 'FEATURE_REMOVED';
end;
$$;

create or replace function public.upsert_budget(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid(); household uuid := public.my_active_household_id();
  selected_period public.financial_periods; selected_category public.categories;
  selected public.budgets; requested_scope public.transaction_scope;
  requested_amount numeric; requested_id uuid; expected integer;
begin
  requested_scope := (payload->>'scope')::public.transaction_scope;
  requested_amount := (payload->>'amount')::numeric;
  requested_id := nullif(payload->>'id', '')::uuid;
  expected := nullif(payload->>'expectedVersion', '')::integer;
  if requested_amount <= 0 then raise exception 'VALIDATION_ERROR: amount'; end if;
  select * into selected_period from public.financial_periods
    where id = (payload->>'periodId')::uuid and household_id = household;
  if selected_period.id is null then raise exception 'NOT_FOUND: period'; end if;
  select * into selected_category from public.categories
    where id = (payload->>'categoryId')::uuid and household_id = household and active;
  if selected_category.id is null or selected_category.direction <> 'EXPENSE' then raise exception 'VALIDATION_ERROR: category'; end if;
  if requested_scope = 'PRIVATE' and selected_period.period_type <> 'PERSONAL' then raise exception 'VALIDATION_ERROR: period scope'; end if;
  if requested_scope = 'HOUSEHOLD' and selected_period.period_type <> 'HOUSEHOLD' then raise exception 'VALIDATION_ERROR: period scope'; end if;
  if requested_id is null then
    insert into public.budgets(household_id, owner_id, period_id, category_id, scope, amount, created_by)
    values (household, case when requested_scope = 'PRIVATE' then actor else null end,
      selected_period.id, selected_category.id, requested_scope, requested_amount, actor)
    returning * into selected;
  else
    select * into selected from public.budgets where id = requested_id and household_id = household for update;
    if selected.id is null then raise exception 'NOT_FOUND'; end if;
    if selected.scope = 'PRIVATE' and selected.owner_id <> actor then raise exception 'FORBIDDEN'; end if;
    if selected.version <> expected then raise exception 'VERSION_CONFLICT'; end if;
    update public.budgets set amount = requested_amount, updated_at = now(), version = version + 1
      where id = selected.id returning * into selected;
  end if;
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, after_value)
  values (household, actor, 'BUDGET', selected.id, case when requested_id is null then 'CREATE' else 'UPDATE' end, to_jsonb(selected));
  return jsonb_build_object('id', selected.id, 'version', selected.version);
end;
$$;

-- create or replace keeps the existing grants; restated for clarity.
revoke all on function public.auto_lock_due_periods(), public.review_period(uuid), public.lock_period(uuid),
  public.upsert_budget(jsonb) from public, anon;
grant execute on function public.auto_lock_due_periods(), public.review_period(uuid), public.lock_period(uuid),
  public.upsert_budget(jsonb) to authenticated;
