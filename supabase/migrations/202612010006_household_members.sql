-- Household members: who is in my household (and who is still invited), and
-- a way out of a household that has no transactions yet (e.g. a partner who
-- created their own household by mistake instead of entering the invite code).

-- True when the actor may leave their household: it has no transactions, and
-- an owner may not walk away from a partner who is still in it.
create or replace function public.can_leave_household_internal(actor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select not exists (
        select 1 from public.transaction_aggregates t
        where t.household_id = m.household_id
      )
      and (
        m.role <> 'OWNER'
        or not exists (
          select 1 from public.household_members other
          where other.household_id = m.household_id
            and other.user_id <> actor
            and other.status = 'ACTIVE'
        )
      )
    from public.household_members m
    where m.user_id = actor and m.status = 'ACTIVE'
  ), false);
$$;

revoke all on function public.can_leave_household_internal(uuid) from public, anon, authenticated;

create or replace function public.list_household_members()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  household uuid;
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  select m.household_id into household
  from public.household_members m
  where m.user_id = actor and m.status = 'ACTIVE';
  if household is null then raise exception 'FORBIDDEN'; end if;

  return jsonb_build_object(
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
          'userId', m.user_id,
          'displayName', p.display_name,
          'email', u.email,
          'role', m.role,
          'joinedAt', m.joined_at,
          'isMe', m.user_id = actor
        ) order by (m.role = 'OWNER') desc, m.joined_at)
      from public.household_members m
      join public.profiles p on p.id = m.user_id
      left join auth.users u on u.id = m.user_id
      where m.household_id = household and m.status = 'ACTIVE'
    ), '[]'::jsonb),
    'invitations', coalesce((
      select jsonb_agg(jsonb_build_object(
          'email', i.email,
          'expiresAt', i.expires_at
        ) order by i.created_at)
      from public.household_invitations i
      where i.household_id = household
        and i.used_at is null
        and i.expires_at > now()
        -- An invite for someone who is already in is not "waiting".
        and not exists (
          select 1
          from public.household_members m
          join auth.users u on u.id = m.user_id
          where m.household_id = household
            and m.status = 'ACTIVE'
            and lower(u.email) = lower(i.email)
        )
    ), '[]'::jsonb),
    'canLeave', public.can_leave_household_internal(actor)
  );
end;
$$;

create or replace function public.leave_household()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  membership public.household_members;
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  select * into membership
  from public.household_members
  where user_id = actor and status = 'ACTIVE'
  for update;
  if membership.id is null then raise exception 'FORBIDDEN'; end if;
  -- Serialize with transactions being posted into this household.
  perform 1 from public.households where id = membership.household_id for update;
  if not public.can_leave_household_internal(actor) then
    raise exception 'VALIDATION_ERROR: household not empty';
  end if;

  update public.household_members
    set status = 'LEFT', updated_at = now(), version = version + 1
    where id = membership.id;

  -- Nobody left: its open invite codes must not lead into it any more.
  if not exists (
    select 1 from public.household_members
    where household_id = membership.household_id and status = 'ACTIVE'
  ) then
    update public.household_invitations
      set expires_at = now()
      where household_id = membership.household_id
        and used_at is null
        and expires_at > now();
  end if;

  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, before_value)
  values (membership.household_id, actor, 'HOUSEHOLD_MEMBER', membership.id, 'LEAVE_HOUSEHOLD',
    jsonb_build_object('role', membership.role, 'status', membership.status));

  return public.get_my_context();
end;
$$;

-- Someone who left a household can be invited back into it: the old
-- membership row is reactivated instead of colliding with unique(household, user).
create or replace function public.accept_invitation(invitation_token text)
returns jsonb
language plpgsql
security definer
set search_path = '', extensions
as $$
declare
  actor uuid := auth.uid();
  actor_email text;
  invitation public.household_invitations;
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  if exists (select 1 from public.household_members where user_id = actor and status = 'ACTIVE') then
    raise exception 'VALIDATION_ERROR: user already belongs to a household';
  end if;
  select lower(email) into actor_email from auth.users where id = actor;
  select * into invitation
  from public.household_invitations
  where token_hash = encode(digest(invitation_token, 'sha256'), 'hex')
    and used_at is null and expires_at > now()
  for update;
  if invitation.id is null then raise exception 'NOT_FOUND: invitation'; end if;
  if invitation.email <> actor_email then raise exception 'FORBIDDEN'; end if;

  insert into public.household_members(household_id, user_id, role)
  values (invitation.household_id, actor, 'MEMBER')
  on conflict (household_id, user_id) do update
    set status = 'ACTIVE', role = 'MEMBER', joined_at = now(),
        updated_at = now(), version = public.household_members.version + 1;
  update public.household_invitations set used_at = now() where id = invitation.id;
  return public.get_my_context();
end;
$$;

revoke all on function public.list_household_members() from public, anon;
revoke all on function public.leave_household() from public, anon;
revoke all on function public.accept_invitation(text) from public, anon;
grant execute on function public.list_household_members() to authenticated;
grant execute on function public.leave_household() to authenticated;
grant execute on function public.accept_invitation(text) to authenticated;
