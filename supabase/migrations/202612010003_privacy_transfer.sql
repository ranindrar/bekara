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

-- Partner rows: amount and date always; description, category and wallet only when household-visible.
-- No PRIVATE_FULL exclusion: a row that somehow still carries it is treated as a summary.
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
      a.owner_id = auth.uid() is_owner
    from public.transaction_aggregates a
    join public.ledger_entries e on e.aggregate_id = a.id
    join public.wallets w on w.id = e.wallet_id
    left join public.categories c on c.id = e.category_id
    where a.household_id = public.my_active_household_id()
      and (a.kind <> 'TRANSFER' or e.direction = 'DEBIT')
      and (a.kind <> 'BILL_PAYMENT' or e.direction = 'DEBIT')
    order by a.transaction_date desc, a.id desc limit least(greatest(result_limit, 1), 200)
  ) row_data;
$$;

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
