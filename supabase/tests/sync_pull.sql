begin;
create extension if not exists pgtap;
set local role postgres;
set local search_path = extensions, public;

select plan(50);

-- Household: Randy (owner) and Sari (partner). Wallets: shared Kas, Randy's private BCA,
-- Sari's private Mandiri.
insert into auth.users(id, email, raw_user_meta_data, is_sso_user, is_anonymous, created_at, updated_at)
values
  ('80000000-0000-0000-0000-000000000001', 'pull-randy@example.test',
    '{"display_name":"Randy"}', false, false, now(), now()),
  ('80000000-0000-0000-0000-000000000002', 'pull-sari@example.test',
    '{"display_name":"Sari"}', false, false, now(), now());
insert into public.households(id, name, owner_id, reporting_start_day)
values ('80000000-0000-0000-0000-000000000010', 'Rumah Sinkron', '80000000-0000-0000-0000-000000000001', 1);
insert into public.household_members(household_id, user_id, role, status)
values
  ('80000000-0000-0000-0000-000000000010', '80000000-0000-0000-0000-000000000001', 'OWNER', 'ACTIVE'),
  ('80000000-0000-0000-0000-000000000010', '80000000-0000-0000-0000-000000000002', 'MEMBER', 'ACTIVE');
insert into public.wallets(id, household_id, owner_id, name, wallet_type, opening_balance,
  is_shared, accepts_household_transfer, created_by)
values
  ('80000000-0000-0000-0000-000000000020', '80000000-0000-0000-0000-000000000010',
    '80000000-0000-0000-0000-000000000001', 'Kas', 'CASH', 1000, true, true,
    '80000000-0000-0000-0000-000000000001'),
  ('80000000-0000-0000-0000-000000000021', '80000000-0000-0000-0000-000000000010',
    '80000000-0000-0000-0000-000000000001', 'BCA', 'BANK_ACCOUNT', 1000, false, false,
    '80000000-0000-0000-0000-000000000001'),
  ('80000000-0000-0000-0000-000000000022', '80000000-0000-0000-0000-000000000010',
    '80000000-0000-0000-0000-000000000002', 'Mandiri Sari', 'BANK_ACCOUNT', 0, false, false,
    '80000000-0000-0000-0000-000000000002');

create temporary table pulls(name text primary key, body jsonb) on commit drop;
create temporary table ids(name text primary key, id uuid) on commit drop;
insert into ids values ('food', (select id from public.categories
  where household_id = '80000000-0000-0000-0000-000000000010'
    and scope = 'HOUSEHOLD' and direction = 'EXPENSE' and name = 'Makanan' limit 1));

select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000001', true);
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000001',
  'walletId', '80000000-0000-0000-0000-000000000020', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '120', 'description', 'Belanja bersama',
  'transactionDate', current_date, 'scope', 'HOUSEHOLD', 'privacyMode', 'HOUSEHOLD_VISIBLE'));
select public.post_transaction(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000002',
  'walletId', '80000000-0000-0000-0000-000000000021', 'categoryId', (select id from ids where name = 'food'),
  'kind', 'EXPENSE', 'amount', '250', 'description', 'Kado rahasia',
  'transactionDate', current_date, 'scope', 'PRIVATE', 'privacyMode', 'PRIVATE_SUMMARY'));
select public.post_transfer(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000003',
  'sourceWalletId', '80000000-0000-0000-0000-000000000021',
  'destinationWalletId', '80000000-0000-0000-0000-000000000022',
  'amount', '100', 'description', 'Uang belanja Sari', 'transactionDate', current_date));
insert into ids select 'shared', id from public.transaction_aggregates where description = 'Belanja bersama';
insert into ids select 'private', id from public.transaction_aggregates where description = 'Kado rahasia';
insert into ids select 'transfer', id from public.transaction_aggregates where description = 'Uang belanja Sari';

-- ---------- Snapshot ----------
insert into pulls values ('owner_snapshot', public.sync_pull(0, 200));
select is((select body->'snapshot' from pulls where name = 'owner_snapshot'), 'true'::jsonb,
  'cursor 0 is a snapshot');
select is((select count(*)::int from pulls, jsonb_array_elements(body->'transactions') t
    where name = 'owner_snapshot' and t->>'operation' = 'UPSERT' and (t->>'sequence')::bigint = 0),
  3, 'snapshot returns all visible rows as UPSERT with sequence 0');
select is((select (body->>'nextCursor')::bigint from pulls where name = 'owner_snapshot'),
  (select max(sequence) from public.sync_changes where household_id = '80000000-0000-0000-0000-000000000010'),
  'snapshot nextCursor is the current household sequence');
select is((select body->'hasMore' from pulls where name = 'owner_snapshot'), 'false'::jsonb,
  'snapshot has no more pages');
select is((select t->'row'->>'clientReferenceId' from pulls, jsonb_array_elements(body->'transactions') t
    where name = 'owner_snapshot' and t->>'id' = (select id::text from ids where name = 'private')),
  '81000000-0000-0000-0000-000000000002', 'owner receives own clientReferenceId');
select is((select (t->'row') - 'updatedAt' from pulls, jsonb_array_elements(body->'transactions') t
    where name = 'owner_snapshot' and t->>'id' = (select id::text from ids where name = 'shared')),
  jsonb_build_object('id', (select id from ids where name = 'shared'),
    'clientReferenceId', '81000000-0000-0000-0000-000000000001', 'kind', 'EXPENSE', 'status', 'POSTED',
    'scope', 'HOUSEHOLD', 'privacy', 'HOUSEHOLD_VISIBLE', 'ownerId', '80000000-0000-0000-0000-000000000001',
    'isOwner', true, 'transactionDate', current_date, 'amount', '120.00', 'direction', 'DEBIT',
    'description', 'Belanja bersama', 'walletId', '80000000-0000-0000-0000-000000000020', 'walletName', 'Kas',
    'counterpartWalletId', null, 'counterpartWalletName', null, 'counterpartName', null,
    'categoryId', (select id from ids where name = 'food'), 'categoryName', 'Makanan',
    'reversalOfId', null, 'correctionOfId', null, 'version', 1),
  'owner TxRow has the full shape');
select is((select jsonb_typeof(body->'wallets') || '/' || jsonb_typeof(body->'categories') || '/'
    || jsonb_typeof(body->'dashboard') from pulls where name = 'owner_snapshot'),
  'array/array/object', 'wallets/categories/dashboard present');
select is((select body->'wallets' from pulls where name = 'owner_snapshot'), public.list_wallets(),
  'wallets equal list_wallets()');
select is((select body->'categories' from pulls where name = 'owner_snapshot'), public.list_categories(null),
  'categories equal list_categories(null)');
select is((select body->'dashboard' from pulls where name = 'owner_snapshot'), public.dashboard_summary(),
  'dashboard equals dashboard_summary()');
select is((select t->'row'->>'direction' || '/' || (t->'row'->>'walletId') || '/' || (t->'row'->>'walletName')
    || '/' || (t->'row'->>'counterpartWalletId') || '/' || (t->'row'->>'counterpartWalletName')
    || '/' || (t->'row'->>'counterpartName')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'owner_snapshot' and t->>'id' = (select id::text from ids where name = 'transfer')),
  'DEBIT/80000000-0000-0000-0000-000000000021/BCA/80000000-0000-0000-0000-000000000022/Mandiri Sari/Sari',
  'sender transfer row carries both wallets');

-- Partner snapshot.
select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000002', true);
insert into pulls values ('partner_snapshot', public.sync_pull(0, 200));
select is((select count(*)::int from pulls, jsonb_array_elements(body->'transactions') t
    where name = 'partner_snapshot'), 3, 'partner snapshot has every household row');
select is((select jsonb_build_array(t->'row'->'amount', t->'row'->'description', t->'row'->'categoryName',
    t->'row'->'categoryId', t->'row'->'walletName', t->'row'->'walletId', t->'row'->'direction',
    t->'row'->'clientReferenceId', t->'row'->'isOwner', t->'row'->'privacy')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'partner_snapshot' and t->>'id' = (select id::text from ids where name = 'private')),
  '["250.00", null, null, null, null, null, null, null, false, "PRIVATE_SUMMARY"]'::jsonb,
  'PRIVATE_SUMMARY masked for partner');
select is((select t->'row'->>'direction' || '/' || (t->'row'->>'walletId') || '/' || (t->'row'->>'walletName')
    || '/' || (t->'row'->>'counterpartWalletId') || '/' || (t->'row'->>'counterpartWalletName')
    || '/' || (t->'row'->>'counterpartName') || '/' || (t->'row'->>'amount')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'partner_snapshot' and t->>'id' = (select id::text from ids where name = 'transfer')),
  'CREDIT/80000000-0000-0000-0000-000000000022/Mandiri Sari/80000000-0000-0000-0000-000000000021/BCA/Randy/100.00',
  'receiver transfer row is the CREDIT side with counterpart');
select is((select t->'row'->'clientReferenceId' from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'partner_snapshot' and t->>'id' = (select id::text from ids where name = 'transfer')),
  'null'::jsonb, 'partner never receives another owner''s clientReferenceId');

-- Masking matches list_transactions for every field both expose.
select is(
  (select jsonb_agg(jsonb_build_array(t->>'id', t->'row'->>'description', t->'row'->>'amount',
     t->'row'->>'direction', t->'row'->>'walletName', t->'row'->>'categoryName',
     t->'row'->>'counterpartName', t->'row'->>'counterpartWalletName') order by t->>'id')
   from pulls, jsonb_array_elements(body->'transactions') t where name = 'partner_snapshot'),
  (select jsonb_agg(jsonb_build_array(e->>'id', e->>'description', e->>'amount', e->>'direction',
     e->>'wallet_name', e->>'category_name', e->>'counterpart_name', e->>'counterpart_wallet_name')
     order by e->>'id')
   from jsonb_array_elements(public.list_transactions(200)) e),
  'partner rows match list_transactions masking');

-- ---------- Incremental ----------
insert into pulls values ('cursor_before_correction',
  jsonb_build_object('c', (select max(sequence) from public.sync_changes
    where household_id = '80000000-0000-0000-0000-000000000010')));
select is((select jsonb_array_length(public.sync_pull(
    (select (body->>'c')::bigint from pulls where name = 'cursor_before_correction'), 200)->'transactions')),
  0, 'nothing new after the snapshot cursor');

select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000001', true);
select public.correct_transaction(jsonb_build_object(
  'clientReferenceId', '81000000-0000-0000-0000-000000000004',
  'transactionId', (select id from ids where name = 'shared'),
  'correctedAmount', '110', 'reason', 'Salah ketik', 'correctionDate', current_date));
insert into ids select 'reversal', id from public.transaction_aggregates
  where reversal_of_id = (select id from ids where name = 'shared');
insert into ids select 'replacement', id from public.transaction_aggregates
  where correction_of_id = (select id from ids where name = 'shared');

select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000002', true);
insert into pulls values ('after_correction', public.sync_pull(
  (select (body->>'c')::bigint from pulls where name = 'cursor_before_correction'), 200));
select is((select body->'snapshot' from pulls where name = 'after_correction'), 'false'::jsonb,
  'cursor > 0 is not a snapshot');
select is((select t->>'operation' || '/' || (t->'row'->>'status')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_correction' and t->>'id' = (select id::text from ids where name = 'shared')),
  'UPSERT/REVERSED', 'corrected original arrives as REVERSED upsert');
select is((select t->>'operation' || '/' || (t->'row'->>'kind') || '/' || (t->'row'->>'reversalOfId')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_correction' and t->>'id' = (select id::text from ids where name = 'reversal')),
  'UPSERT/REVERSAL/' || (select id::text from ids where name = 'shared'), 'reversal links to original');
select is((select t->>'operation' || '/' || (t->'row'->>'correctionOfId') || '/' || (t->'row'->>'amount')
  from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_correction' and t->>'id' = (select id::text from ids where name = 'replacement')),
  'UPSERT/' || (select id::text from ids where name = 'shared') || '/110.00', 'replacement links to original');
select ok((select bool_and((t->>'sequence')::bigint > (select (body->>'c')::bigint from pulls
    where name = 'cursor_before_correction'))
  from pulls, jsonb_array_elements(body->'transactions') t where name = 'after_correction'),
  'incremental rows carry their sync sequence');
select is((select count(*)::int from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_correction'),
  (select count(distinct t->>'id')::int from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_correction'), 'each transaction appears once per page');

-- Paging.
insert into pulls values ('page1', public.sync_pull(
  (select (body->>'c')::bigint from pulls where name = 'cursor_before_correction'), 1));
select is((select jsonb_array_length(body->'transactions') || '/' || (body->>'hasMore')
  from pulls where name = 'page1'), '1/true', 'result_limit 1 gives one row and hasMore');
insert into pulls values ('page2', public.sync_pull((select (body->>'nextCursor')::bigint from pulls where name = 'page1'), 1));
select ok((select (body->>'nextCursor')::bigint from pulls where name = 'page2')
  > (select (body->>'nextCursor')::bigint from pulls where name = 'page1'), 'nextCursor advances');
select is((select jsonb_typeof(body->'wallets') || '/' || jsonb_typeof(body->'categories') || '/'
    || jsonb_typeof(body->'dashboard') from pulls where name = 'page2'),
  'array/array/object', 'incremental pages carry wallets/categories/dashboard');

-- ---------- Snapshot paging ----------
select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000001', true);
insert into pulls values ('snap1', public.sync_pull(0, 2));
insert into pulls values ('snap2', public.sync_pull(0, 2,
  (select (body->>'snapshotAfter')::uuid from pulls where name = 'snap1'),
  (select (body->>'nextCursor')::bigint from pulls where name = 'snap1')));
insert into pulls values ('snap3', public.sync_pull(0, 2,
  (select (body->>'snapshotAfter')::uuid from pulls where name = 'snap2'),
  (select (body->>'nextCursor')::bigint from pulls where name = 'snap2')));
select is((select string_agg(jsonb_array_length(body->'transactions') || '/' || (body->>'hasMore')
    || '/' || (body->>'snapshot'), ',' order by name) from pulls where name like 'snap_'),
  '2/true/true,2/true/true,1/false/true', 'snapshot pages of result_limit rows until hasMore is false');
select is((select count(distinct t->>'id')::int from pulls, jsonb_array_elements(body->'transactions') t
    where name like 'snap_'), (select count(*)::int from public.transaction_aggregates
    where household_id = '80000000-0000-0000-0000-000000000010'), 'snapshot pages cover every row once');
select is((select count(distinct body->>'nextCursor')::int from pulls where name like 'snap_'), 1,
  'nextCursor stays at the first page''s cursor across snapshot pages');
select is((select body->>'snapshotAfter' from pulls where name = 'snap3'),
  (select max(id::text) from public.transaction_aggregates
    where household_id = '80000000-0000-0000-0000-000000000010'),
  'snapshotAfter is the last id of the page');
select is((select body->'snapshotAfter' from pulls where name = 'page2'), 'null'::jsonb,
  'incremental pages carry no snapshotAfter');
select set_config('request.jwt.claim.sub', '80000000-0000-0000-0000-000000000002', true);

-- ---------- Cursor never passes a running transaction ----------
select ok(public.sync_change_settled('5'::xid8, '6'::xid8, null), 'a change older than xmin is settled');
select ok(not public.sync_change_settled('6'::xid8, '6'::xid8, null), 'a change at xmin may still be running');
select ok(public.sync_change_settled('7'::xid8, '6'::xid8, '7'::xid8), 'the reader''s own changes are visible');
select ok(not public.sync_change_settled('7'::xid8, '6'::xid8, '8'::xid8), 'other running changes are not');

-- Household 2 (no transactions of the caller): change A takes the lower sequence in transaction 1000
-- that is still running; change B takes a higher sequence in transaction 900 that has committed.
insert into public.households(id, name, owner_id, reporting_start_day)
values ('82000000-0000-0000-0000-000000000010', 'Rumah Urutan', '80000000-0000-0000-0000-000000000001', 1);
insert into public.sync_changes(household_id, entity, entity_id, operation, txid)
values ('82000000-0000-0000-0000-000000000010', 'TRANSACTION', '82000000-0000-0000-0000-0000000000aa', 'UPSERT',
  '1000'::xid8);
insert into public.sync_changes(household_id, entity, entity_id, operation, txid)
values ('82000000-0000-0000-0000-000000000010', 'TRANSACTION', '82000000-0000-0000-0000-0000000000bb', 'UPSERT',
  '900'::xid8);
insert into pulls values ('order', jsonb_build_object(
  'a', (select sequence from public.sync_changes where entity_id = '82000000-0000-0000-0000-0000000000aa'),
  'b', (select sequence from public.sync_changes where entity_id = '82000000-0000-0000-0000-0000000000bb')));
insert into pulls values ('order_running', public.sync_changes_page(
  '82000000-0000-0000-0000-000000000010', 0, 10, '1000'::xid8, null));
select is((select jsonb_build_array(body->'transactions'->0->>'id', jsonb_array_length(body->'transactions'),
    (body->>'nextCursor')::bigint = (select (body->>'b')::bigint from pulls where name = 'order'),
    body->'hasMore') from pulls where name = 'order_running'),
  '["82000000-0000-0000-0000-0000000000bb", 1, true, false]'::jsonb,
  'while A''s transaction runs only B is returned');
select is(public.sync_snapshot_cursor('82000000-0000-0000-0000-000000000010', '1000'::xid8, null),
  (select (body->>'b')::bigint from pulls where name = 'order'), 'snapshot cursor stops before running A');
select is(public.sync_snapshot_cursor('82000000-0000-0000-0000-000000000010', '900'::xid8, null), 0::bigint,
  'snapshot cursor is 0 while every change may still be running');
insert into pulls values ('order_done', public.sync_changes_page('82000000-0000-0000-0000-000000000010',
  (select (body->>'nextCursor')::bigint from pulls where name = 'order_running'), 10, '2000'::xid8, null));
select is((select jsonb_build_array(body->'transactions'->0->>'id', jsonb_array_length(body->'transactions'),
    (body->>'nextCursor')::bigint = (select (body->>'a')::bigint from pulls where name = 'order'))
    from pulls where name = 'order_done'),
  '["82000000-0000-0000-0000-0000000000aa", 1, true]'::jsonb,
  'after A commits, the cursor past B still brings A (lower sequence)');
select is((select jsonb_array_length(public.sync_changes_page('82000000-0000-0000-0000-000000000010',
    (select (body->>'nextCursor')::bigint from pulls where name = 'order_done'), 10, '2000'::xid8, null)
    ->'transactions')), 0, 'and nothing twice');

-- ---------- Re-emit when a wallet, category or person is renamed ----------
insert into pulls values ('cursor_before_rename',
  jsonb_build_object('c', (select max(sequence) from public.sync_changes
    where household_id = '80000000-0000-0000-0000-000000000010')));
update public.wallets set name = 'BCA Utama' where id = '80000000-0000-0000-0000-000000000021';
insert into pulls values ('after_wallet_rename', public.sync_pull(
  (select (body->>'c')::bigint from pulls where name = 'cursor_before_rename'), 200));
select is((select t->'row'->>'counterpartWalletName' from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_wallet_rename' and t->>'id' = (select id::text from ids where name = 'transfer')),
  'BCA Utama', 'wallet rename re-emits transactions on that wallet');
select is((select t->'row'->>'walletName' from pulls, jsonb_array_elements(body->'transactions') t
  where name = 'after_wallet_rename' and t->>'id' = (select id::text from ids where name = 'private')),
  null, 're-emitted private row stays masked for partner');

update pulls set body = jsonb_build_object('c', (select max(sequence) from public.sync_changes
    where household_id = '80000000-0000-0000-0000-000000000010')) where name = 'cursor_before_rename';
update public.categories set name = 'Makan' where id = (select id from ids where name = 'food');
select is((select t->'row'->>'categoryName' from jsonb_array_elements(public.sync_pull(
    (select (body->>'c')::bigint from pulls where name = 'cursor_before_rename'), 200)->'transactions') t
  where t->>'id' = (select id::text from ids where name = 'replacement')),
  'Makan', 'category rename re-emits transactions in that category');

update pulls set body = jsonb_build_object('c', (select max(sequence) from public.sync_changes
    where household_id = '80000000-0000-0000-0000-000000000010')) where name = 'cursor_before_rename';
update public.profiles set display_name = 'Randy P' where id = '80000000-0000-0000-0000-000000000001';
select is((select t->'row'->>'counterpartName' from jsonb_array_elements(public.sync_pull(
    (select (body->>'c')::bigint from pulls where name = 'cursor_before_rename'), 200)->'transactions') t
  where t->>'id' = (select id::text from ids where name = 'transfer')),
  'Randy P', 'display name change re-emits transfers between owners');

-- ---------- Tombstones ----------
update pulls set body = jsonb_build_object('c', (select max(sequence) from public.sync_changes
    where household_id = '80000000-0000-0000-0000-000000000010')) where name = 'cursor_before_rename';
insert into public.sync_changes(household_id, entity, entity_id, operation)
values ('80000000-0000-0000-0000-000000000010', 'TRANSACTION', '89000000-0000-0000-0000-000000000099', 'UPSERT');
select is((select jsonb_agg(t) from jsonb_array_elements(public.sync_pull(
    (select (body->>'c')::bigint from pulls where name = 'cursor_before_rename'), 200)->'transactions') t),
  jsonb_build_array(jsonb_build_object('sequence', (select max(sequence) from public.sync_changes),
    'operation', 'TOMBSTONE', 'id', '89000000-0000-0000-0000-000000000099', 'row', null)),
  'a change the caller cannot see is sent as TOMBSTONE');

-- ---------- Access ----------
select throws_like($test$ select public.sync_pull(-1, 10) $test$, '%VALIDATION_ERROR%', 'negative cursor rejected');
select ok(not has_function_privilege('anon', 'public.sync_pull(bigint, integer, uuid, bigint)', 'EXECUTE'),
  'anon cannot execute sync_pull');
select ok(has_function_privilege('authenticated', 'public.sync_pull(bigint, integer, uuid, bigint)', 'EXECUTE'),
  'authenticated can execute sync_pull');
select ok(not has_function_privilege('authenticated', 'public.sync_tx_row(uuid)', 'EXECUTE'),
  'sync_tx_row is internal');
select ok(not has_function_privilege('authenticated', 'public.sync_changes_page(uuid, bigint, integer, xid8, xid8)',
  'EXECUTE'), 'sync_changes_page is internal');

select * from finish();
rollback;
