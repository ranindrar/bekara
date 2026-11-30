begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(10);

insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('60000000-0000-0000-0000-000000000001', 'profile-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('60000000-0000-0000-0000-000000000002', 'profile-partner@example.test',
    '{"display_name":"Asqa"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('60000000-0000-0000-0000-000000000010', 'Rumah Profil',
  '60000000-0000-0000-0000-000000000001', 25);
insert into public.household_members(household_id, user_id, role, status)
values
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('60000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');

select set_config('request.jwt.claim.sub', '60000000-0000-0000-0000-000000000002', true);

select throws_ok($test$ select public.update_my_profile(' a ') $test$,
  'P0001', 'VALIDATION_ERROR: display name', 'rejects name shorter than 2');
select throws_ok($test$ select public.update_my_profile(repeat('x', 81)) $test$,
  'P0001', 'VALIDATION_ERROR: display name', 'rejects name longer than 80');
select lives_ok($test$ select public.update_my_profile(repeat('y', 80)) $test$,
  'accepts name of exactly 80 characters');

select is((public.update_my_profile('  Asqa Baru  ')->>'displayName'), 'Asqa Baru',
  'returns trimmed display name');
select is((select display_name from public.profiles where id = '60000000-0000-0000-0000-000000000002'),
  'Asqa Baru', 'updates own profile and trims');
select is((select display_name from public.profiles where id = '60000000-0000-0000-0000-000000000001'),
  'Pemilik', 'does not touch other profiles');
select is(public.get_my_context()->'profile'->>'displayName', 'Asqa Baru',
  'get_my_context returns new displayName');
select ok(public.get_my_context()->'household' ? 'periodStartDayChange'
  and jsonb_typeof(public.get_my_context()->'household'->'periodStartDayChange') = 'null',
  'periodStartDayChange is null before any change');

select ok(not has_function_privilege('anon', 'public.update_my_profile(text)', 'execute'),
  'anon cannot execute update_my_profile');
select ok(has_function_privilege('authenticated', 'public.update_my_profile(text)', 'execute'),
  'authenticated can execute update_my_profile');

select * from finish();
rollback;
