-- 0010_edge_function_rpcs.sql
-- Server-side atomic mutators for the sensitive-ops Edge Functions (S8).
-- These run as SECURITY DEFINER so a single statement-set commits atomically (ledger integrity)
-- and can write the service-role-only tables (audit_events, idempotency_keys). Ownership is NOT
-- delegated to RLS here (definer bypasses it) — every function re-checks `auth.uid()` itself.
--
-- Idempotency contract: the caller passes a UUID `p_idempotency_key`. The key row is claimed up
-- front; a duplicate key short-circuits to the stored response. The whole body is one txn, so a
-- mid-flight error rolls back the claim and the call can be safely retried.

-- ============================================================
-- execute_transfer: atomic intra-user transfer
--   debit source + credit destination + 2 transaction rows + 1 audit_event, all-or-nothing.
-- ============================================================

create or replace function public.execute_transfer(
    p_source_id       uuid,
    p_destination_id  uuid,
    p_amount_minor    bigint,
    p_currency        text,
    p_memo            text,
    p_idempotency_key text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_user_id    uuid := auth.uid();
    v_source     accounts%rowtype;
    v_dest       accounts%rowtype;
    v_debit_txn  uuid := gen_random_uuid();
    v_credit_txn uuid := gen_random_uuid();
    v_existing   jsonb;
    v_result     jsonb;
    v_now        timestamptz := now();
begin
    if v_user_id is null then
        raise exception 'unauthorized' using errcode = '28000';
    end if;
    if p_amount_minor <= 0 then
        raise exception 'amount_must_be_positive' using errcode = '22023';
    end if;
    if p_source_id = p_destination_id then
        raise exception 'same_account' using errcode = '22023';
    end if;
    if p_currency not in ('INR', 'USD') then
        raise exception 'unsupported_currency' using errcode = '22023';
    end if;

    -- Claim the idempotency key first. A duplicate means a prior (or in-flight) identical call.
    begin
        insert into idempotency_keys (key, user_id) values (p_idempotency_key, v_user_id);
    exception when unique_violation then
        select response_body into v_existing
          from idempotency_keys
         where user_id = v_user_id and key = p_idempotency_key;
        if v_existing is null then
            raise exception 'transfer_in_progress' using errcode = '40001';
        end if;
        return v_existing;
    end;

    -- Lock both accounts (verifying ownership) for the balance mutation.
    select * into v_source from accounts
     where id = p_source_id and user_id = v_user_id for update;
    if not found then
        raise exception 'source_not_found' using errcode = 'P0002';
    end if;
    select * into v_dest from accounts
     where id = p_destination_id and user_id = v_user_id for update;
    if not found then
        raise exception 'destination_not_found' using errcode = 'P0002';
    end if;
    if v_source.currency <> p_currency or v_dest.currency <> p_currency then
        raise exception 'currency_mismatch' using errcode = '22023';
    end if;
    if v_source.balance_minor < p_amount_minor then
        raise exception 'insufficient_funds' using errcode = '22023';
    end if;

    update accounts set balance_minor = balance_minor - p_amount_minor where id = p_source_id;
    update accounts set balance_minor = balance_minor + p_amount_minor where id = p_destination_id;

    -- Only the debit row carries the idempotency key — the unique index is (user_id, key).
    insert into transactions
        (id, user_id, account_id, ts, merchant, memo, amount_minor, currency, direction, category, idempotency_key)
    values
        (v_debit_txn,  v_user_id, p_source_id,      v_now, 'Internal transfer', p_memo, p_amount_minor, p_currency, 'debit',  'transfer', p_idempotency_key),
        (v_credit_txn, v_user_id, p_destination_id, v_now, 'Internal transfer', p_memo, p_amount_minor, p_currency, 'credit', 'transfer', null);

    insert into audit_events (user_id, kind, outcome, detail, target_id, new_value, ts)
    values (
        v_user_id, 'transfer_succeeded', 'success',
        'transfer ' || p_amount_minor::text || ' ' || p_currency,
        v_debit_txn,
        jsonb_build_object(
            'source_id', p_source_id,
            'destination_id', p_destination_id,
            'amount_minor', p_amount_minor,
            'currency', p_currency
        ),
        v_now
    );

    v_result := jsonb_build_object(
        'debit_transaction_id',      v_debit_txn,
        'credit_transaction_id',     v_credit_txn,
        'source_balance_minor',      v_source.balance_minor - p_amount_minor,
        'destination_balance_minor', v_dest.balance_minor + p_amount_minor,
        'submitted_at',              v_now
    );

    update idempotency_keys set response_body = v_result
     where user_id = v_user_id and key = p_idempotency_key;

    return v_result;
end;
$$;

revoke all on function public.execute_transfer(uuid, uuid, bigint, text, text, text) from public, anon;
grant execute on function public.execute_transfer(uuid, uuid, bigint, text, text, text) to authenticated;

-- ============================================================
-- execute_bill_payment: atomic single-account debit for a biller.
--   BBPS/biller-API integration is stubbed (the Edge Function owns that); this is the ledger half.
-- ============================================================

create or replace function public.execute_bill_payment(
    p_account_id      uuid,
    p_biller_name     text,
    p_consumer_number text,
    p_amount_minor    bigint,
    p_currency        text,
    p_idempotency_key text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_user_id  uuid := auth.uid();
    v_account  accounts%rowtype;
    v_txn      uuid := gen_random_uuid();
    v_existing jsonb;
    v_result   jsonb;
    v_now      timestamptz := now();
begin
    if v_user_id is null then
        raise exception 'unauthorized' using errcode = '28000';
    end if;
    if p_amount_minor <= 0 then
        raise exception 'amount_must_be_positive' using errcode = '22023';
    end if;
    if p_currency not in ('INR', 'USD') then
        raise exception 'unsupported_currency' using errcode = '22023';
    end if;

    begin
        insert into idempotency_keys (key, user_id) values (p_idempotency_key, v_user_id);
    exception when unique_violation then
        select response_body into v_existing
          from idempotency_keys
         where user_id = v_user_id and key = p_idempotency_key;
        if v_existing is null then
            raise exception 'payment_in_progress' using errcode = '40001';
        end if;
        return v_existing;
    end;

    select * into v_account from accounts
     where id = p_account_id and user_id = v_user_id for update;
    if not found then
        raise exception 'account_not_found' using errcode = 'P0002';
    end if;
    if v_account.currency <> p_currency then
        raise exception 'currency_mismatch' using errcode = '22023';
    end if;
    if v_account.balance_minor < p_amount_minor then
        raise exception 'insufficient_funds' using errcode = '22023';
    end if;

    update accounts set balance_minor = balance_minor - p_amount_minor where id = p_account_id;

    insert into transactions
        (id, user_id, account_id, ts, merchant, memo, amount_minor, currency, direction, category, idempotency_key)
    values
        (v_txn, v_user_id, p_account_id, v_now, p_biller_name,
         'Consumer ' || p_consumer_number, p_amount_minor, p_currency, 'debit', 'bill_payment', p_idempotency_key);

    insert into audit_events (user_id, kind, outcome, detail, target_id, new_value, ts)
    values (
        v_user_id, 'bill_payment', 'success',
        p_biller_name || ' ' || p_amount_minor::text || ' ' || p_currency,
        v_txn,
        jsonb_build_object('biller', p_biller_name, 'amount_minor', p_amount_minor, 'currency', p_currency),
        v_now
    );

    v_result := jsonb_build_object(
        'transaction_id',     v_txn,
        'account_balance_minor', v_account.balance_minor - p_amount_minor,
        'submitted_at',       v_now
    );

    update idempotency_keys set response_body = v_result
     where user_id = v_user_id and key = p_idempotency_key;

    return v_result;
end;
$$;

revoke all on function public.execute_bill_payment(uuid, text, text, bigint, text, text) from public, anon;
grant execute on function public.execute_bill_payment(uuid, text, text, bigint, text, text) to authenticated;
