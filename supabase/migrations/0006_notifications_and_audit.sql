-- 0006_notifications_and_audit.sql
-- In-app notifications, audit_events, offers (public catalog), device_tokens for push.
-- audit_events + notifications inserted by service_role only (Edge Functions).

create type notification_deeplink as enum (
    'wealth', 'transactions', 'accounts', 'profile', 'none'
);

create type offer_deeplink as enum (
    'wealth', 'transactions', 'accounts', 'profile'
);

create type audit_outcome as enum ('success', 'failure', 'info');

create type audit_kind as enum (
    'app_launch',
    'attestation_succeeded', 'attestation_degraded',
    'biometric_unlock_succeeded', 'biometric_unlock_failed', 'biometric_lockout',
    'key_rotated',
    'transfer_submitted', 'transfer_succeeded', 'transfer_failed',
    'logout',
    'wealth_account_linked',
    'sip_paused', 'sip_resumed', 'sip_cancelled',
    'goal_deleted',
    'card_pan_revealed',
    'autopay_created', 'autopay_revoked',
    'qr_scanned', 'upi_payment', 'collect_request',
    'bill_payment', 'recharge_purchase', 'travel_booking',
    'beneficiary_add', 'beneficiary_removed',
    'aadhaar_revealed',
    'profile_edited', 'address_edited',
    'payment_limits_changed',
    'data_export_requested', 'account_deletion_requested'
);

-- ============================================================
-- notifications
-- ============================================================

create table notifications (
    id          uuid primary key default gen_random_uuid(),
    user_id     uuid not null references auth.users(id) on delete cascade,
    title       text not null,
    body        text not null,
    deeplink    notification_deeplink not null default 'none',
    is_read     boolean not null default false,
    ts          timestamptz not null default now(),
    created_at  timestamptz not null default now()
);

-- Hot path: fetch unread newest-first.
create index notifications_user_unread_idx
    on notifications (user_id, ts desc) where is_read = false;

create index notifications_user_ts_idx
    on notifications (user_id, ts desc);

-- ============================================================
-- audit_events
-- Immutable security log. Insert via service_role only (RLS in 0009).
-- ============================================================

create table audit_events (
    id          uuid primary key default gen_random_uuid(),
    user_id     uuid not null references auth.users(id) on delete cascade,
    kind        audit_kind not null,
    outcome     audit_outcome not null,
    detail      text,
    ip          inet,
    device_id   text,
    target_id   uuid,
    old_value   jsonb,
    new_value   jsonb,
    ts          timestamptz not null default now()
);

create index audit_events_user_ts_idx on audit_events (user_id, ts desc);
create index audit_events_kind_ts_idx on audit_events (kind, ts desc);

-- ============================================================
-- offers
-- Global catalog (no user_id). Public read, service_role write.
-- ============================================================

create table offers (
    id          uuid primary key default gen_random_uuid(),
    title       text not null,
    subtitle    text not null,
    cta_title   text not null,
    deeplink    offer_deeplink not null,
    is_active   boolean not null default true,
    starts_at   timestamptz,
    ends_at     timestamptz,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    constraint offers_dates_chk check (ends_at is null or starts_at is null or ends_at >= starts_at)
);

create index offers_active_idx on offers (is_active, ends_at) where is_active;

create trigger offers_set_updated_at
    before update on offers
    for each row execute function set_updated_at();

-- ============================================================
-- device_tokens
-- Used by notify-user Edge Function (S10) for FCM push.
-- ============================================================

create table device_tokens (
    id           uuid primary key default gen_random_uuid(),
    user_id      uuid not null references auth.users(id) on delete cascade,
    fcm_token    text not null,
    platform     text not null default 'ios',
    app_version  text,
    last_seen_at timestamptz not null default now(),
    created_at   timestamptz not null default now(),
    constraint device_tokens_platform_chk check (platform in ('ios','android','web'))
);

create unique index device_tokens_user_token_idx on device_tokens (user_id, fcm_token);
create index device_tokens_user_idx on device_tokens (user_id);
