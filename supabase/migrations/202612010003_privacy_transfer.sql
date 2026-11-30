-- Transparent privacy + transfers to the partner's wallets.
-- Spec: docs/superpowers/specs/2026-12-01-privacy-transfer-design.md
--
-- 1. PRIVATE_FULL no longer exists in practice: it is stored as PRIVATE_SUMMARY (the partner always
--    sees amount and date). The enum value stays so APK 0.1.0 can keep sending it.
-- 2. Every wallet is visible to all household members; wallets.partner_visible is kept but ignored.
-- 3. post_transfer accepts any active non-credit wallet of the household as destination; transfers
--    between owners are household-visible and list_transactions shows each side to its own party.

-- ---------- 1. Private transactions are always summaries ----------

create or replace function public.coerce_private_full()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.privacy = 'PRIVATE_FULL' then
    new.privacy := 'PRIVATE_SUMMARY';
  end if;
  return new;
end;
$$;
revoke all on function public.coerce_private_full() from public, anon, authenticated;

create trigger coerce_private_full before insert or update of privacy on public.transaction_aggregates
  for each row execute function public.coerce_private_full();
create trigger coerce_private_full before insert or update of privacy on public.credit_purchases
  for each row execute function public.coerce_private_full();
create trigger coerce_private_full before insert or update of privacy on public.recurring_obligations
  for each row execute function public.coerce_private_full();

-- Internal (not granted): converts stored PRIVATE_FULL rows; returns the number of rows changed.
create or replace function public.convert_private_full()
returns integer language plpgsql security definer set search_path = '' as $$
declare changed integer := 0; step integer;
begin
  update public.transaction_aggregates set privacy = 'PRIVATE_SUMMARY', updated_at = now(), version = version + 1
    where privacy = 'PRIVATE_FULL';
  get diagnostics step = row_count; changed := changed + step;
  update public.credit_purchases set privacy = 'PRIVATE_SUMMARY' where privacy = 'PRIVATE_FULL';
  get diagnostics step = row_count; changed := changed + step;
  update public.recurring_obligations set privacy = 'PRIVATE_SUMMARY' where privacy = 'PRIVATE_FULL';
  get diagnostics step = row_count; changed := changed + step;
  return changed;
end;
$$;
revoke all on function public.convert_private_full() from public, anon, authenticated;

select public.convert_private_full();

-- ---------- 2. Every wallet is visible to household members ----------
-- All callers (RLS policy, list_wallets, dashboard/forecast, export, sync) already restrict to the
-- caller's household, so the helper simply says "visible". partner_visible is kept but ignored.
create or replace function public.wallet_visible_to_me(wallet_owner uuid, wallet_shared boolean, wallet_partner_visible boolean)
returns boolean language sql stable set search_path = '' as $$
  select true;
$$;

create or replace function public.list_wallets()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', w.id, 'name', w.name, 'walletType', w.wallet_type,
    'balance', w.balance::text, 'lockedAmount', coalesce(f.locked, 0)::text,
    'availableBalance', (w.balance - coalesce(f.locked, 0))::text,
    'isShared', w.is_shared, 'acceptsHouseholdTransfer', w.accepts_household_transfer,
    'partnerVisible', true,
    'active', w.active, 'ownerId', w.owner_id, 'version', w.version
  ) order by w.active desc, w.name), '[]'::jsonb)
  from public.wallet_balances w
  left join lateral (select sum(amount) locked from public.locked_funds where wallet_id = w.id and active) f on true
  where w.household_id = public.my_active_household_id()
    and w.wallet_type not in ('CREDIT_CARD', 'PAYLATER');
$$;

-- ---------- 3. Transfers to any wallet of the household ----------
-- Source: active wallet owned by the caller (unchanged). Destination: any active non-credit wallet of
-- the same household, including the partner's private wallets. Transfers are always stored
-- HOUSEHOLD / HOUSEHOLD_VISIBLE, so a transfer between owners is fully visible to both of them.
create or replace function public.post_transfer(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '', extensions as $$
declare actor uuid := auth.uid(); household uuid := public.my_active_household_id(); source public.wallets;
  destination public.wallets; aggregate public.transaction_aggregates; transfer_record public.transfers;
  amount numeric; reference uuid; result jsonb; stored_hash text;
  incoming_hash text := encode(digest(payload::text, 'sha256'), 'hex');
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  if household is null then raise exception 'FORBIDDEN'; end if;
  begin amount := (payload->>'amount')::numeric; reference := (payload->>'clientReferenceId')::uuid;
  exception when others then raise exception 'VALIDATION_ERROR'; end;
  if amount <= 0 then raise exception 'VALIDATION_ERROR'; end if;
  select payload_hash, response_json into stored_hash, result from public.idempotency_records
  where actor_id = actor and operation = 'POST_TRANSFER' and client_reference_id = reference;
  if result is not null then
    if stored_hash <> incoming_hash then raise exception 'IDEMPOTENCY_CONFLICT'; end if;
    return result;
  end if;
  select * into source from public.wallets where id = (payload->>'sourceWalletId')::uuid and household_id = household and active;
  select * into destination from public.wallets where id = (payload->>'destinationWalletId')::uuid and household_id = household and active;
  if source.id is null or destination.id is null then raise exception 'NOT_FOUND: wallet'; end if;
  if source.id = destination.id then raise exception 'TRANSFER_SAME_WALLET'; end if;
  if source.owner_id <> actor then raise exception 'FORBIDDEN'; end if;
  if destination.wallet_type in ('CREDIT_CARD', 'PAYLATER') then raise exception 'FORBIDDEN: credit wallet'; end if;
  insert into public.transaction_aggregates(household_id, owner_id, kind, transaction_date, scope, privacy,
    description, client_reference_id, created_by)
  values (household, actor, 'TRANSFER', (payload->>'transactionDate')::date, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE',
    nullif(btrim(payload->>'description'), ''), reference, actor) returning * into aggregate;
  insert into public.transfers(aggregate_id, source_wallet_id, destination_wallet_id, amount)
  values (aggregate.id, source.id, destination.id, amount) returning * into transfer_record;
  insert into public.ledger_entries(aggregate_id, wallet_id, direction, amount)
  values (aggregate.id, source.id, 'DEBIT', amount), (aggregate.id, destination.id, 'CREDIT', amount);
  result := jsonb_build_object('id', aggregate.id, 'transferId', transfer_record.id, 'version', aggregate.version);
  insert into public.idempotency_records(actor_id, operation, client_reference_id, payload_hash, response_json)
  values (actor, 'POST_TRANSFER', reference, incoming_hash, result);
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, after_value)
  values (household, actor, 'TRANSFER', transfer_record.id, 'CREATE', to_jsonb(transfer_record));
  return result;
end;
$$;
revoke all on function public.post_transfer(jsonb) from public, anon;
grant execute on function public.post_transfer(jsonb) to authenticated;

-- Masking for the partner: amount and date always; description, category and wallet only when
-- household-visible. There is no PRIVATE_FULL exclusion any more (a row that still carries it is
-- treated as a summary).
-- Transfers: one row per party. The receiver of a transfer between owners gets the CREDIT entry,
-- everyone else the DEBIT entry. counterpart_name is the other party (null for transfers between
-- wallets of the same owner); counterpart_wallet_name is the wallet on the other side.
create or replace function public.list_transactions(result_limit integer default 50)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(row_data order by transaction_date desc, id desc), '[]'::jsonb)
  from (
    select a.id, a.transaction_date, a.kind::text, a.scope::text, a.status::text,
      case when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then a.description else null end description,
      e.amount::text amount,
      case when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then e.direction::text else null end direction,
      case
        when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> auth.uid() then 'Kredit pribadi'
        when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then w.name else null end wallet_name,
      case when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then c.name else null end category_name,
      a.owner_id = auth.uid() is_owner,
      case when t.id is not null and sw.owner_id <> dw.owner_id
        and (a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE') then
        (select p.display_name from public.profiles p
          where p.id = case when e.direction = 'CREDIT' then sw.owner_id else dw.owner_id end)
      end counterpart_name,
      case when t.id is not null and (a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE') then
        case
          when ow.wallet_type in ('CREDIT_CARD', 'PAYLATER') and ow.owner_id <> auth.uid() then 'Kredit pribadi'
          else ow.name end
      end counterpart_wallet_name
    from public.transaction_aggregates a
    join public.ledger_entries e on e.aggregate_id = a.id
    join public.wallets w on w.id = e.wallet_id
    left join public.categories c on c.id = e.category_id
    left join public.transfers t on a.kind = 'TRANSFER' and t.aggregate_id = a.id
    left join public.wallets sw on sw.id = t.source_wallet_id
    left join public.wallets dw on dw.id = t.destination_wallet_id
    left join public.wallets ow on ow.id = case when e.direction = 'CREDIT' then sw.id else dw.id end
    where a.household_id = public.my_active_household_id()
      and (a.kind <> 'TRANSFER' or e.direction = (case
        when dw.owner_id = auth.uid() and sw.owner_id <> auth.uid() then 'CREDIT' else 'DEBIT' end)::public.entry_direction)
      and (a.kind <> 'BILL_PAYMENT' or e.direction = 'DEBIT')
    order by a.transaction_date desc, a.id desc limit least(greatest(result_limit, 1), 200)
  ) row_data;
$$;
