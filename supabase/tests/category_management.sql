begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(49);

-- O owns "Rumah Kategori" with partner P; S has a household of her own.
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('72000000-0000-0000-0000-000000000001', 'category-owner@example.test',
    '{"display_name":"Pemilik"}', false, false, now(), now()),
  ('72000000-0000-0000-0000-000000000002', 'category-partner@example.test',
    '{"display_name":"Pasangan"}', false, false, now(), now()),
  ('72000000-0000-0000-0000-000000000003', 'category-solo@example.test',
    '{"display_name":"Sendiri"}', false, false, now(), now());
insert into public.households(id, name, owner_id)
values
  ('72000000-0000-0000-0000-000000000010', 'Rumah Kategori', '72000000-0000-0000-0000-000000000001'),
  ('72000000-0000-0000-0000-000000000011', 'Rumah Sendiri', '72000000-0000-0000-0000-000000000003');
insert into public.household_members(household_id, user_id, role, status)
values
  ('72000000-0000-0000-0000-000000000010', '72000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('72000000-0000-0000-0000-000000000010', '72000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE'),
  ('72000000-0000-0000-0000-000000000011', '72000000-0000-0000-0000-000000000003', 'OWNER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values ('72000000-0000-0000-0000-000000000020', '72000000-0000-0000-0000-000000000010',
  '72000000-0000-0000-0000-000000000001', 'Kas', 'CASH', 1000000, true, true,
  '72000000-0000-0000-0000-000000000001');

create temporary table ids(name text primary key, id uuid) on commit drop;
insert into ids
select lower(c.name), c.id from public.categories c
where c.household_id = '72000000-0000-0000-0000-000000000010';
create temporary table results(name text primary key, body jsonb) on commit drop;

-- O adds a private and a household category; Kredit adds "Biaya kredit".
select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000001', true);
insert into ids values ('private_o', (public.create_category(
  '{"name":"Rahasia O","direction":"EXPENSE","scope":"PRIVATE","necessityType":"FLEXIBLE"}')->>'id')::uuid);
insert into ids values ('household_o', (public.create_category(
  '{"name":"Keluarga & Anak","direction":"EXPENSE","scope":"HOUSEHOLD","necessityType":"REQUIRED"}')->>'id')::uuid);
insert into ids values ('biaya kredit', public.credit_finance_category(
  '72000000-0000-0000-0000-000000000010', '72000000-0000-0000-0000-000000000001', 'HOUSEHOLD'));
insert into public.recurring_obligations(household_id, owner_id, name, wallet_id, category_id, scope, privacy,
  frequency, day_of_month, estimated_amount, next_due_date, created_by)
select '72000000-0000-0000-0000-000000000010', '72000000-0000-0000-0000-000000000001', n,
  '72000000-0000-0000-0000-000000000020', (select id from ids where name = 'tagihan'),
  'HOUSEHOLD', 'HOUSEHOLD_VISIBLE', 'MONTHLY', 5, 100000, current_date,
  '72000000-0000-0000-0000-000000000001'
from unnest(array['wifi rumah', 'Listrik']) n;

-- Listing.
select is(jsonb_array_length(public.list_all_categories()), 11,
  'owner sees 8 defaults + private + household + Biaya kredit');
select ok(exists (select 1 from jsonb_array_elements(public.list_all_categories()) e
  where e->>'id' = (select id::text from ids where name = 'private_o')), 'owner sees own private category');
select is(
  (select array_agg(e->>'name') from jsonb_array_elements(public.list_all_categories()) e),
  array['Belanja', 'Biaya kredit', 'Hiburan', 'Keluarga & Anak', 'Makanan', 'Rahasia O',
    'Tabungan', 'Tagihan', 'Transportasi', 'Gaji', 'Pendapatan lain'],
  'ordered by direction, lower(name)');
select ok(not (public.list_categories(null)->0 ? 'locked'), 'list_categories shape unchanged');

select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000002', true);
select is(jsonb_array_length(public.list_all_categories()), 10, 'partner sees 10');
select ok(not exists (select 1 from jsonb_array_elements(public.list_all_categories()) e
  where e->>'id' = (select id::text from ids where name = 'private_o')), 'partner does not see private of O');
select is((select (e->>'locked')::boolean from jsonb_array_elements(public.list_all_categories()) e
  where e->>'name' = 'Gaji'), true, 'Gaji is locked');
select is((select (e->>'locked')::boolean from jsonb_array_elements(public.list_all_categories()) e
  where e->>'name' = 'Biaya kredit'), true, 'Biaya kredit is locked');
select is((select (e->>'locked')::boolean from jsonb_array_elements(public.list_all_categories()) e
  where e->>'name' = 'Makanan'), false, 'Makanan is not locked');

-- Partner edits household categories, not O's private one.
select is((public.update_category((select id from ids where name = 'makanan'), 1,
  '{"name":"Makanan & Jajan"}')->>'version')::int, 2, 'partner renames a default; version + 1');
select is((select name from public.categories where id = (select id from ids where name = 'makanan')),
  'Makanan & Jajan', 'rename stored');
select is(public.update_category((select id from ids where name = 'household_o'), 1,
  '{"name":"Keluarga"}')->>'name', 'Keluarga', 'partner renames household category made by O');
select throws_ok(format($test$ select public.update_category(%L, 1, '{"name":"Punya P"}') $test$,
  (select id from ids where name = 'private_o')),
  'P0001', 'NOT_FOUND_OR_VERSION_CONFLICT', 'partner cannot edit private category of O');
select is(public.update_category((select id from ids where name = 'makanan'), 2,
  '{"necessityType":"FLEXIBLE"}')->>'necessityType', 'FLEXIBLE', 'necessityType changes');
insert into results values ('transport',
  public.update_category((select id from ids where name = 'transportasi'), 1, '{"name":"Transport"}'));
select is((select body from results where name = 'transport'),
  (select e from jsonb_array_elements(public.list_all_categories()) e
    where e->>'id' = (select id::text from ids where name = 'transportasi')),
  'returns a list_all_categories element');
select is((select count(*)::int from public.audit_logs
  where entity_type = 'CATEGORY' and action = 'UPDATE'
    and entity_id = (select id from ids where name = 'makanan')), 2, 'updates are audited');

select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000003', true);
select throws_ok(format($test$ select public.update_category(%L, 3, '{"name":"Punya S"}') $test$,
  (select id from ids where name = 'makanan')),
  'P0001', 'NOT_FOUND_OR_VERSION_CONFLICT', 'other household cannot edit');
-- S's household has no "Biaya kredit" yet; the name is still reserved.
select is((select count(*)::int from public.categories
  where household_id = '72000000-0000-0000-0000-000000000011' and lower(name) = 'biaya kredit'), 0,
  'household of S has no Biaya kredit');
select throws_ok(format($test$ select public.update_category(%L, 1, '{"name":"Biaya Kredit"}') $test$,
  (select id from public.categories where household_id = '72000000-0000-0000-0000-000000000011'
    and name = 'Hiburan')),
  'P0001', 'CATEGORY_NAME_TAKEN', 'rename cannot take the reserved name Biaya kredit');
-- Keep the two checks independent: drop any row a wrongly accepted rename left behind.
delete from public.categories
where household_id = '72000000-0000-0000-0000-000000000011' and lower(name) = 'biaya kredit';
select throws_ok($test$ select public.create_category(
  '{"name":" biaya KREDIT ","direction":"EXPENSE","scope":"HOUSEHOLD","necessityType":"FINANCIAL"}') $test$,
  'P0001', 'CATEGORY_NAME_TAKEN', 'create cannot take the reserved name Biaya kredit');

-- Locks, duplicates.
select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000001', true);
select throws_ok(format($test$ select public.update_category(%L, 1, '{"name":"Gaji Pokok"}') $test$,
  (select id from ids where name = 'gaji')), 'P0001', 'CATEGORY_LOCKED', 'Gaji cannot be renamed');
select throws_ok(format($test$ select public.update_category(%L, 1, '{"active":false}') $test$,
  (select id from ids where name = 'biaya kredit')), 'P0001', 'CATEGORY_LOCKED', 'Biaya kredit cannot be hidden');
select throws_ok(format($test$ select public.update_category(%L, 1, '{"name":"hiburan"}') $test$,
  (select id from ids where name = 'belanja')), 'P0001', 'CATEGORY_NAME_TAKEN', 'duplicate name, any case');
select is(public.update_category((select id from ids where name = 'belanja'), 1, '{"name":"Gaji"}')->>'name',
  'Gaji', 'same name in the other direction is allowed');
select is(public.update_category((select id from ids where name = 'hiburan'), 1, '{"name":"HIBURAN"}')->>'name',
  'HIBURAN', 'renaming to own name in another case is allowed');
select is((public.update_category((select id from ids where name = 'household_o'), 2,
  '{"active":false}')->>'active')::boolean, false, 'hide household category');
select throws_ok($test$ select public.create_category(
  '{"name":"keluarga","direction":"EXPENSE","scope":"HOUSEHOLD","necessityType":"REQUIRED"}') $test$,
  'P0001', 'CATEGORY_NAME_TAKEN', 'hidden names still count for create');
select throws_ok($test$ select public.create_category(
  '{"name":"  makanan & jajan ","direction":"EXPENSE","scope":"PRIVATE","necessityType":"REQUIRED"}') $test$,
  'P0001', 'CATEGORY_NAME_TAKEN', 'create checks the renamed name, trimmed, any case');

select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000002', true);
select lives_ok($test$ select public.create_category(
  '{"name":"Rahasia O","direction":"EXPENSE","scope":"PRIVATE","necessityType":"FLEXIBLE"}') $test$,
  'names of private categories the caller cannot see do not count');

-- Hide is refused while an active recurring obligation uses the category.
select set_config('request.jwt.claim.sub', '72000000-0000-0000-0000-000000000001', true);
select throws_ok(format($test$ select public.update_category(%L, 1, '{"active":false}') $test$,
  (select id from ids where name = 'tagihan')), 'P0001', 'CATEGORY_IN_USE: Listrik, wifi rumah',
  'hide refused while obligations use it');
update public.recurring_obligations set active = false
where category_id = (select id from ids where name = 'tagihan');
select is((public.update_category((select id from ids where name = 'tagihan'), 1,
  '{"active":false}')->>'version')::int, 2, 'hide allowed once obligations are inactive');
select ok(not exists (select 1 from jsonb_array_elements(public.list_categories(null)) e
  where e->>'id' = (select id::text from ids where name = 'tagihan')), 'hidden category leaves list_categories');
select is((select (e->>'active')::boolean from jsonb_array_elements(public.list_all_categories()) e
  where e->>'id' = (select id::text from ids where name = 'tagihan')), false,
  'hidden category stays in list_all_categories as inactive');
select lives_ok(format($test$ select public.update_category(%L, 2, '{"active":true}') $test$,
  (select id from ids where name = 'tagihan')), 'show again');
select ok(exists (select 1 from jsonb_array_elements(public.list_categories(null)) e
  where e->>'id' = (select id::text from ids where name = 'tagihan')), 'shown category is back in list_categories');

-- Validation and versions.
select throws_ok(format($test$ select public.update_category(%L, 1, '{"necessityType":"REQUIRED"}') $test$,
  (select id from ids where name = 'pendapatan lain')), 'P0001', 'VALIDATION_ERROR', 'no necessityType on INCOME');
select throws_ok(format($test$ select public.update_category(%L, 3, '{"necessityType":"WAJIB"}') $test$,
  (select id from ids where name = 'makanan')), 'P0001', 'VALIDATION_ERROR', 'necessityType must be known');
select throws_ok(format($test$ select public.update_category(%L, 3, '{"name":" A "}') $test$,
  (select id from ids where name = 'makanan')), 'P0001', 'VALIDATION_ERROR', 'name of 1 char refused');
select throws_ok(format($test$ select public.update_category(%L, 3, %L) $test$,
  (select id from ids where name = 'makanan'), jsonb_build_object('name', repeat('x', 81))),
  'P0001', 'VALIDATION_ERROR', 'name of 81 chars refused');
select throws_ok(format($test$ select public.update_category(%L, 3, '{"active":"tidak"}') $test$,
  (select id from ids where name = 'makanan')), 'P0001', 'VALIDATION_ERROR', 'active must be boolean');
select throws_ok(format($test$ select public.update_category(%L, 1, '{"name":"Makan"}') $test$,
  (select id from ids where name = 'makanan')), 'P0001', 'NOT_FOUND_OR_VERSION_CONFLICT', 'stale version refused');

-- Old transactions keep a hidden category and show its current name.
select public.post_transaction(jsonb_build_object(
  'walletId', '72000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'belanja'),
  'amount', '50000', 'kind', 'EXPENSE', 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE',
  'transactionDate', current_date, 'clientReferenceId', '72000000-0000-0000-0000-000000000030'));
select lives_ok(format($test$ select public.update_category(%L, 2, '{"active":false}') $test$,
  (select id from ids where name = 'belanja')), 'hide a category with transactions');
select is((select e.category_id from public.ledger_entries e join public.transaction_aggregates a on a.id = e.aggregate_id
  where a.client_reference_id = '72000000-0000-0000-0000-000000000030'),
  (select id from ids where name = 'belanja'), 'old transaction keeps the hidden category');
select is(public.list_transactions(10)->0->>'category_name', 'Gaji', 'list_transactions shows the new name');

-- Grants.
select ok(not has_function_privilege('anon', 'public.update_category(uuid,integer,jsonb)', 'execute'),
  'anon cannot update_category');
select ok(not has_function_privilege('anon', 'public.list_all_categories()', 'execute'),
  'anon cannot list_all_categories');
select ok(has_function_privilege('authenticated', 'public.update_category(uuid,integer,jsonb)', 'execute')
  and has_function_privilege('authenticated', 'public.list_all_categories()', 'execute'),
  'authenticated can call both');
select ok(not has_function_privilege('authenticated', 'public.archive_category(uuid,integer)', 'execute'),
  'authenticated cannot call the legacy archive_category');

-- New households get a locked Gaji.
insert into public.households(id, name, owner_id)
values ('72000000-0000-0000-0000-000000000012', 'Rumah Baru', '72000000-0000-0000-0000-000000000003');
select is((select locked from public.categories
  where household_id = '72000000-0000-0000-0000-000000000012' and name = 'Gaji'), true,
  'new household seeds a locked Gaji');

select * from finish();
rollback;
