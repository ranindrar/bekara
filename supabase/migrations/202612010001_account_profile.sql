-- Account package: users can rename themselves, and get_my_context reports
-- who last changed the household period start day.

create or replace function public.update_my_profile(display_name text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  requested text := btrim(coalesce(display_name, ''));
  result public.profiles;
begin
  if actor is null then raise exception 'FORBIDDEN'; end if;
  if char_length(requested) not between 2 and 80 then
    raise exception 'VALIDATION_ERROR: display name';
  end if;
  update public.profiles p
    set display_name = requested, updated_at = now(), version = p.version + 1
    where p.id = actor
    returning * into result;
  if result.id is null then raise exception 'NOT_FOUND'; end if;
  return jsonb_build_object('displayName', result.display_name, 'version', result.version);
end;
$$;

revoke all on function public.update_my_profile(text) from public, anon;
grant execute on function public.update_my_profile(text) to authenticated;

create or replace function public.get_my_context()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'profile', jsonb_build_object(
      'id', p.id,
      'displayName', p.display_name,
      'timezone', p.timezone
    ),
    'membership', case when m.id is null then null else jsonb_build_object(
      'id', m.id,
      'role', m.role,
      'status', m.status
    ) end,
    'household', case when h.id is null then null else jsonb_build_object(
      'id', h.id,
      'name', h.name,
      'currency', h.currency,
      'timezone', h.timezone,
      'reportingStartDay', h.reporting_start_day,
      'version', h.version,
      'periodStartDayChange', (
        select jsonb_build_object('byName', actor.display_name, 'at', a.created_at)
        from public.audit_logs a
        join public.profiles actor on actor.id = a.actor_id
        where a.household_id = h.id
          and a.entity_type = 'HOUSEHOLD'
          and a.action = 'SET_PERIOD_START_DAY'
        order by a.created_at desc
        limit 1
      )
    ) end
  )
  from public.profiles p
  left join public.household_members m
    on m.user_id = p.id and m.status = 'ACTIVE'
  left join public.households h on h.id = m.household_id
  where p.id = auth.uid();
$$;
