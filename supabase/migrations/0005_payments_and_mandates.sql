-- 0005_payments_and_mandates.sql
-- Beneficiaries, billers (catalog), saved_bills, autopay mandates.
-- billers table is global catalog (no user_id) — read by all, written by service_role.
-- Money rule: bigint minor units + companion currency.

create type biller_category as enum (
    'electricity', 'dth', 'gas', 'water', 'lpg', 'broadband',
    'postpaid', 'insurance', 'credit_card', 'education',
    'municipal_tax', 'rent', 'subscriptions'
);

create type mandate_frequency as enum ('monthly', 'quarterly', 'annually');
create type mandate_status    as enum ('active', 'revoked');

-- ============================================================
-- beneficiaries
-- Per-user payee directory.
-- ============================================================

create table beneficiaries (
    id                       uuid primary key default gen_random_uuid(),
    user_id                  uuid not null references auth.users(id) on delete cascade,
    display_name             text not null,
    vpa                      text,                              -- UPI handle
    bank_name                text,
    account_number_suffix    text,                              -- last 4 only
    ifsc                     text,
    is_favourite             boolean not null default false,
    created_at               timestamptz not null default now(),
    updated_at               timestamptz not null default now(),
    constraint beneficiaries_suffix_chk check (
        account_number_suffix is null or account_number_suffix ~ '^[0-9]{2,6}$'
    ),
    constraint beneficiaries_ifsc_chk check (
        ifsc is null or ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'
    ),
    -- Must have at least one of VPA or (bank + account suffix).
    constraint beneficiaries_payee_chk check (
        vpa is not null
        or (bank_name is not null and account_number_suffix is not null)
    )
);

create index beneficiaries_user_idx on beneficiaries (user_id);
create unique index beneficiaries_user_vpa_idx
    on beneficiaries (user_id, lower(vpa)) where vpa is not null;

-- ============================================================
-- billers
-- Global catalog. Service-role writes; everyone reads.
-- ============================================================

create table billers (
    id                          uuid primary key default gen_random_uuid(),
    name                        text not null,
    category                    biller_category not null,
    icon                        text not null,                  -- SF Symbol name
    regions                     text[] not null default '{}',   -- ISO state codes / 'ALL'
    requires_consumer_number    boolean not null default true,
    consumer_number_label       text not null default 'Consumer Number',
    is_active                   boolean not null default true,
    created_at                  timestamptz not null default now(),
    updated_at                  timestamptz not null default now()
);

create index billers_category_idx on billers (category) where is_active;
create unique index billers_name_category_idx on billers (lower(name), category);

-- ============================================================
-- saved_bills
-- Per-user shortcut: "my electricity bill at this consumer number".
-- ============================================================

create table saved_bills (
    id              uuid primary key default gen_random_uuid(),
    user_id         uuid not null references auth.users(id) on delete cascade,
    biller_id       uuid not null references billers(id) on delete restrict,
    biller_name     text not null,                              -- denormalized for fast list render
    nickname        text,
    consumer_number text not null,
    due_date        date,
    amount_due_minor bigint,
    currency        text not null default 'INR',
    created_at      timestamptz not null default now(),
    updated_at      timestamptz not null default now(),
    constraint saved_bills_currency_chk check (currency in ('INR','USD')),
    constraint saved_bills_amount_chk   check (amount_due_minor is null or amount_due_minor >= 0)
);

create index saved_bills_user_idx on saved_bills (user_id);
create unique index saved_bills_user_biller_consumer_idx
    on saved_bills (user_id, biller_id, consumer_number);

-- ============================================================
-- mandates (autopay)
-- ============================================================

create table mandates (
    id                uuid primary key default gen_random_uuid(),
    user_id           uuid not null references auth.users(id) on delete cascade,
    bill_id           uuid references saved_bills(id) on delete set null,
    biller_name       text not null,
    biller_icon       text not null,
    max_amount_minor  bigint not null,
    currency          text not null default 'INR',
    frequency         mandate_frequency not null,
    start_date        date not null,
    end_date          date,
    status            mandate_status not null default 'active',
    created_at        timestamptz not null default now(),
    updated_at        timestamptz not null default now(),
    constraint mandates_currency_chk check (currency in ('INR','USD')),
    constraint mandates_amount_chk   check (max_amount_minor > 0),
    constraint mandates_dates_chk    check (end_date is null or end_date >= start_date)
);

create index mandates_user_status_idx on mandates (user_id, status);

-- ============================================================
-- updated_at triggers
-- ============================================================

create trigger beneficiaries_set_updated_at
    before update on beneficiaries
    for each row execute function set_updated_at();

create trigger billers_set_updated_at
    before update on billers
    for each row execute function set_updated_at();

create trigger saved_bills_set_updated_at
    before update on saved_bills
    for each row execute function set_updated_at();

create trigger mandates_set_updated_at
    before update on mandates
    for each row execute function set_updated_at();
