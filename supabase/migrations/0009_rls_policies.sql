-- 0009_rls_policies.sql
-- Row-Level Security: every user-data table is owner-only.
-- Special cases:
--   - billers, offers       : public read; service_role writes
--   - audit_events          : service_role insert; owner select
--   - notifications         : service_role insert; owner select+update (read flag)
--   - device_tokens         : owner full control (so device can register itself)
--   - idempotency_keys      : service_role only (Edge Functions use it)
--   - portfolio_snapshots   : owner select; service_role insert (computed server-side)
--   - balance_history       : owner select; service_role insert (computed daily)
--   - holding_price_history : owner select; service_role insert (price feed)

-- ============================================================
-- Helper: enable RLS + 4 owner policies for tables with user_id
-- ============================================================

do $$
declare
    tbl text;
    owner_tables text[] := array[
        'profiles', 'addresses', 'notification_preferences', 'payment_preferences',
        'accounts', 'transactions',
        'cards',
        'holdings', 'sips', 'financial_goals', 'financial_goal_holdings',
        'beneficiaries', 'saved_bills', 'mandates',
        'device_tokens'
    ];
begin
    foreach tbl in array owner_tables loop
        execute format('alter table %I enable row level security', tbl);
    end loop;
end $$;

-- ============================================================
-- profiles  (PK = auth.users.id, so use id instead of user_id)
-- ============================================================

create policy profiles_owner_select on profiles
    for select using (auth.uid() = id);
create policy profiles_owner_insert on profiles
    for insert with check (auth.uid() = id);
create policy profiles_owner_update on profiles
    for update using (auth.uid() = id);
-- No delete policy — profile lifecycle tied to auth.users via cascade.

-- ============================================================
-- 1:1 prefs tables  (PK = user_id)
-- ============================================================

create policy notif_prefs_owner_select on notification_preferences
    for select using (auth.uid() = user_id);
create policy notif_prefs_owner_upsert on notification_preferences
    for insert with check (auth.uid() = user_id);
create policy notif_prefs_owner_update on notification_preferences
    for update using (auth.uid() = user_id);

create policy pay_prefs_owner_select on payment_preferences
    for select using (auth.uid() = user_id);
create policy pay_prefs_owner_upsert on payment_preferences
    for insert with check (auth.uid() = user_id);
create policy pay_prefs_owner_update on payment_preferences
    for update using (auth.uid() = user_id);

-- ============================================================
-- Standard owner-only tables  (full CRUD)
-- ============================================================

-- addresses
create policy addresses_owner_select on addresses for select using (auth.uid() = user_id);
create policy addresses_owner_insert on addresses for insert with check (auth.uid() = user_id);
create policy addresses_owner_update on addresses for update using (auth.uid() = user_id);
create policy addresses_owner_delete on addresses for delete using (auth.uid() = user_id);

-- accounts
create policy accounts_owner_select on accounts for select using (auth.uid() = user_id);
create policy accounts_owner_insert on accounts for insert with check (auth.uid() = user_id);
create policy accounts_owner_update on accounts for update using (auth.uid() = user_id);
create policy accounts_owner_delete on accounts for delete using (auth.uid() = user_id);

-- transactions  (no client-side delete — soft delete via service role only)
create policy transactions_owner_select on transactions for select using (auth.uid() = user_id);
create policy transactions_owner_insert on transactions for insert with check (auth.uid() = user_id);
create policy transactions_owner_update on transactions for update using (auth.uid() = user_id);

-- cards
create policy cards_owner_select on cards for select using (auth.uid() = user_id);
create policy cards_owner_insert on cards for insert with check (auth.uid() = user_id);
create policy cards_owner_update on cards for update using (auth.uid() = user_id);
create policy cards_owner_delete on cards for delete using (auth.uid() = user_id);

-- holdings
create policy holdings_owner_select on holdings for select using (auth.uid() = user_id);
create policy holdings_owner_insert on holdings for insert with check (auth.uid() = user_id);
create policy holdings_owner_update on holdings for update using (auth.uid() = user_id);
create policy holdings_owner_delete on holdings for delete using (auth.uid() = user_id);

-- sips
create policy sips_owner_select on sips for select using (auth.uid() = user_id);
create policy sips_owner_insert on sips for insert with check (auth.uid() = user_id);
create policy sips_owner_update on sips for update using (auth.uid() = user_id);
create policy sips_owner_delete on sips for delete using (auth.uid() = user_id);

-- financial_goals
create policy goals_owner_select on financial_goals for select using (auth.uid() = user_id);
create policy goals_owner_insert on financial_goals for insert with check (auth.uid() = user_id);
create policy goals_owner_update on financial_goals for update using (auth.uid() = user_id);
create policy goals_owner_delete on financial_goals for delete using (auth.uid() = user_id);

-- financial_goal_holdings (no user_id col — derive ownership via parent goal)
create policy goal_holdings_owner_select on financial_goal_holdings
    for select using (
        exists (select 1 from financial_goals g where g.id = goal_id and g.user_id = auth.uid())
    );
create policy goal_holdings_owner_insert on financial_goal_holdings
    for insert with check (
        exists (select 1 from financial_goals g where g.id = goal_id and g.user_id = auth.uid())
    );
create policy goal_holdings_owner_delete on financial_goal_holdings
    for delete using (
        exists (select 1 from financial_goals g where g.id = goal_id and g.user_id = auth.uid())
    );

-- beneficiaries
create policy beneficiaries_owner_select on beneficiaries for select using (auth.uid() = user_id);
create policy beneficiaries_owner_insert on beneficiaries for insert with check (auth.uid() = user_id);
create policy beneficiaries_owner_update on beneficiaries for update using (auth.uid() = user_id);
create policy beneficiaries_owner_delete on beneficiaries for delete using (auth.uid() = user_id);

-- saved_bills
create policy saved_bills_owner_select on saved_bills for select using (auth.uid() = user_id);
create policy saved_bills_owner_insert on saved_bills for insert with check (auth.uid() = user_id);
create policy saved_bills_owner_update on saved_bills for update using (auth.uid() = user_id);
create policy saved_bills_owner_delete on saved_bills for delete using (auth.uid() = user_id);

-- mandates
create policy mandates_owner_select on mandates for select using (auth.uid() = user_id);
create policy mandates_owner_insert on mandates for insert with check (auth.uid() = user_id);
create policy mandates_owner_update on mandates for update using (auth.uid() = user_id);
create policy mandates_owner_delete on mandates for delete using (auth.uid() = user_id);

-- device_tokens (device self-registers)
create policy device_tokens_owner_select on device_tokens for select using (auth.uid() = user_id);
create policy device_tokens_owner_insert on device_tokens for insert with check (auth.uid() = user_id);
create policy device_tokens_owner_update on device_tokens for update using (auth.uid() = user_id);
create policy device_tokens_owner_delete on device_tokens for delete using (auth.uid() = user_id);

-- ============================================================
-- Read-derived tables: select-only for owner; writes via service_role.
-- ============================================================

alter table balance_history          enable row level security;
alter table holding_price_history    enable row level security;
alter table portfolio_snapshots      enable row level security;
alter table statements               enable row level security;

create policy balance_history_owner_select on balance_history
    for select using (auth.uid() = user_id);

create policy holding_price_history_owner_select on holding_price_history
    for select using (auth.uid() = user_id);

create policy portfolio_snapshots_owner_select on portfolio_snapshots
    for select using (auth.uid() = user_id);

create policy statements_owner_select on statements
    for select using (auth.uid() = user_id);

-- ============================================================
-- audit_events: owner select; insert via service_role only (no insert policy).
-- ============================================================

alter table audit_events enable row level security;
create policy audit_events_owner_select on audit_events
    for select using (auth.uid() = user_id);

-- ============================================================
-- notifications: owner select + update (mark read); insert via service_role.
-- ============================================================

alter table notifications enable row level security;
create policy notifications_owner_select on notifications
    for select using (auth.uid() = user_id);
create policy notifications_owner_update on notifications
    for update using (auth.uid() = user_id);

-- ============================================================
-- Public catalogs: billers, offers — read by anon + authenticated; write by service_role.
-- ============================================================

alter table billers enable row level security;
create policy billers_public_select on billers for select using (true);

alter table offers enable row level security;
create policy offers_public_select on offers
    for select using (is_active and (ends_at is null or ends_at >= now()));

-- ============================================================
-- idempotency_keys: lock down completely. Edge Functions use service_role.
-- ============================================================

alter table idempotency_keys enable row level security;
-- No policies = no access for authenticated/anon roles. service_role bypasses RLS.

-- ============================================================
-- Notes
-- ============================================================
-- 'service_role' bypasses RLS entirely — Edge Functions use it for: writing
-- audit_events, notifications, balance_history, portfolio_snapshots, holding_price_history,
-- offers, billers, transactions soft-delete, idempotency_keys, statements.
--
-- Test cross-user isolation:
--   set local role authenticated;
--   set local request.jwt.claim.sub = '<other-user-uuid>';
--   select count(*) from accounts where user_id = '<your-test-uuid>';
--   -- expect 0
