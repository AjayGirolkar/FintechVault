-- 0008_indexes_and_constraints.sql
-- Cross-cutting composite indexes + check constraints not added in earlier migrations.
-- Idempotent where possible (use 'if not exists').

-- ============================================================
-- Composite indexes for hot-path queries
-- ============================================================

-- Profile lookup by lower-cased email already in 0001; reinforce with display_name search.
create index if not exists profiles_display_name_idx
    on profiles (lower(display_name));

-- Transactions filtered by category in account detail.
create index if not exists transactions_user_category_ts_idx
    on transactions (user_id, category, ts desc) where deleted_at is null;

-- Cards: list active (non-frozen, non-deleted) for home screen.
create index if not exists cards_user_active_idx
    on cards (user_id, due_date) where deleted_at is null and is_frozen = false;

-- Holdings sorted by current value (used for "top holdings" widget).
create index if not exists holdings_user_value_idx
    on holdings (user_id, current_value_minor desc);

-- SIPs upcoming installments scheduling.
create index if not exists sips_next_installment_idx
    on sips (next_installment_date) where status = 'active' and next_installment_date is not null;

-- Mandates due soon.
create index if not exists mandates_active_end_idx
    on mandates (end_date) where status = 'active' and end_date is not null;

-- Notifications: count of unread per user (for badge).
create index if not exists notifications_unread_count_idx
    on notifications (user_id) where is_read = false;

-- Audit events filter by kind for compliance reports.
create index if not exists audit_events_user_kind_ts_idx
    on audit_events (user_id, kind, ts desc);

-- Beneficiaries sorted by favourite first, then name.
create index if not exists beneficiaries_user_fav_idx
    on beneficiaries (user_id, is_favourite desc, lower(display_name));

-- Saved bills due soon.
create index if not exists saved_bills_user_due_idx
    on saved_bills (user_id, due_date) where due_date is not null;

-- ============================================================
-- Cross-table check constraints
-- ============================================================

-- Card expiry must be in the future at insert time. Use trigger (CHECK can't reference now()).
create or replace function validate_card_expiry() returns trigger as $$
declare
    expiry_eom date;
begin
    expiry_eom := (make_date(new.expiry_year, new.expiry_month, 1) + interval '1 month - 1 day')::date;
    if expiry_eom < current_date then
        raise exception 'card expiry % is in the past', expiry_eom;
    end if;
    return new;
end;
$$ language plpgsql;

create trigger cards_validate_expiry
    before insert on cards
    for each row execute function validate_card_expiry();

-- ============================================================
-- Cleanup helper: expired idempotency keys
-- Schedule via pg_cron (set up separately) — call hourly.
-- ============================================================

create or replace function cleanup_expired_idempotency_keys() returns integer as $$
declare
    deleted_count integer;
begin
    delete from idempotency_keys where expires_at < now();
    get diagnostics deleted_count = row_count;
    return deleted_count;
end;
$$ language plpgsql security definer;
