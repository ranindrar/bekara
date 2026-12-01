begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(22);

-- O owns "Rumah Anggota" with partner P; S made a household of her own.
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('61000000-0000-0000-0000-000000000001', 'members-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('61000000-0000-0000-0000-000000000002', 'members-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now()),
  ('61000000-0000-0000-0000-000000000003', 'members-solo@example.test',
    '{"display_name":"Sendiri"}', false, false, now(), now()),
  ('61000000-0000-0000-0000-000000000004', 'members-none@example.test',
    '{"display_name":"Tanpa"}', false, false, now(), now());
insert into public.households(id, name, owner_id)
values
  ('61000000-0000-0000-0000-000000000010', 'Rumah Anggota', '61000000-0000-0000-0000-000000000001'),
  ('61000000-0000-0000-0000-000000000011', 'Rumah Sendiri', '61000000-0000-0000-0000-000000000003');
insert into public.household_members(household_id, user_id, role, status, joined_at)
values
  ('61000000-0000-0000-0000-000000000010', '61000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE', now() - interval '1 day'),
  ('61000000-0000-0000-0000-000000000010', '61000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE', now() - interval '2 days'),
  ('61000000-0000-0000-0000-000000000011', '61000000-0000-0000-0000-000000000003', 'OWNER', 'ACTIVE', now());
insert into public.household_invitations(household_id, email, token_hash, invited_by, expires_at, used_at)
values
  ('61000000-0000-0000-0000-000000000010', 'nanti@example.test', 'hash-waiting',
    '61000000-0000-0000-0000-000000000001', now() + interval '7 days', null),
  ('61000000-0000-0000-0000-000000000010', 'members-partner@example.test', 'hash-partner-unused',
    '61000000-0000-0000-0000-000000000001', now() + interval '7 days', null),
  ('61000000-0000-0000-0000-000000000010', 'lama@example.test', 'hash-expired',
    '61000000-0000-0000-0000-000000000001', now() - interval '1 day', null),
  ('61000000-0000-0000-0000-000000000010', 'pakai@example.test', 'hash-used',
    '61000000-0000-0000-0000-000000000001', now() + interval '7 days', now()),
  ('61000000-0000-0000-0000-000000000011', 'teman@example.test', 'hash-solo',
    '61000000-0000-0000-0000-000000000003', now() + interval '7 days', null);

-- Owner's view.
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000001', true);
select is(jsonb_array_length(public.list_household_members()->'members'), 2,
  'lists both active members');
select is(public.list_household_members()->'members'->0->>'role', 'OWNER',
  'owner is listed first');
select is((public.list_household_members()->'members'->0->>'isMe')::boolean, true,
  'isMe marks the caller');
select is(public.list_household_members()->'members'->1->>'displayName', 'Pasangan',
  'member display name');
select is(public.list_household_members()->'members'->1->>'email', 'members-partner@example.test',
  'member email');
select is(public.list_household_members()->'invitations',
  jsonb_build_array(jsonb_build_object('email', 'nanti@example.test',
    'expiresAt', (select expires_at from public.household_invitations where token_hash = 'hash-waiting'))),
  'only unused, unexpired invites for people not yet in are waiting');
select is((public.list_household_members()->>'canLeave')::boolean, false,
  'owner cannot leave while the partner is still in');
select throws_ok($test$ select public.leave_household() $test$,
  'P0001', 'VALIDATION_ERROR: household not empty', 'owner leave is refused');

-- No household: nothing to list.
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000004', true);
select throws_ok($test$ select public.list_household_members() $test$,
  'P0001', 'FORBIDDEN', 'list needs an active household');

-- Solo owner of an empty household may leave, then join another one.
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000003', true);
select is((public.list_household_members()->>'canLeave')::boolean, true,
  'solo owner of an empty household can leave');
select ok(public.leave_household()->'household' = 'null'::jsonb,
  'leave returns a context without household');
select is((select status::text from public.household_members
  where user_id = '61000000-0000-0000-0000-000000000003'), 'LEFT', 'membership is LEFT');
select ok((select expires_at <= now() from public.household_invitations where token_hash = 'hash-solo'),
  'open invites of the abandoned household are expired');
select is((select count(*)::int from public.audit_logs
  where actor_id = '61000000-0000-0000-0000-000000000003' and action = 'LEAVE_HOUSEHOLD'), 1,
  'leave is audited');

select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000001', true);
select set_config('test.solo_token', public.create_invitation('members-solo@example.test')->>'token', true);
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000003', true);
select is(public.accept_invitation(current_setting('test.solo_token'))->'household'->>'name', 'Rumah Anggota',
  'after leaving, the invite into the partner household works');

-- A member who left can be invited back into the same household.
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000002', true);
select is((public.list_household_members()->>'canLeave')::boolean, true,
  'member of an empty household can leave');
select lives_ok($test$ select public.leave_household() $test$, 'member leaves');
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000001', true);
select set_config('test.back_token', public.create_invitation('members-partner@example.test')->>'token', true);
select set_config('request.jwt.claim.sub', '61000000-0000-0000-0000-000000000002', true);
select lives_ok($test$ select public.accept_invitation(current_setting('test.back_token')) $test$,
  'member who left is accepted back');
select is((select status::text from public.household_members
  where user_id = '61000000-0000-0000-0000-000000000002'
    and household_id = '61000000-0000-0000-0000-000000000010'), 'ACTIVE',
  'old membership row is reactivated');

-- Once there is a transaction, nobody can leave.
insert into public.transaction_aggregates(household_id, owner_id, kind, transaction_date, scope, privacy,
  client_reference_id, created_by)
values ('61000000-0000-0000-0000-000000000010', '61000000-0000-0000-0000-000000000002', 'EXPENSE',
  current_date, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE', gen_random_uuid(), '61000000-0000-0000-0000-000000000002');
select throws_ok($test$ select public.leave_household() $test$,
  'P0001', 'VALIDATION_ERROR: household not empty', 'household with transactions cannot be left');

select ok(not has_function_privilege('anon', 'public.leave_household()', 'execute'),
  'anon cannot execute leave_household');
select ok(not has_function_privilege('authenticated', 'public.can_leave_household_internal(uuid)', 'execute'),
  'internal check is not callable by clients');

select * from finish();
rollback;
