-- Category management: rename, change necessity, hide and show categories.
-- "Gaji" (seeded INCOME) and every "Biaya kredit" (EXPENSE) are locked: credit_finance_category finds
-- "Biaya kredit" by name, and "Gaji" is reserved for the salary split. Locked rows cannot be renamed,
-- hidden or have their necessity changed.

alter table public.categories add column locked boolean not null default false;

update public.categories set locked = true
where (system_category and name = 'Gaji' and direction = 'INCOME')
  or (name = 'Biaya kredit' and direction = 'EXPENSE');

create or replace function public.seed_household_categories()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.categories(household_id, name, direction, scope, necessity_type, system_category, locked, created_by)
  values
    (new.id, 'Gaji', 'INCOME', 'HOUSEHOLD', null, true, true, new.owner_id),
    (new.id, 'Pendapatan lain', 'INCOME', 'HOUSEHOLD', null, true, false, new.owner_id),
    (new.id, 'Makanan', 'EXPENSE', 'HOUSEHOLD', 'REQUIRED', true, false, new.owner_id),
    (new.id, 'Transportasi', 'EXPENSE', 'HOUSEHOLD', 'REQUIRED', true, false, new.owner_id),
    (new.id, 'Tagihan', 'EXPENSE', 'HOUSEHOLD', 'REQUIRED', true, false, new.owner_id),
    (new.id, 'Belanja', 'EXPENSE', 'HOUSEHOLD', 'FLEXIBLE', true, false, new.owner_id),
    (new.id, 'Hiburan', 'EXPENSE', 'HOUSEHOLD', 'FLEXIBLE', true, false, new.owner_id),
    (new.id, 'Tabungan', 'EXPENSE', 'HOUSEHOLD', 'FINANCIAL', true, false, new.owner_id);
  return new;
end;
$$;

-- Lookup stays by name: every "Biaya kredit" is locked (cannot be renamed or hidden), and
-- create_category / update_category reserve the name, so the only source of such rows is here.
create or replace function public.credit_finance_category(
  target_household uuid, target_owner uuid, target_scope public.transaction_scope
)
returns uuid language plpgsql security definer set search_path = '' as $$
declare selected uuid;
begin
  select id into selected from public.categories
  where household_id = target_household and name = 'Biaya kredit' and direction = 'EXPENSE'
    and scope = target_scope and active
    and (target_scope = 'HOUSEHOLD' or owner_id = target_owner)
  order by created_at limit 1;
  if selected is null then
    insert into public.categories(household_id, owner_id, name, direction, scope,
      necessity_type, system_category, active, locked, created_by)
    values (target_household, case when target_scope = 'PRIVATE' then target_owner else null end,
      'Biaya kredit', 'EXPENSE', target_scope, 'FINANCIAL', false, true, true, target_owner)
    returning id into selected;
  end if;
  return selected;
end;
$$;

-- Duplicate names (same household and direction, trimmed, any case) are refused against every
-- category the caller can see, active or hidden. The EXPENSE name "Biaya kredit" is reserved for
-- credit_finance_category (it always creates that row locked), so members can never create or
-- rename into it, even before the household has one.
create or replace function public.create_category(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid := auth.uid(); household uuid := public.my_active_household_id(); created public.categories;
begin
  if household is null then raise exception 'FORBIDDEN'; end if;
  if char_length(btrim(payload->>'name')) not between 1 and 80 then raise exception 'VALIDATION_ERROR'; end if;
  if (payload->>'direction' = 'EXPENSE' and lower(btrim(payload->>'name')) = 'biaya kredit') or exists (
    select 1 from public.categories c
    where c.household_id = household and c.direction = payload->>'direction'
      and (c.scope = 'HOUSEHOLD' or c.owner_id = actor)
      and lower(btrim(c.name)) = lower(btrim(payload->>'name'))
  ) then raise exception 'CATEGORY_NAME_TAKEN'; end if;
  insert into public.categories(household_id, owner_id, name, direction, scope, necessity_type, created_by)
  values (household, actor, btrim(payload->>'name'), payload->>'direction',
    (payload->>'scope')::public.transaction_scope, nullif(payload->>'necessityType', ''), actor)
  returning * into created;
  return jsonb_build_object('id', created.id, 'name', created.name, 'version', created.version);
end;
$$;

-- Every category of the caller's household the caller can see (HOUSEHOLD, or PRIVATE of the caller),
-- active and hidden. list_categories stays the active-only list for pickers and sync.
create or replace function public.list_all_categories()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'name', c.name, 'direction', c.direction, 'scope', c.scope,
    'necessityType', c.necessity_type, 'systemCategory', c.system_category,
    'locked', c.locked, 'active', c.active, 'version', c.version
  ) order by c.direction, lower(c.name)), '[]'::jsonb)
  from public.categories c
  where c.household_id = public.my_active_household_id()
    and (c.scope = 'HOUSEHOLD' or c.owner_id = auth.uid());
$$;

-- patch may hold name, necessityType and active; a missing key leaves the field unchanged.
-- HOUSEHOLD categories are editable by every active member, PRIVATE ones only by their owner.
create or replace function public.update_category(category_id uuid, expected_version integer, patch jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid := auth.uid(); old_record public.categories; changed public.categories;
  new_name text; new_necessity text; new_active boolean; in_use text;
begin
  select * into old_record from public.categories c
  where c.id = update_category.category_id and c.household_id = public.my_active_household_id()
    and (c.scope = 'HOUSEHOLD' or c.owner_id = actor) and c.version = update_category.expected_version
  for update;
  if old_record.id is null then raise exception 'NOT_FOUND_OR_VERSION_CONFLICT'; end if;
  if patch is null or jsonb_typeof(patch) <> 'object' then raise exception 'VALIDATION_ERROR'; end if;
  if old_record.locked and patch ?| array['name', 'necessityType', 'active'] then
    raise exception 'CATEGORY_LOCKED';
  end if;

  new_name := old_record.name;
  new_necessity := old_record.necessity_type;
  new_active := old_record.active;
  if patch ? 'name' then
    if jsonb_typeof(patch->'name') <> 'string' then raise exception 'VALIDATION_ERROR'; end if;
    new_name := btrim(patch->>'name');
    if char_length(new_name) not between 2 and 80 then raise exception 'VALIDATION_ERROR'; end if;
  end if;
  if patch ? 'necessityType' then
    new_necessity := patch->>'necessityType';
    if old_record.direction <> 'EXPENSE' or jsonb_typeof(patch->'necessityType') <> 'string'
        or new_necessity not in ('REQUIRED', 'FLEXIBLE', 'FINANCIAL') then
      raise exception 'VALIDATION_ERROR';
    end if;
  end if;
  if patch ? 'active' then
    if jsonb_typeof(patch->'active') <> 'boolean' then raise exception 'VALIDATION_ERROR'; end if;
    new_active := (patch->>'active')::boolean;
  end if;

  if patch ? 'name' and ((old_record.direction = 'EXPENSE' and lower(new_name) = 'biaya kredit') or exists (
    select 1 from public.categories c
    where c.household_id = old_record.household_id and c.direction = old_record.direction
      and c.id <> old_record.id and (c.scope = 'HOUSEHOLD' or c.owner_id = actor)
      and lower(btrim(c.name)) = lower(new_name)
  )) then raise exception 'CATEGORY_NAME_TAKEN'; end if;

  if not new_active then
    select string_agg(o.name, ', ' order by o.name) into in_use
    from public.recurring_obligations o where o.category_id = old_record.id and o.active;
    if in_use is not null then raise exception 'CATEGORY_IN_USE: %', in_use; end if;
  end if;

  update public.categories set name = new_name, necessity_type = new_necessity, active = new_active,
    updated_at = now(), version = version + 1
  where id = old_record.id returning * into changed;
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, before_value, after_value)
  values (changed.household_id, actor, 'CATEGORY', changed.id, 'UPDATE', to_jsonb(old_record), to_jsonb(changed));
  return jsonb_build_object(
    'id', changed.id, 'name', changed.name, 'direction', changed.direction, 'scope', changed.scope,
    'necessityType', changed.necessity_type, 'systemCategory', changed.system_category,
    'locked', changed.locked, 'active', changed.active, 'version', changed.version);
end;
$$;

revoke all on function public.update_category(uuid, integer, jsonb) from public, anon;
revoke all on function public.list_all_categories() from public, anon;
grant execute on function public.update_category(uuid, integer, jsonb), public.list_all_categories()
  to authenticated;

-- The phase-1 archive_category ignores locked categories and the active-obligation
-- check; update_category is the only supported way to hide a category.
revoke execute on function public.archive_category(uuid, integer) from authenticated;
