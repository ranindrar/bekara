-- Recurring obligations of kind TRANSFER ("Bayar sekaligus": a monthly move of money between wallets,
-- e.g. a savings top-up) and an idempotent confirm_obligation_payment.
-- Spec: docs/superpowers/specs/2026-12-03-bayar-sekaligus-design.md

alter table public.recurring_obligations
  add column kind text not null default 'EXPENSE' check (kind in ('EXPENSE', 'TRANSFER')),
  add column destination_wallet_id uuid references public.wallets(id),
  alter column category_id drop not null;

alter table public.recurring_obligations
  add constraint recurring_obligations_kind_shape check (
    (kind = 'EXPENSE' and category_id is not null and destination_wallet_id is null)
    or (kind = 'TRANSFER' and destination_wallet_id is not null and category_id is null
      and destination_wallet_id <> wallet_id and scope = 'HOUSEHOLD')
  );

create or replace function public.upsert_recurring_obligation(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid(); household uuid := public.my_active_household_id(); selected public.recurring_obligations;
  requested_id uuid := nullif(payload->>'id', '')::uuid; expected integer := nullif(payload->>'expectedVersion', '')::integer;
  requested_kind text := coalesce(nullif(payload->>'kind', ''), 'EXPENSE');
  requested_scope public.transaction_scope := (payload->>'scope')::public.transaction_scope;
  requested_frequency public.recurrence_frequency := (payload->>'frequency')::public.recurrence_frequency;
  due date := (payload->>'nextDueDate')::date; requested_day integer;
  source_wallet public.wallets; destination_wallet public.wallets;
  requested_destination uuid := nullif(payload->>'destinationWalletId', '')::uuid;
  stored_category uuid; stored_destination uuid; stored_privacy public.privacy_mode;
begin
  if requested_kind not in ('EXPENSE', 'TRANSFER') then raise exception 'VALIDATION_ERROR'; end if;
  if char_length(btrim(payload->>'name')) < 2 or (payload->>'estimatedAmount')::numeric <= 0 then raise exception 'VALIDATION_ERROR'; end if;
  select * into source_wallet from public.wallets where id = (payload->>'walletId')::uuid and household_id = household and active;
  if source_wallet.id is null then raise exception 'NOT_FOUND: wallet'; end if;
  if requested_kind = 'TRANSFER' then
    if requested_destination is null or requested_destination = source_wallet.id then raise exception 'VALIDATION_ERROR'; end if;
    if source_wallet.owner_id <> actor then raise exception 'FORBIDDEN'; end if;
    select * into destination_wallet from public.wallets
      where id = requested_destination and household_id = household and active;
    if destination_wallet.id is null then raise exception 'NOT_FOUND: wallet'; end if;
    if destination_wallet.wallet_type in ('CREDIT_CARD', 'PAYLATER') then raise exception 'FORBIDDEN: credit wallet'; end if;
    requested_scope := 'HOUSEHOLD';
    stored_privacy := 'HOUSEHOLD_VISIBLE';
    stored_category := null; stored_destination := destination_wallet.id;
  else
    if not exists (select 1 from public.categories where id = (payload->>'categoryId')::uuid and household_id = household and direction = 'EXPENSE' and active) then raise exception 'NOT_FOUND: category'; end if;
    stored_privacy := case when requested_scope = 'HOUSEHOLD' then 'HOUSEHOLD_VISIBLE'
      else coalesce(nullif(payload->>'privacyMode', '')::public.privacy_mode, 'PRIVATE_FULL') end;
    stored_category := (payload->>'categoryId')::uuid; stored_destination := null;
  end if;
  requested_day := case when requested_frequency = 'MONTHLY' then extract(day from due)::integer else extract(isodow from due)::integer end;
  if requested_id is null then
    insert into public.recurring_obligations(household_id, owner_id, name, wallet_id, category_id,
      scope, privacy, frequency, day_of_month, day_of_week, estimated_amount, next_due_date, created_by,
      kind, destination_wallet_id)
    values (household, actor, btrim(payload->>'name'), source_wallet.id, stored_category,
      requested_scope, stored_privacy,
      requested_frequency, case when requested_frequency = 'MONTHLY' then requested_day end,
      case when requested_frequency = 'WEEKLY' then requested_day end,
      (payload->>'estimatedAmount')::numeric, due, actor, requested_kind, stored_destination) returning * into selected;
  else
    select * into selected from public.recurring_obligations where id = requested_id and household_id = household for update;
    if selected.id is null then raise exception 'NOT_FOUND'; end if;
    if selected.owner_id <> actor and (selected.scope <> 'HOUSEHOLD' or selected.kind = 'TRANSFER' or requested_kind = 'TRANSFER') then raise exception 'FORBIDDEN'; end if;
    if selected.version <> expected then raise exception 'VERSION_CONFLICT'; end if;
    update public.recurring_obligations set name = btrim(payload->>'name'), wallet_id = source_wallet.id,
      kind = requested_kind, category_id = stored_category, destination_wallet_id = stored_destination,
      scope = case when requested_kind = 'TRANSFER' then 'HOUSEHOLD' else scope end,
      privacy = case when requested_kind = 'TRANSFER' then 'HOUSEHOLD_VISIBLE' else privacy end,
      estimated_amount = (payload->>'estimatedAmount')::numeric,
      frequency = requested_frequency, day_of_month = case when requested_frequency = 'MONTHLY' then requested_day end,
      day_of_week = case when requested_frequency = 'WEEKLY' then requested_day end,
      next_due_date = due, updated_at = now(), version = version + 1
    where id = selected.id returning * into selected;
  end if;
  insert into public.audit_logs(household_id, actor_id, entity_type, entity_id, action, after_value)
  values (household, actor, 'RECURRING_OBLIGATION', selected.id, case when requested_id is null then 'CREATE' else 'UPDATE' end, to_jsonb(selected));
  return jsonb_build_object('id', selected.id, 'version', selected.version);
end;
$$;

create or replace function public.list_recurring_obligations()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare result jsonb;
begin
  perform public.generate_obligation_occurrences();
  select coalesce(jsonb_agg(jsonb_build_object(
    'occurrenceId', x.id, 'obligationId', o.id, 'name', o.name,
    'walletId', o.wallet_id, 'wallet', w.name, 'categoryId', o.category_id, 'category', c.name,
    'kind', o.kind, 'destinationWalletId', o.destination_wallet_id, 'destinationWallet', d.name,
    'scope', o.scope, 'frequency', o.frequency, 'estimatedAmount', x.estimated_amount::text,
    'actualAmount', x.actual_amount::text, 'dueDate', x.due_date, 'status', x.status,
    'version', x.version
  ) order by x.due_date), '[]'::jsonb) into result
  from public.obligation_occurrences x
  join public.recurring_obligations o on o.id = x.obligation_id
  join public.wallets w on w.id = o.wallet_id
  left join public.categories c on c.id = o.category_id
  left join public.wallets d on d.id = o.destination_wallet_id
  where x.household_id = public.my_active_household_id()
    and (o.scope = 'HOUSEHOLD' or o.owner_id = auth.uid())
    and x.due_date >= current_date - 31;
  return result;
end;
$$;

create or replace function public.confirm_obligation_payment(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare occurrence public.obligation_occurrences; obligation public.recurring_obligations; transaction_result jsonb;
  paid_reference uuid;
begin
  select * into occurrence from public.obligation_occurrences
    where id = (payload->>'occurrenceId')::uuid and household_id = public.my_active_household_id() for update;
  if occurrence.id is null then raise exception 'NOT_FOUND'; end if;
  -- Retry of an already-confirmed payment (same clientReferenceId): answer again, no side effects.
  if occurrence.status = 'PAID' and occurrence.transaction_id is not null then
    select client_reference_id into paid_reference from public.transaction_aggregates where id = occurrence.transaction_id;
    if paid_reference::text = payload->>'clientReferenceId' then
      return jsonb_build_object('id', occurrence.transaction_id, 'occurrenceId', occurrence.id, 'releasedAmount', '0');
    end if;
  end if;
  if occurrence.status <> 'PENDING' then raise exception 'VALIDATION_ERROR: occurrence resolved'; end if;
  select * into obligation from public.recurring_obligations where id = occurrence.obligation_id;
  if obligation.owner_id <> auth.uid() and obligation.scope <> 'HOUSEHOLD' then raise exception 'FORBIDDEN'; end if;
  if obligation.kind = 'TRANSFER' then
    transaction_result := public.post_transfer(jsonb_build_object(
      'clientReferenceId', payload->>'clientReferenceId', 'sourceWalletId', obligation.wallet_id,
      'destinationWalletId', obligation.destination_wallet_id, 'amount', payload->>'actualAmount',
      'transactionDate', payload->>'transactionDate', 'description', obligation.name
    ));
  else
    transaction_result := public.post_transaction(jsonb_build_object(
      'clientReferenceId', payload->>'clientReferenceId', 'walletId', obligation.wallet_id,
      'categoryId', obligation.category_id, 'kind', 'EXPENSE', 'amount', payload->>'actualAmount',
      'transactionDate', payload->>'transactionDate', 'scope', obligation.scope,
      'privacyMode', obligation.privacy, 'description', obligation.name
    ));
  end if;
  update public.obligation_occurrences set status = 'PAID', actual_amount = (payload->>'actualAmount')::numeric,
    transaction_id = (transaction_result->>'id')::uuid, resolved_at = now(), resolved_by = auth.uid(),
    updated_at = now(), version = version + 1 where id = occurrence.id;
  return transaction_result || jsonb_build_object('occurrenceId', occurrence.id, 'releasedAmount',
    greatest(occurrence.estimated_amount - (payload->>'actualAmount')::numeric, 0)::text);
end;
$$;

revoke all on function public.upsert_recurring_obligation(jsonb), public.list_recurring_obligations(),
  public.confirm_obligation_payment(jsonb) from public, anon;
grant execute on function public.upsert_recurring_obligation(jsonb), public.list_recurring_obligations(),
  public.confirm_obligation_payment(jsonb) to authenticated;
