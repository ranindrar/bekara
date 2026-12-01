-- Ubah transaksi: correct_transaction becomes a full edit.
-- - The reversal stays on the original date; the replacement goes to
--   transactionDate (falls back to correctionDate from app 0.1.0, then the
--   original date).
-- - reason is optional.
-- - The owner never changes; created_by records who edited.
-- - A new wallet/category is validated like post_transaction (against the
--   original owner); unchanged ones are accepted even if now inactive.
-- - Attachments move to the replacement.
-- - Only INCOME/EXPENSE: a BILL_PAYMENT has two entries and credit
--   allocations, which this function cannot undo; credit purchases and their
--   fee are refused for the same reason.

create or replace function public.correct_transaction(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '', extensions as $$
declare
  actor uuid := auth.uid(); original public.transaction_aggregates; reversal public.transaction_aggregates;
  replacement public.transaction_aggregates; original_entry public.ledger_entries;
  selected_period public.financial_periods; wallet public.wallets; category public.categories;
  corrected numeric; new_date date; new_wallet uuid; new_category uuid; result jsonb;
  reference uuid; stored_hash text;
  incoming_hash text := encode(digest(payload::text, 'sha256'), 'hex');
  reason text := nullif(btrim(payload->>'reason'), '');
begin
  if actor is null then raise exception 'UNAUTHENTICATED'; end if;
  begin
    corrected := coalesce(nullif(payload->>'correctedAmount', '')::numeric, 0);
    reference := (payload->>'clientReferenceId')::uuid;
    new_date := coalesce(nullif(payload->>'transactionDate', '')::date,
      nullif(payload->>'correctionDate', '')::date);
    new_wallet := nullif(payload->>'walletId', '')::uuid;
    new_category := nullif(payload->>'categoryId', '')::uuid;
  exception when others then raise exception 'VALIDATION_ERROR'; end;
  if corrected < 0 or reference is null then raise exception 'VALIDATION_ERROR'; end if;
  select payload_hash, response_json into stored_hash, result from public.idempotency_records
    where actor_id = actor and operation = 'CORRECT_TRANSACTION' and client_reference_id = reference;
  if result is not null then
    if stored_hash <> incoming_hash then raise exception 'IDEMPOTENCY_CONFLICT'; end if;
    return result;
  end if;
  select * into original from public.transaction_aggregates
    where id = (payload->>'transactionId')::uuid and household_id = public.my_active_household_id() for update;
  if original.id is null then raise exception 'NOT_FOUND'; end if;
  if original.owner_id <> actor and original.scope <> 'HOUSEHOLD' then raise exception 'FORBIDDEN'; end if;
  if original.status <> 'POSTED' or original.kind not in ('INCOME', 'EXPENSE') then
    raise exception 'VALIDATION_ERROR';
  end if;
  -- Credit purchases (and their financing fee) live on a credit wallet with
  -- installments and bills attached; changing only the ledger would leave
  -- those behind. They are changed from Kredit (refund) instead.
  if exists (select 1 from public.ledger_entries e join public.wallets w on w.id = e.wallet_id
      where e.aggregate_id = original.id and w.wallet_type in ('CREDIT_CARD', 'PAYLATER'))
    or exists (select 1 from public.credit_purchases c
      where c.purchase_aggregate_id = original.id or c.fee_aggregate_id = original.id) then
    raise exception 'VALIDATION_ERROR: credit';
  end if;
  select * into original_entry from public.ledger_entries where aggregate_id = original.id limit 1;
  new_date := coalesce(new_date, original.transaction_date);
  new_wallet := coalesce(new_wallet, original_entry.wallet_id);
  new_category := coalesce(new_category, original_entry.category_id);

  if corrected > 0 and new_wallet is distinct from original_entry.wallet_id then
    select * into wallet from public.wallets where id = new_wallet and household_id = original.household_id;
    if wallet.id is null then raise exception 'NOT_FOUND: wallet'; end if;
    if not wallet.active then raise exception 'WALLET_INACTIVE'; end if;
    if wallet.wallet_type in ('CREDIT_CARD', 'PAYLATER') then raise exception 'CREDIT_ACCOUNT_REQUIRED'; end if;
    if wallet.owner_id <> original.owner_id and not wallet.is_shared then raise exception 'FORBIDDEN: wallet'; end if;
  end if;
  if corrected > 0 and new_category is distinct from original_entry.category_id then
    select * into category from public.categories
      where id = new_category and household_id = original.household_id and active
        and direction = original.kind::text and (original.scope = 'PRIVATE' or scope = 'HOUSEHOLD')
        and (scope = 'HOUSEHOLD' or owner_id = original.owner_id);
    if category.id is null then raise exception 'VALIDATION_ERROR: category'; end if;
  end if;

  insert into public.transaction_aggregates(household_id, owner_id, kind, transaction_date, scope, privacy,
    description, reversal_of_id, client_reference_id, created_by)
  values (original.household_id, original.owner_id, 'REVERSAL', original.transaction_date, original.scope,
    original.privacy, reason, original.id, gen_random_uuid(), actor) returning * into reversal;
  insert into public.ledger_entries(aggregate_id, wallet_id, category_id, direction, amount)
  values (reversal.id, original_entry.wallet_id, original_entry.category_id,
    case when original_entry.direction = 'CREDIT'
      then 'DEBIT'::public.entry_direction else 'CREDIT'::public.entry_direction end, original_entry.amount);
  update public.transaction_aggregates set status = 'REVERSED', updated_at = now(), version = version + 1
    where id = original.id;
  if corrected > 0 then
    insert into public.transaction_aggregates(household_id, owner_id, kind, transaction_date, scope, privacy,
      description, correction_of_id, client_reference_id, created_by)
    values (original.household_id, original.owner_id, original.kind, new_date, original.scope, original.privacy,
      coalesce(nullif(btrim(payload->>'description'), ''), original.description), original.id,
      gen_random_uuid(), actor)
    returning * into replacement;
    insert into public.ledger_entries(aggregate_id, wallet_id, category_id, direction, amount)
    values (replacement.id, new_wallet, new_category, original_entry.direction, corrected);
    update public.transaction_attachments set transaction_id = replacement.id, version = version + 1
      where transaction_id = original.id and deleted_at is null;
  end if;
  selected_period := public.ensure_financial_period(original.household_id, original.owner_id, original.scope,
    original.transaction_date);
  result := jsonb_build_object('reversalId', reversal.id, 'replacementId', replacement.id,
    'originalPeriodLocked', selected_period.status = 'LOCKED');
  insert into public.idempotency_records(actor_id, operation, client_reference_id, payload_hash, response_json)
  values (actor, 'CORRECT_TRANSACTION', reference, incoming_hash, result);
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, reason,
    before_value, after_value)
  values (original.household_id, actor, 'TRANSACTION', original.id,
    case when corrected = 0 then 'DELETE' else 'CORRECT' end, reason,
    jsonb_build_object('amount', original_entry.amount, 'transactionDate', original.transaction_date,
      'walletId', original_entry.wallet_id, 'categoryId', original_entry.category_id,
      'description', original.description),
    result);
  return result;
end;
$$;

revoke all on function public.correct_transaction(jsonb) from public, anon;
grant execute on function public.correct_transaction(jsonb) to authenticated;
