-- Per-wallet partner visibility.
-- A private (non-shared) wallet can be hidden from other household members by its owner.
-- Shared wallets are always visible. Existing wallets keep today's behaviour (visible).

alter table public.wallets add column partner_visible boolean not null default true;
comment on column public.wallets.partner_visible is
  'Owner-controlled: when false and the wallet is not shared, other household members cannot see it.';

create or replace function public.wallet_visible_to_me(wallet_owner uuid, wallet_shared boolean, wallet_partner_visible boolean)
returns boolean language sql stable set search_path = '' as $$
  select coalesce(wallet_owner = auth.uid(), false) or wallet_shared or wallet_partner_visible;
$$;
revoke all on function public.wallet_visible_to_me(uuid, boolean, boolean) from public, anon;
grant execute on function public.wallet_visible_to_me(uuid, boolean, boolean) to authenticated;

-- wallet_balances: append the new column (security_invoker keeps RLS of the caller).
create or replace view public.wallet_balances with (security_invoker = true) as
  select w.id, w.household_id, w.owner_id, w.name, w.wallet_type, w.opening_balance, w.is_shared,
    w.accepts_household_transfer, w.active, w.created_by, w.created_at, w.updated_at, w.version,
    w.opening_balance + coalesce(sum(case e.direction when 'CREDIT' then e.amount else -e.amount end), 0) as balance,
    w.partner_visible
  from public.wallets w
  left join public.ledger_entries e on e.wallet_id = w.id
  group by w.id;

-- RLS: hidden private wallets are readable only by their owner.
drop policy if exists wallets_member_read on public.wallets;
create policy wallets_member_read on public.wallets for select using (
  public.is_active_household_member(household_id)
  and (
    owner_id = auth.uid()
    or (wallet_type not in ('CREDIT_CARD', 'PAYLATER')
      and public.wallet_visible_to_me(owner_id, is_shared, partner_visible))
    or exists (select 1 from public.credit_accounts a where a.wallet_id = wallets.id and a.scope = 'HOUSEHOLD')
  )
);

create or replace function public.create_wallet(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid := auth.uid(); household uuid := public.my_active_household_id(); created public.wallets;
  requested_type public.wallet_type; requested_visible boolean;
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  if household is null then raise exception 'FORBIDDEN'; end if;
  begin
    requested_type := (payload->>'walletType')::public.wallet_type;
    requested_visible := coalesce((payload->>'partnerVisible')::boolean, true);
  exception when others then raise exception 'VALIDATION_ERROR'; end;
  if requested_type in ('CREDIT_CARD', 'PAYLATER') then raise exception 'CREDIT_ACCOUNT_REQUIRED'; end if;
  if char_length(btrim(payload->>'name')) not between 1 and 80 then raise exception 'VALIDATION_ERROR: wallet name'; end if;
  insert into public.wallets(household_id, owner_id, name, wallet_type, opening_balance,
    is_shared, accepts_household_transfer, partner_visible, created_by)
  values (household, actor, btrim(payload->>'name'), requested_type,
    coalesce((payload->>'openingBalance')::numeric, 0), coalesce((payload->>'isShared')::boolean, false),
    coalesce((payload->>'acceptsHouseholdTransfer')::boolean, false), requested_visible, actor)
  returning * into created;
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, after_value)
  values (household, actor, 'WALLET', created.id, 'CREATE', to_jsonb(created));
  return jsonb_build_object('id', created.id, 'name', created.name, 'version', created.version);
end;
$$;

create or replace function public.update_wallet(wallet_id uuid, expected_version integer, patch jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid := auth.uid(); old_record public.wallets; changed public.wallets;
begin
  select * into old_record from public.wallets where id = wallet_id and household_id = public.my_active_household_id() for update;
  if old_record.id is null then raise exception 'NOT_FOUND'; end if;
  if old_record.owner_id <> actor then raise exception 'FORBIDDEN'; end if;
  if old_record.version <> expected_version then raise exception 'VERSION_CONFLICT'; end if;
  begin
    update public.wallets set
      name = coalesce(nullif(btrim(patch->>'name'), ''), name),
      is_shared = coalesce((patch->>'isShared')::boolean, is_shared),
      accepts_household_transfer = coalesce((patch->>'acceptsHouseholdTransfer')::boolean, accepts_household_transfer),
      partner_visible = coalesce((patch->>'partnerVisible')::boolean, partner_visible),
      active = coalesce((patch->>'active')::boolean, active), updated_at = now(), version = version + 1
    where id = wallet_id returning * into changed;
  exception when invalid_text_representation then raise exception 'VALIDATION_ERROR'; end;
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, before_value, after_value)
  values (changed.household_id, actor, 'WALLET', changed.id, 'UPDATE', to_jsonb(old_record), to_jsonb(changed));
  return jsonb_build_object('id', changed.id, 'name', changed.name, 'version', changed.version);
end;
$$;

create or replace function public.list_wallets()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', w.id, 'name', w.name, 'walletType', w.wallet_type,
    'balance', w.balance::text, 'lockedAmount', coalesce(f.locked, 0)::text,
    'availableBalance', (w.balance - coalesce(f.locked, 0))::text,
    'isShared', w.is_shared, 'acceptsHouseholdTransfer', w.accepts_household_transfer,
    'partnerVisible', w.partner_visible,
    'active', w.active, 'ownerId', w.owner_id, 'version', w.version
  ) order by w.active desc, w.name), '[]'::jsonb)
  from public.wallet_balances w
  left join lateral (select sum(amount) locked from public.locked_funds where wallet_id = w.id and active) f on true
  where w.household_id = public.my_active_household_id()
    and w.wallet_type not in ('CREDIT_CARD', 'PAYLATER')
    and public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible);
$$;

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
        when not public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible) then
          case when a.privacy = 'HOUSEHOLD_VISIBLE' then 'Dompet pribadi' else null end
        when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then w.name else null end wallet_name,
      case when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then c.name else null end category_name,
      a.owner_id = auth.uid() is_owner
    from public.transaction_aggregates a
    join public.ledger_entries e on e.aggregate_id = a.id
    join public.wallets w on w.id = e.wallet_id
    left join public.categories c on c.id = e.category_id
    where a.household_id = public.my_active_household_id()
      and (a.owner_id = auth.uid() or a.scope = 'HOUSEHOLD' or a.privacy = 'PRIVATE_SUMMARY')
      and not (a.owner_id <> auth.uid() and a.privacy = 'PRIVATE_FULL')
      and (a.kind <> 'TRANSFER' or e.direction = 'DEBIT')
      and (a.kind <> 'BILL_PAYMENT' or e.direction = 'DEBIT')
    order by a.transaction_date desc, a.id desc limit least(greatest(result_limit, 1), 200)
  ) row_data;
$$;

create or replace function public.dashboard_summary()
returns jsonb language sql stable security definer set search_path = '' as $$
  with balances as (
    select coalesce(sum(balance), 0) total from public.wallet_balances
    where household_id = public.my_active_household_id() and active
      and wallet_type not in ('CREDIT_CARD', 'PAYLATER')
      and public.wallet_visible_to_me(owner_id, is_shared, partner_visible)
  ), flow as (
    select
      coalesce(sum(case when a.kind = 'INCOME' and e.direction = 'CREDIT' then e.amount
        when a.kind = 'REVERSAL' and e.direction = 'DEBIT' and c.direction = 'INCOME' then -e.amount else 0 end), 0) income,
      coalesce(sum(case when a.kind = 'EXPENSE' and e.direction = 'DEBIT' then e.amount
        when a.kind = 'REVERSAL' and e.direction = 'CREDIT' and c.direction = 'EXPENSE' then -e.amount else 0 end), 0) expense
    from public.transaction_aggregates a join public.ledger_entries e on e.aggregate_id = a.id
    left join public.categories c on c.id = e.category_id
    where a.household_id = public.my_active_household_id() and a.scope = 'HOUSEHOLD'
      and date_trunc('month', a.transaction_date) = date_trunc('month', current_date)
  ) select jsonb_build_object('totalBalance', balances.total::text,
    'monthlyIncome', greatest(flow.income, 0)::text,
    'monthlyExpense', greatest(flow.expense, 0)::text)
  from balances cross join flow;
$$;

create or replace function public.forecast_summary()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare household uuid := public.my_active_household_id(); current_period public.financial_periods;
  cash_balance numeric; locked numeric; routine numeric; available numeric; daily numeric;
  days_remaining integer; health text; budget_need numeric; obligation_need numeric; credit_need numeric;
begin
  current_period := public.ensure_financial_period(household, auth.uid(), 'HOUSEHOLD', current_date);
  perform public.generate_obligation_occurrences(greatest(current_period.end_date - current_date, 1));
  select coalesce(sum(balance), 0) into cash_balance from public.wallet_balances
    where household_id = household and active and wallet_type in ('BANK_ACCOUNT', 'CASH', 'E_WALLET', 'SAVING', 'OTHER')
      and public.wallet_visible_to_me(owner_id, is_shared, partner_visible);
  select coalesce(sum(f.amount), 0) into locked from public.locked_funds f
    join public.wallets w on w.id = f.wallet_id
    where f.household_id = household and f.active and w.active
      and w.wallet_type in ('BANK_ACCOUNT', 'CASH', 'E_WALLET', 'SAVING', 'OTHER')
      and public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible);
  select coalesce(sum(greatest((b.amount - greatest(coalesce(spent.amount, 0), 0)), 0)), 0) into budget_need
  from public.budgets b join public.categories c on c.id = b.category_id
  left join lateral (
    select sum(case when a.kind = 'EXPENSE' and e.direction = 'DEBIT' then e.amount
      when a.kind = 'REVERSAL' and e.direction = 'CREDIT' then -e.amount else 0 end) amount
    from public.transaction_aggregates a join public.ledger_entries e on e.aggregate_id = a.id
    where a.kind in ('EXPENSE', 'REVERSAL') and e.category_id = b.category_id
      and a.transaction_date between current_period.start_date and current_period.end_date and a.scope = b.scope
  ) spent on true
  where b.period_id = current_period.id and b.active and c.necessity_type = 'REQUIRED';
  select coalesce(sum(x.estimated_amount), 0) into obligation_need
  from public.obligation_occurrences x join public.recurring_obligations o on o.id = x.obligation_id
  where x.household_id = household and x.status = 'PENDING'
    and x.due_date between current_date and current_period.end_date
    and not exists (select 1 from public.budgets b where b.period_id = current_period.id
      and b.category_id = o.category_id and b.active);
  credit_need := coalesce((public.credit_forecast()->>'householdReserve')::numeric, 0);
  routine := budget_need + obligation_need + credit_need;
  available := cash_balance - locked - routine;
  days_remaining := greatest(current_period.end_date - current_date + 1, 1);
  daily := greatest(available, 0) / days_remaining;
  health := case when available < 0 then 'DEFICIT_RISK'
    when cash_balance > 0 and available < cash_balance * 0.20 then 'CONTROL_NEEDED' else 'SAFE' end;
  return jsonb_build_object('periodId', current_period.id, 'periodEnd', current_period.end_date,
    'cashBalance', cash_balance::text, 'lockedFunds', locked::text,
    'routineNeeds', routine::text, 'requiredBudgetRemaining', budget_need::text,
    'unbudgetedObligations', obligation_need::text, 'creditHouseholdReserve', credit_need::text,
    'availableCash', available::text, 'remainingDays', days_remaining,
    'safeDailyLimit', daily::text, 'health', health);
end;
$$;

create or replace function public.export_my_data()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare household uuid := public.my_active_household_id(); result jsonb;
begin
  if household is null then raise exception 'FORBIDDEN'; end if;
  select jsonb_build_object(
    'schemaVersion', 3,
    'exportedAt', now(),
    'household', (select to_jsonb(h) - 'owner_id' from public.households h where h.id = household),
    'profile', (select to_jsonb(p) from public.profiles p where p.id = auth.uid()),
    'wallets', (select coalesce(jsonb_agg(to_jsonb(w)), '[]'::jsonb)
      from public.wallet_balances w where w.household_id = household
        and (w.owner_id = auth.uid()
          or (w.wallet_type not in ('CREDIT_CARD', 'PAYLATER')
            and public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible))
          or exists (select 1 from public.credit_accounts ca where ca.wallet_id = w.id and ca.scope = 'HOUSEHOLD'))),
    'categories', (select coalesce(jsonb_agg(to_jsonb(c)), '[]'::jsonb) from public.categories c
      where c.household_id = household and (c.scope = 'HOUSEHOLD' or c.owner_id = auth.uid())),
    'transactions', (select coalesce(jsonb_agg(jsonb_build_object(
      'aggregate', to_jsonb(a) - 'description' || jsonb_build_object('description',
        case when a.owner_id = auth.uid() or a.privacy = 'HOUSEHOLD_VISIBLE' then a.description else null end),
      'entries', (select jsonb_agg(to_jsonb(e) - 'wallet_id' || jsonb_build_object('wallet_id',
        case when w.wallet_type in ('CREDIT_CARD', 'PAYLATER') and w.owner_id <> auth.uid() then null
          when not public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible) then null
          else e.wallet_id end))
        from public.ledger_entries e join public.wallets w on w.id = e.wallet_id where e.aggregate_id = a.id)
    )), '[]'::jsonb) from public.transaction_aggregates a where a.household_id = household
      and (a.owner_id = auth.uid() or a.scope = 'HOUSEHOLD' or a.privacy = 'PRIVATE_SUMMARY')
      and not (a.owner_id <> auth.uid() and a.privacy = 'PRIVATE_FULL')),
    'periods', (select coalesce(jsonb_agg(to_jsonb(p)), '[]'::jsonb) from public.financial_periods p
      left join public.household_members m on m.id = p.member_id
      where p.household_id = household and (p.period_type = 'HOUSEHOLD' or m.user_id = auth.uid())),
    'budgets', (select coalesce(jsonb_agg(to_jsonb(b)), '[]'::jsonb) from public.budgets b
      where b.household_id = household and (b.scope = 'HOUSEHOLD' or b.owner_id = auth.uid())),
    'lockedFunds', (select coalesce(jsonb_agg(to_jsonb(f)), '[]'::jsonb) from public.locked_funds f
      join public.wallets w on w.id = f.wallet_id where f.household_id = household and (f.owner_id = auth.uid() or w.is_shared)),
    'recurringObligations', (select coalesce(jsonb_agg(to_jsonb(o)), '[]'::jsonb) from public.recurring_obligations o
      where o.household_id = household and (o.scope = 'HOUSEHOLD' or o.owner_id = auth.uid())),
    'creditAccounts', (select coalesce(jsonb_agg(to_jsonb(a)), '[]'::jsonb) from public.credit_accounts a
      where a.household_id = household and (a.scope = 'HOUSEHOLD' or a.primary_holder_id = auth.uid())),
    'billingPeriods', (select coalesce(jsonb_agg(to_jsonb(b)), '[]'::jsonb) from public.billing_periods b
      join public.credit_accounts a on a.id = b.credit_account_id
      where a.household_id = household and (a.scope = 'HOUSEHOLD' or a.primary_holder_id = auth.uid())),
    'creditPurchases', (select coalesce(jsonb_agg(to_jsonb(p) - 'description' || jsonb_build_object('description',
        case when p.owner_id = auth.uid() or p.scope = 'HOUSEHOLD' then p.description else null end)), '[]'::jsonb)
      from public.credit_purchases p join public.credit_accounts a on a.id = p.credit_account_id
      where p.household_id = household and (a.scope = 'HOUSEHOLD' or a.primary_holder_id = auth.uid())),
    'installments', (select coalesce(jsonb_agg(to_jsonb(s)), '[]'::jsonb) from public.installment_schedules s
      join public.credit_accounts a on a.id = s.credit_account_id
      where s.household_id = household and (a.scope = 'HOUSEHOLD' or a.primary_holder_id = auth.uid())),
    'creditPayments', (select coalesce(jsonb_agg(to_jsonb(p)), '[]'::jsonb) from public.credit_payments p
      join public.credit_accounts a on a.id = p.credit_account_id
      where p.household_id = household and (a.scope = 'HOUSEHOLD' or a.primary_holder_id = auth.uid())),
    'attachments', (select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb) from public.transaction_attachments x
      join public.transaction_aggregates a on a.id = x.transaction_id
      where x.household_id = household and x.deleted_at is null
        and (a.owner_id = auth.uid() or a.scope = 'HOUSEHOLD')),
    'importBatches', (select coalesce(jsonb_agg(to_jsonb(b)), '[]'::jsonb) from public.import_batches b
      where b.household_id = household and b.actor_id = auth.uid())
  ) into result;
  return result;
end;
$$;

-- Sync: wallets the viewer may not see are sent as tombstones so cached copies are removed.
create or replace function public.sync_changes(cursor_value bigint default 0, result_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare household uuid := public.my_active_household_id(); result jsonb; next_cursor bigint;
begin
  if household is null then raise exception 'FORBIDDEN'; end if;
  if cursor_value < 0 or result_limit not between 1 and 200 then raise exception 'VALIDATION_ERROR'; end if;
  with page as (
    select s.* from public.sync_changes s
    where s.household_id = household and s.sequence > cursor_value
    order by s.sequence limit result_limit
  ), visible_changes as (
    select s.sequence, s.entity, s.entity_id, s.changed_at,
      case when s.entity = 'WALLET' and not exists (
        select 1 from public.wallets w where w.id = s.entity_id
          and (w.owner_id = auth.uid()
            or (w.wallet_type not in ('CREDIT_CARD', 'PAYLATER')
              and public.wallet_visible_to_me(w.owner_id, w.is_shared, w.partner_visible))
            or exists (select 1 from public.credit_accounts a where a.wallet_id = w.id and a.scope = 'HOUSEHOLD'))
      ) then 'TOMBSTONE' else s.operation end operation
    from page s where
      (s.entity <> 'TRANSACTION' or exists (
        select 1 from public.transaction_aggregates a where a.id = s.entity_id
          and (a.owner_id = auth.uid() or a.scope = 'HOUSEHOLD' or a.privacy = 'PRIVATE_SUMMARY')
          and not (a.owner_id <> auth.uid() and a.privacy = 'PRIVATE_FULL')
      ))
      and (s.entity <> 'BUDGET' or exists (
        select 1 from public.budgets b where b.id = s.entity_id and (b.owner_id is null or b.owner_id = auth.uid())
      ))
      and (s.entity <> 'RECURRING_OBLIGATION' or exists (
        select 1 from public.recurring_obligations o where o.id = s.entity_id
          and (o.scope = 'HOUSEHOLD' or o.owner_id = auth.uid())
      ))
      and (s.entity <> 'CREDIT_ACCOUNT' or public.can_view_credit_account(s.entity_id))
      and (s.entity <> 'BILLING_PERIOD' or exists (
        select 1 from public.billing_periods b where b.id = s.entity_id
          and public.can_view_credit_account(b.credit_account_id)
      ))
      and (s.entity <> 'CREDIT_PURCHASE' or exists (
        select 1 from public.credit_purchases p where p.id = s.entity_id
          and public.can_view_credit_account(p.credit_account_id)
      ))
      and (s.entity <> 'INSTALLMENT' or exists (
        select 1 from public.installment_schedules i where i.id = s.entity_id
          and public.can_view_credit_account(i.credit_account_id)
      ))
      and (s.entity <> 'CREDIT_PAYMENT' or exists (
        select 1 from public.credit_payments p where p.id = s.entity_id
          and public.can_view_credit_account(p.credit_account_id)
      ))
      and (s.entity <> 'IMPORT_BATCH' or exists (
        select 1 from public.import_batches b where b.id = s.entity_id and b.actor_id = auth.uid()
      ))
      and (s.entity <> 'ATTACHMENT' or exists (
        select 1 from public.transaction_attachments x
        join public.transaction_aggregates a on a.id = x.transaction_id
        where x.id = s.entity_id and (a.owner_id = auth.uid() or a.scope = 'HOUSEHOLD')
      ))
  ), cursor_data as (
    select coalesce(max(sequence), cursor_value) next_cursor from page
  )
  select coalesce((select jsonb_agg(jsonb_build_object(
      'sequence', sequence, 'entity', entity, 'entityId', entity_id,
      'operation', operation, 'changedAt', changed_at) order by sequence)
    from visible_changes), '[]'::jsonb), cursor_data.next_cursor
  into result, next_cursor from cursor_data;
  return jsonb_build_object('changes', result, 'nextCursor', next_cursor,
    'hasMore', exists(select 1 from public.sync_changes s
      where s.household_id = household and s.sequence > next_cursor),
    'serverTime', now());
end;
$$;
