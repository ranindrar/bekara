-- Description hints for category suggestions. Returns only the caller's own
-- posted income/expense transactions, grouped by description and the
-- category/wallet/scope chosen; the app normalizes descriptions locally.
create or replace function public.my_description_hints(since_date date default (current_date - 365))
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'description', h.description, 'kind', h.kind, 'categoryId', h.category_id,
    'walletId', h.wallet_id, 'scope', h.scope, 'privacy', h.privacy,
    'useCount', h.use_count, 'lastUsed', h.last_used)), '[]'::jsonb)
  from (
    select a.description, a.kind::text kind, e.category_id, e.wallet_id,
      a.scope::text scope, a.privacy::text privacy,
      count(*)::int use_count, max(a.transaction_date) last_used
    from public.transaction_aggregates a
    join public.ledger_entries e on e.aggregate_id = a.id
    where a.owner_id = auth.uid()
      and a.household_id = public.my_active_household_id()
      and a.kind in ('INCOME', 'EXPENSE') and a.status = 'POSTED'
      and a.description is not null and e.category_id is not null
      and a.transaction_date >= since_date
    group by 1, 2, 3, 4, 5, 6
    order by use_count desc, last_used desc
    limit 2000
  ) h;
$$;

revoke all on function public.my_description_hints(date) from public, anon;
grant execute on function public.my_description_hints(date) to authenticated;
