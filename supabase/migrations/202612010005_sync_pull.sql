-- Offline-first: sync_pull sends masked transaction rows from the sync_changes cursor (or a paged
-- snapshot), plus the (small) wallet list, category list and dashboard summary in full on every page.
-- Spec: docs/superpowers/specs/2026-11-30-offline-first-design.md
--
-- Masking follows list_transactions as of 202612010003_privacy_transfer.sql:
--   * every transaction of the household is visible; detail (description, direction, wallet,
--     category, counterpart) only for the owner or when HOUSEHOLD_VISIBLE;
--   * a credit wallet of another member is shown as "Kredit pribadi" (id hidden);
--   * a transfer is emitted as each party sees it: the receiver of a transfer between owners gets the
--     CREDIT side, everyone else the DEBIT side; counterpartWallet* is the other side and
--     counterpartName the other person (null for transfers between wallets of one owner).

-- TxRow for auth.uid(), or null when the caller may not see the transaction.
create or replace function public.sync_tx_row(target_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  viewer uuid := auth.uid();
  agg public.transaction_aggregates; tr public.transfers;
  sw public.wallets; dw public.wallets; w public.wallets; ow public.wallets;
  entry public.ledger_entries; cat public.categories;
  detail boolean; side public.entry_direction; other_person uuid;
begin
  if viewer is null then return null; end if;
  select * into agg from public.transaction_aggregates a
    where a.id = target_id and a.household_id = public.my_active_household_id();
  if agg.id is null then return null; end if;
  detail := agg.owner_id = viewer or agg.privacy = 'HOUSEHOLD_VISIBLE';

  if agg.kind = 'TRANSFER' then
    select * into tr from public.transfers t where t.aggregate_id = agg.id;
    select * into sw from public.wallets x where x.id = tr.source_wallet_id;
    select * into dw from public.wallets x where x.id = tr.destination_wallet_id;
    side := case when dw.owner_id = viewer and sw.owner_id <> viewer
      then 'CREDIT'::public.entry_direction else 'DEBIT'::public.entry_direction end;
    select * into entry from public.ledger_entries e where e.aggregate_id = agg.id and e.direction = side
      order by e.created_at, e.id limit 1;
    if side = 'CREDIT' then ow := sw; other_person := sw.owner_id;
    else ow := dw; other_person := dw.owner_id; end if;
    if sw.owner_id = dw.owner_id then other_person := null; end if;
  else
    select * into entry from public.ledger_entries e where e.aggregate_id = agg.id
      order by (e.direction = 'DEBIT') desc, e.created_at, e.id limit 1;
  end if;
  if entry.id is null then return null; end if;
  select * into w from public.wallets x where x.id = entry.wallet_id;
  select * into cat from public.categories x where x.id = entry.category_id;

  return jsonb_build_object(
    'id', agg.id,
    'clientReferenceId', case when agg.owner_id = viewer then agg.client_reference_id end,
    'kind', agg.kind, 'status', agg.status, 'scope', agg.scope, 'privacy', agg.privacy,
    'ownerId', agg.owner_id, 'isOwner', agg.owner_id = viewer,
    'transactionDate', agg.transaction_date,
    'amount', entry.amount::text,
    'direction', case when detail then entry.direction end,
    'description', case when detail then agg.description end,
    'walletId', case
      when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> viewer then null
      when detail then w.id end,
    'walletName', case
      when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> viewer then 'Kredit pribadi'
      when detail then w.name end,
    'counterpartWalletId', case when tr.id is not null and detail then
      case when ow.wallet_type in ('CREDIT_CARD', 'PAYLATER') and ow.owner_id <> viewer then null
        else ow.id end end,
    'counterpartWalletName', case when tr.id is not null and detail then
      case when ow.wallet_type in ('CREDIT_CARD', 'PAYLATER') and ow.owner_id <> viewer then 'Kredit pribadi'
        else ow.name end end,
    'counterpartName', case when tr.id is not null and detail and other_person is not null then
      (select p.display_name from public.profiles p where p.id = other_person) end,
    'categoryId', case when detail then cat.id end,
    'categoryName', case when detail then cat.name end,
    'reversalOfId', agg.reversal_of_id,
    'correctionOfId', agg.correction_of_id,
    'updatedAt', agg.updated_at,
    'version', agg.version);
end;
$$;

-- ---------- Cursor safety ----------
-- sequence values are taken when a change is written but become visible when its transaction commits,
-- so a lower sequence can appear after a higher one. A cursor on sequence alone would skip it forever.
-- Every change therefore records its writing transaction, and the cursor walks changes in
-- (txid, sequence) order and never passes a transaction that may still be running: only changes of
-- transactions older than the snapshot's xmin ("settled": committed or aborted, never changing again)
-- are returned. The client keeps a plain bigint cursor: the sequence of the last change it received,
-- whose txid is looked up to resume.
alter table public.sync_changes add column txid xid8 not null default pg_current_xact_id();
create index sync_changes_household_txid_idx on public.sync_changes(household_id, txid, sequence);

-- Whether a change of transaction change_txid is final for a reader whose oldest running transaction is
-- horizon (pg_snapshot_xmin). own is the reader's transaction (only set when it wrote changes itself,
-- e.g. in tests); its changes are visible to it.
create or replace function public.sync_change_settled(change_txid xid8, horizon xid8, own xid8)
returns boolean language sql immutable set search_path = '' as $$
  select change_txid < horizon or (own is not null and change_txid = own);
$$;

-- Cursor a snapshot taken now can hand out: the last settled change of the household (0 when none).
create or replace function public.sync_snapshot_cursor(household uuid, horizon xid8, own xid8)
returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce((select s.sequence from public.sync_changes s
    where s.household_id = household and public.sync_change_settled(s.txid, horizon, own)
    order by s.txid desc, s.sequence desc limit 1), 0);
$$;

-- One page of TRANSACTION changes after cursor_value for auth.uid(): each transaction once (its latest
-- change in the page), invisible ones as TOMBSTONE. horizon/own as in sync_change_settled.
create or replace function public.sync_changes_page(
  household uuid, cursor_value bigint, result_limit integer, horizon xid8, own xid8)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  cursor_txid xid8; last_txid xid8; last_sequence bigint; tx_rows jsonb;
begin
  -- Resume after the cursor's change. A cursor whose change is gone resends everything after it.
  select s.txid into cursor_txid from public.sync_changes s
    where s.household_id = household and s.sequence = cursor_value;
  cursor_txid := coalesce(cursor_txid, '0'::xid8);

  with page as (
    select s.sequence, s.txid, s.entity_id from public.sync_changes s
    where s.household_id = household and s.entity = 'TRANSACTION'
      and (s.txid, s.sequence) > (cursor_txid, cursor_value)
      and public.sync_change_settled(s.txid, horizon, own)
    order by s.txid, s.sequence limit result_limit
  ), latest as (
    select distinct on (p.entity_id) p.entity_id, p.sequence, p.txid from page p
    order by p.entity_id, p.txid desc, p.sequence desc
  ), last_change as (
    select p.txid, p.sequence from page p order by p.txid desc, p.sequence desc limit 1
  )
  select
    (select coalesce(jsonb_agg(jsonb_build_object(
        'sequence', l.sequence,
        'operation', case when x.r is null then 'TOMBSTONE' else 'UPSERT' end,
        'id', l.entity_id, 'row', x.r) order by l.txid, l.sequence), '[]'::jsonb)
      from latest l cross join lateral (select public.sync_tx_row(l.entity_id) r) x),
    (select c.txid from last_change c), (select c.sequence from last_change c)
    into tx_rows, last_txid, last_sequence;
  if last_sequence is null then
    return jsonb_build_object('transactions', '[]'::jsonb, 'nextCursor', cursor_value, 'hasMore', false);
  end if;

  return jsonb_build_object('transactions', tx_rows, 'nextCursor', last_sequence,
    'hasMore', exists(select 1 from public.sync_changes s
      where s.household_id = household and s.entity = 'TRANSACTION'
        and (s.txid, s.sequence) > (last_txid, last_sequence)
        and public.sync_change_settled(s.txid, horizon, own)));
end;
$$;

-- cursor_value = 0: snapshot of every visible transaction (sequence 0), paged by id: the first page
-- (snapshot_after null) fixes nextCursor at the snapshot's safe cursor (sync_snapshot_cursor); later
-- pages pass the last page's snapshotAfter and that nextCursor as snapshot_cursor and get it back
-- unchanged. hasMore says whether another snapshot page follows. Changes made while paging come after
-- that cursor, so the next incremental pull brings them.
-- cursor_value > 0: one page of TRANSACTION changes after the cursor (sync_changes_page).
create or replace function public.sync_pull(cursor_value bigint default 0, result_limit integer default 200,
  snapshot_after uuid default null, snapshot_cursor bigint default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  household uuid := public.my_active_household_id();
  horizon xid8 := pg_snapshot_xmin(pg_current_snapshot());
  own xid8 := pg_current_xact_id_if_assigned();
  tx_rows jsonb; next_cursor bigint; has_more boolean := false; last_id uuid; page jsonb;
  scanned uuid[];
  is_snapshot boolean := cursor_value = 0;
begin
  if auth.uid() is null or household is null then raise exception 'FORBIDDEN'; end if;
  if cursor_value is null or cursor_value < 0 or result_limit is null or result_limit not between 1 and 500
    or snapshot_cursor < 0 then
    raise exception 'VALIDATION_ERROR';
  end if;

  if is_snapshot then
    next_cursor := case when snapshot_after is not null and snapshot_cursor is not null then snapshot_cursor
      else public.sync_snapshot_cursor(household, horizon, own) end;
    select array_agg(a.id order by a.id) into scanned from (
      select a.id from public.transaction_aggregates a
      where a.household_id = household and (snapshot_after is null or a.id > snapshot_after)
      order by a.id limit result_limit) a;
    last_id := scanned[array_length(scanned, 1)];
    select coalesce(jsonb_agg(jsonb_build_object('sequence', 0, 'operation', 'UPSERT', 'id', x.id, 'row', x.r)
        order by x.id), '[]'::jsonb)
      into tx_rows
      from (select s.id, public.sync_tx_row(s.id) r from unnest(scanned) s(id)) x
      where x.r is not null;
    has_more := last_id is not null and exists(select 1 from public.transaction_aggregates a
      where a.household_id = household and a.id > last_id);
  else
    page := public.sync_changes_page(household, cursor_value, result_limit, horizon, own);
    tx_rows := page->'transactions';
    next_cursor := (page->>'nextCursor')::bigint;
    has_more := (page->>'hasMore')::boolean;
  end if;

  return jsonb_build_object(
    'transactions', tx_rows,
    'wallets', public.list_wallets(),
    'categories', public.list_categories(null),
    'dashboard', public.dashboard_summary(),
    'nextCursor', next_cursor, 'hasMore', has_more, 'snapshot', is_snapshot,
    'snapshotAfter', case when is_snapshot then last_id end);
end;
$$;

-- Re-emit transactions whose displayed row changes without the transaction itself changing.
create or replace function public.reemit_wallet_transactions()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sync_changes(household_id, entity, entity_id, operation)
  select a.household_id, 'TRANSACTION', a.id, 'UPSERT' from public.transaction_aggregates a
  where exists (select 1 from public.ledger_entries e where e.aggregate_id = a.id and e.wallet_id = new.id);
  return null;
end;
$$;

create or replace function public.reemit_category_transactions()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sync_changes(household_id, entity, entity_id, operation)
  select a.household_id, 'TRANSACTION', a.id, 'UPSERT' from public.transaction_aggregates a
  where exists (select 1 from public.ledger_entries e where e.aggregate_id = a.id and e.category_id = new.id);
  return null;
end;
$$;

create or replace function public.reemit_profile_transfers()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sync_changes(household_id, entity, entity_id, operation)
  select a.household_id, 'TRANSACTION', a.id, 'UPSERT'
  from public.transfers t
  join public.transaction_aggregates a on a.id = t.aggregate_id
  join public.wallets sw on sw.id = t.source_wallet_id
  join public.wallets dw on dw.id = t.destination_wallet_id
  where sw.owner_id <> dw.owner_id and (sw.owner_id = new.id or dw.owner_id = new.id);
  return null;
end;
$$;

create trigger sync_wallet_reemit after update of name on public.wallets
  for each row when (old.name is distinct from new.name)
  execute function public.reemit_wallet_transactions();
create trigger sync_category_reemit after update of name on public.categories
  for each row when (old.name is distinct from new.name)
  execute function public.reemit_category_transactions();
create trigger sync_profile_reemit after update of display_name on public.profiles
  for each row when (old.display_name is distinct from new.display_name)
  execute function public.reemit_profile_transfers();

revoke all on function public.sync_tx_row(uuid), public.reemit_wallet_transactions(),
  public.reemit_category_transactions(), public.reemit_profile_transfers(),
  public.sync_change_settled(xid8, xid8, xid8), public.sync_snapshot_cursor(uuid, xid8, xid8),
  public.sync_changes_page(uuid, bigint, integer, xid8, xid8) from public, anon, authenticated;
revoke all on function public.sync_pull(bigint, integer, uuid, bigint) from public, anon;
grant execute on function public.sync_pull(bigint, integer, uuid, bigint) to authenticated;
