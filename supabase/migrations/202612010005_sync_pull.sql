-- Offline-first: sync_pull sends masked transaction rows from the sync_changes cursor, plus the
-- (small) wallet list, category list and dashboard summary in full on every page.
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

-- cursor_value = 0: snapshot of every visible transaction (sequence 0), nextCursor = the household's
-- current sync sequence. cursor_value > 0: one page of TRANSACTION changes after the cursor; each
-- transaction appears once (latest sequence), invisible ones as TOMBSTONE.
create or replace function public.sync_pull(cursor_value bigint default 0, result_limit integer default 200)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  household uuid := public.my_active_household_id();
  tx_rows jsonb; next_cursor bigint; has_more boolean := false;
  is_snapshot boolean := cursor_value = 0;
begin
  if auth.uid() is null or household is null then raise exception 'FORBIDDEN'; end if;
  if cursor_value is null or cursor_value < 0 or result_limit is null or result_limit not between 1 and 500 then
    raise exception 'VALIDATION_ERROR';
  end if;

  if is_snapshot then
    select coalesce(max(s.sequence), 0) into next_cursor from public.sync_changes s
      where s.household_id = household;
    select coalesce(jsonb_agg(jsonb_build_object('sequence', 0, 'operation', 'UPSERT', 'id', x.id, 'row', x.r)
        order by x.transaction_date, x.id), '[]'::jsonb)
      into tx_rows
      from (select a.id, a.transaction_date, public.sync_tx_row(a.id) r
        from public.transaction_aggregates a where a.household_id = household) x
      where x.r is not null;
  else
    with page as (
      select s.sequence, s.entity_id from public.sync_changes s
      where s.household_id = household and s.entity = 'TRANSACTION' and s.sequence > cursor_value
      order by s.sequence limit result_limit
    ), latest as (
      select p.entity_id, max(p.sequence) seq from page p group by p.entity_id
    )
    select coalesce(jsonb_agg(jsonb_build_object(
        'sequence', l.seq,
        'operation', case when x.r is null then 'TOMBSTONE' else 'UPSERT' end,
        'id', l.entity_id, 'row', x.r) order by l.seq), '[]'::jsonb),
      (select max(p.sequence) from page p)
      into tx_rows, next_cursor
      from latest l cross join lateral (select public.sync_tx_row(l.entity_id) r) x;
    next_cursor := coalesce(next_cursor, cursor_value);
    has_more := exists(select 1 from public.sync_changes s where s.household_id = household
      and s.entity = 'TRANSACTION' and s.sequence > next_cursor);
  end if;

  return jsonb_build_object(
    'transactions', tx_rows,
    'wallets', public.list_wallets(),
    'categories', public.list_categories(null),
    'dashboard', public.dashboard_summary(),
    'nextCursor', next_cursor, 'hasMore', has_more, 'snapshot', is_snapshot);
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
  public.reemit_category_transactions(), public.reemit_profile_transfers() from public, anon, authenticated;
revoke all on function public.sync_pull(bigint, integer) from public, anon;
grant execute on function public.sync_pull(bigint, integer) to authenticated;
