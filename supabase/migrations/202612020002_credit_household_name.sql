-- A HOUSEHOLD credit account (card/PayLater) is shared, so its wallet name is shown to both members.
-- Only a credit wallet of another member that is not a HOUSEHOLD credit account stays "Kredit pribadi".
-- sync_tx_row is copied from 202612010005_sync_pull.sql with that extra condition.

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
      when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> viewer
        and not exists (select 1 from public.credit_accounts ca where ca.wallet_id = w.id and ca.scope = 'HOUSEHOLD') then null
      when detail then w.id end,
    'walletName', case
      when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> viewer
        and not exists (select 1 from public.credit_accounts ca where ca.wallet_id = w.id and ca.scope = 'HOUSEHOLD') then 'Kredit pribadi'
      when detail then w.name end,
    'counterpartWalletId', case when tr.id is not null and detail then
      case when ow.wallet_type in ('CREDIT_CARD', 'PAYLATER') and ow.owner_id <> viewer
        and not exists (select 1 from public.credit_accounts ca where ca.wallet_id = ow.id and ca.scope = 'HOUSEHOLD') then null
        else ow.id end end,
    'counterpartWalletName', case when tr.id is not null and detail then
      case when ow.wallet_type in ('CREDIT_CARD', 'PAYLATER') and ow.owner_id <> viewer
        and not exists (select 1 from public.credit_accounts ca where ca.wallet_id = ow.id and ca.scope = 'HOUSEHOLD') then 'Kredit pribadi'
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

-- Re-emit existing household credit card transactions so synced clients refresh the wallet name.
insert into public.sync_changes(household_id, entity, entity_id, operation)
select distinct a.household_id, 'TRANSACTION', a.id, 'UPSERT'
from public.transaction_aggregates a
join public.ledger_entries e on e.aggregate_id = a.id
join public.credit_accounts ca on ca.wallet_id = e.wallet_id and ca.scope = 'HOUSEHOLD';
