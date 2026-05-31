-- 0002_accounts_and_transactions.sql
-- Accounts, transactions, balance_history.
-- Money rule: bigint minor units (paise for INR, cents for USD) + companion currency.
-- Soft delete on transactions for regulatory retention.

-- ============================================================
-- Enums
-- ============================================================

create type account_kind   as enum ('checking', 'savings', 'investment');
create type txn_direction  as enum ('credit', 'debit');

-- ============================================================
-- accounts
-- ============================================================

create table accounts (
    id                       uuid primary key default gen_random_uuid(),
    user_id                  uuid not null references auth.users(id) on delete cascade,
    kind                     account_kind not null,
    display_name             text not null,
    account_number_suffix    text not null,                  -- last 4, never full PAN
    balance_minor            bigint not null default 0,
    currency                 text   not null default 'INR',
    is_primary               boolean not null default false,
    created_at               timestamptz not null default now(),
    updated_at               timestamptz not null default now(),
    constraint accounts_currency_chk check (currency in ('INR','USD')),
    -- Savings/checking cannot go negative without overdraft (out of scope). Investment may.
    constraint accounts_balance_chk  check (
        kind = 'investment' or balance_minor >= 0
    ),
    constraint accounts_suffix_chk   check (account_number_suffix ~ '^[0-9]{2,6}$')
);

create index accounts_user_idx        on accounts (user_id);
create index accounts_user_kind_idx   on accounts (user_id, kind);

-- One primary account per user.
create unique index accounts_one_primary_per_user
    on accounts (user_id) where is_primary;

-- ============================================================
-- transactions
-- High-volume table — partition-ready by ts if scale demands later.
-- ============================================================

create table transactions (
    id           uuid primary key default gen_random_uuid(),
    user_id      uuid not null references auth.users(id) on delete cascade,
    account_id   uuid not null references accounts(id) on delete restrict,
    ts           timestamptz not null,                       -- merchant-stamped or server now()
    merchant     text not null,
    memo         text,
    amount_minor bigint not null,                            -- positive value; sign comes from direction
    currency     text not null default 'INR',
    direction    txn_direction not null,
    category     text,                                       -- e.g. groceries, rent, salary
    -- Idempotency: server-side mutators should write idempotency_key matching idempotency_keys.key
    idempotency_key text,
    deleted_at   timestamptz,                                -- soft delete; retain for regulatory window
    created_at   timestamptz not null default now(),
    constraint transactions_currency_chk check (currency in ('INR','USD')),
    constraint transactions_amount_chk   check (amount_minor > 0)
);

-- Index for hot path: list user's transactions newest-first.
create index transactions_user_ts_idx on transactions (user_id, ts desc) where deleted_at is null;

-- Index for account detail screen.
create index transactions_account_ts_idx on transactions (account_id, ts desc) where deleted_at is null;

-- Lookup by idempotency_key when retrying a write.
create unique index transactions_idempotency_idx
    on transactions (user_id, idempotency_key)
    where idempotency_key is not null;

-- ============================================================
-- balance_history
-- Daily snapshot per account. Used for charts.
-- ============================================================

create table balance_history (
    id            uuid primary key default gen_random_uuid(),
    user_id       uuid not null references auth.users(id) on delete cascade,
    account_id    uuid not null references accounts(id) on delete cascade,
    as_of_date    date not null,
    balance_minor bigint not null,
    currency      text not null default 'INR',
    created_at    timestamptz not null default now(),
    constraint balance_history_currency_chk check (currency in ('INR','USD'))
);

-- One snapshot per account per day.
create unique index balance_history_account_date_idx
    on balance_history (account_id, as_of_date);

-- Range queries: 90-day chart.
create index balance_history_user_date_idx
    on balance_history (user_id, as_of_date desc);

-- ============================================================
-- idempotency_keys
-- Cross-table dedupe for mutating Edge Functions (transfer, pay-bill, etc.).
-- 24h TTL; cleaned by scheduled function.
-- ============================================================

create table idempotency_keys (
    key           text not null,
    user_id       uuid not null references auth.users(id) on delete cascade,
    response_body jsonb,
    expires_at    timestamptz not null default (now() + interval '24 hours'),
    created_at    timestamptz not null default now(),
    primary key (user_id, key)
);

create index idempotency_keys_expires_idx on idempotency_keys (expires_at);

-- ============================================================
-- updated_at triggers
-- ============================================================

create trigger accounts_set_updated_at
    before update on accounts
    for each row execute function set_updated_at();
