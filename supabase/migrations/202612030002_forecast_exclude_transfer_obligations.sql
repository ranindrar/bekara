-- Transfer obligations move money between own wallets; they are not spending,
-- so they must not reduce the safe-to-spend forecast.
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
  where x.household_id = household and x.status = 'PENDING' and o.kind = 'EXPENSE'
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
