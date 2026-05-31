-- 0001_profiles_and_kyc.sql
-- Profiles, addresses, KYC status. Owner-only via RLS (added in 0009).
-- Money rule: not applicable here. PAN/Aadhaar: store masked + encrypted ref only,
-- never plaintext. Plaintext lives behind KMS/Edge Function decrypt.

-- ============================================================
-- Enums
-- ============================================================

create type kyc_status as enum ('full', 'minimum', 'pending', 'rejected');

create type app_theme as enum ('system', 'light', 'dark');

-- ============================================================
-- profiles
-- One row per auth.users row. PK = auth.users.id (1:1).
-- ============================================================

create table profiles (
    id              uuid primary key references auth.users(id) on delete cascade,
    full_name       text        not null,
    display_name    text        not null,
    date_of_birth   date        not null,
    email           text        not null,
    phone           text        not null,
    primary_upi_id  text        not null default '',
    -- PAN / Aadhaar: only masked form persisted. Plaintext (if ever needed)
    -- decrypted via Edge Function from KMS-wrapped ciphertext.
    pan_masked      text        not null default '',
    pan_cipher_ref  text,                                  -- KMS object key, nullable until KYC done
    aadhaar_masked  text        not null default '',
    aadhaar_cipher_ref text,
    kyc_status      kyc_status  not null default 'pending',
    theme           app_theme   not null default 'system',
    lock_timer_sec  smallint    not null default 30,       -- 0 = never
    created_at      timestamptz not null default now(),
    updated_at      timestamptz not null default now()
);

create unique index profiles_email_idx on profiles (lower(email));
create unique index profiles_phone_idx on profiles (phone);

comment on column profiles.pan_cipher_ref     is 'KMS-wrapped ciphertext object key. Plaintext never stored in row.';
comment on column profiles.aadhaar_cipher_ref is 'KMS-wrapped ciphertext object key. Plaintext never stored in row.';
comment on column profiles.lock_timer_sec     is '0 = never lock; otherwise seconds until app re-lock.';

-- ============================================================
-- addresses
-- ============================================================

create table addresses (
    id           uuid primary key default gen_random_uuid(),
    user_id      uuid not null references auth.users(id) on delete cascade,
    label        text not null,                            -- e.g. "Home", "Office"
    line1        text not null,
    line2        text,
    city         text not null,
    state        text not null,
    pincode      text not null,                            -- 6-digit India; text for leading zeros + future i18n
    country      text not null default 'IN',
    is_primary   boolean not null default false,
    created_at   timestamptz not null default now(),
    updated_at   timestamptz not null default now(),
    constraint addresses_pincode_chk check (pincode ~ '^[0-9]{4,10}$')
);

create index addresses_user_idx on addresses (user_id);

-- Only one primary address per user.
create unique index addresses_one_primary_per_user
    on addresses (user_id) where is_primary;

-- ============================================================
-- notification_preferences
-- 1:1 with profile. Split out so it can be updated without locking profile row.
-- ============================================================

create table notification_preferences (
    user_id              uuid primary key references auth.users(id) on delete cascade,
    transaction_alerts   boolean not null default true,
    promotional_offers   boolean not null default false,
    security_alerts      boolean not null default true,
    bill_reminders       boolean not null default true,
    updated_at           timestamptz not null default now()
);

-- ============================================================
-- payment_preferences
-- Limits stored in minor units (paise) + currency.
-- ============================================================

create table payment_preferences (
    user_id                          uuid primary key references auth.users(id) on delete cascade,
    default_upi_id                   text not null default '',
    per_transaction_limit_minor      bigint not null default 10000000,    -- ₹1L default
    daily_limit_minor                bigint not null default 50000000,    -- ₹5L default
    large_amount_otp_threshold_minor bigint not null default 1000000,     -- ₹10K default
    currency                         text   not null default 'INR',
    updated_at                       timestamptz not null default now(),
    constraint payment_prefs_currency_chk check (currency in ('INR','USD')),
    constraint payment_prefs_limits_chk   check (
        per_transaction_limit_minor >= 0
        and daily_limit_minor >= 0
        and large_amount_otp_threshold_minor >= 0
    )
);

-- ============================================================
-- updated_at trigger
-- ============================================================

create or replace function set_updated_at() returns trigger as $$
begin
    new.updated_at := now();
    return new;
end;
$$ language plpgsql;

create trigger profiles_set_updated_at
    before update on profiles
    for each row execute function set_updated_at();

create trigger addresses_set_updated_at
    before update on addresses
    for each row execute function set_updated_at();

create trigger notification_preferences_set_updated_at
    before update on notification_preferences
    for each row execute function set_updated_at();

create trigger payment_preferences_set_updated_at
    before update on payment_preferences
    for each row execute function set_updated_at();
