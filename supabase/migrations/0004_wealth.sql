-- 0004_wealth.sql
-- Holdings, SIPs, financial goals, portfolio snapshots, price history.
-- Money rule: bigint minor units + companion currency.
-- Quantities (shares, gold grams) stored as numeric(20,8) — fractional allowed.

create type asset_class as enum (
    'stocks', 'mutual_fund', 'nps', 'epf', 'fixed_deposit', 'gold', 'cash'
);

create type sip_status as enum ('active', 'paused', 'cancelled');

-- ============================================================
-- holdings
-- One row per instrument the user owns.
-- ============================================================

create table holdings (
    id                       uuid primary key default gen_random_uuid(),
    user_id                  uuid not null references auth.users(id) on delete cascade,
    asset_class              asset_class not null,
    symbol                   text not null,                    -- ticker / scheme code / FD ref
    name                     text not null,
    quantity                 numeric(24,8) not null default 0,
    quantity_unit            text not null default 'units',    -- 'shares', 'units', 'grams', 'INR'
    average_buy_price_minor  bigint not null default 0,
    current_price_minor      bigint not null default 0,
    current_value_minor      bigint not null default 0,
    invested_value_minor     bigint not null default 0,
    day_delta_minor          bigint not null default 0,
    day_delta_percent        numeric(8,4) not null default 0,  -- e.g. -1.2345
    currency                 text   not null default 'INR',
    created_at               timestamptz not null default now(),
    updated_at               timestamptz not null default now(),
    constraint holdings_currency_chk check (currency in ('INR','USD')),
    constraint holdings_qty_chk      check (quantity >= 0)
);

create index holdings_user_class_idx on holdings (user_id, asset_class);

-- ============================================================
-- holding_price_history
-- Time-series for charts. Daily granularity by default.
-- ============================================================

create table holding_price_history (
    id          uuid primary key default gen_random_uuid(),
    holding_id  uuid not null references holdings(id) on delete cascade,
    user_id     uuid not null references auth.users(id) on delete cascade,
    as_of_date  date not null,
    price       numeric(18,4) not null,                        -- raw display price (not minor)
    created_at  timestamptz not null default now()
);

create unique index holding_price_history_holding_date_idx
    on holding_price_history (holding_id, as_of_date);

-- ============================================================
-- sips
-- Systematic Investment Plans.
-- ============================================================

create table sips (
    id                      uuid primary key default gen_random_uuid(),
    user_id                 uuid not null references auth.users(id) on delete cascade,
    fund_name               text not null,
    monthly_amount_minor    bigint not null,
    currency                text not null default 'INR',
    status                  sip_status not null default 'active',
    cancelled_on            date,                              -- set only when status = 'cancelled'
    start_date              date not null,
    next_installment_date   date,
    total_installments      integer not null default 0,
    completed_installments  integer not null default 0,
    linked_holding_id       uuid references holdings(id) on delete set null,
    created_at              timestamptz not null default now(),
    updated_at              timestamptz not null default now(),
    constraint sips_currency_chk     check (currency in ('INR','USD')),
    constraint sips_amount_chk       check (monthly_amount_minor > 0),
    constraint sips_installments_chk check (
        total_installments     >= 0
        and completed_installments >= 0
        and completed_installments <= total_installments
    ),
    constraint sips_cancelled_chk    check (
        (status = 'cancelled' and cancelled_on is not null)
        or (status <> 'cancelled' and cancelled_on is null)
    )
);

create index sips_user_status_idx on sips (user_id, status);

-- ============================================================
-- financial_goals
-- ============================================================

create table financial_goals (
    id                          uuid primary key default gen_random_uuid(),
    user_id                     uuid not null references auth.users(id) on delete cascade,
    icon                        text not null,                 -- SF Symbol name
    name                        text not null,
    target_amount_minor         bigint not null,
    current_amount_minor        bigint not null default 0,
    target_date                 date not null,
    monthly_contribution_minor  bigint not null default 0,
    currency                    text not null default 'INR',
    created_at                  timestamptz not null default now(),
    updated_at                  timestamptz not null default now(),
    constraint goals_currency_chk check (currency in ('INR','USD')),
    constraint goals_amounts_chk  check (
        target_amount_minor > 0
        and current_amount_minor >= 0
        and monthly_contribution_minor >= 0
    )
);

create index financial_goals_user_idx on financial_goals (user_id);

-- M:N: goal -> linked holdings (multiple goals can share a holding).
create table financial_goal_holdings (
    goal_id    uuid not null references financial_goals(id) on delete cascade,
    holding_id uuid not null references holdings(id) on delete cascade,
    primary key (goal_id, holding_id)
);

create index financial_goal_holdings_holding_idx on financial_goal_holdings (holding_id);

-- ============================================================
-- portfolio_snapshots
-- Daily aggregate per user. Used for net-worth chart + analytics.
-- ============================================================

create table portfolio_snapshots (
    id                          uuid primary key default gen_random_uuid(),
    user_id                     uuid not null references auth.users(id) on delete cascade,
    as_of_date                  date not null,
    net_worth_minor             bigint not null,
    net_worth_delta_minor       bigint not null default 0,
    net_worth_delta_percent     numeric(8,4) not null default 0,
    all_time_delta_minor        bigint not null default 0,
    all_time_delta_percent      numeric(8,4) not null default 0,
    currency                    text not null default 'INR',
    created_at                  timestamptz not null default now(),
    constraint portfolio_currency_chk check (currency in ('INR','USD'))
);

create unique index portfolio_snapshots_user_date_idx
    on portfolio_snapshots (user_id, as_of_date);

-- ============================================================
-- updated_at triggers
-- ============================================================

create trigger holdings_set_updated_at
    before update on holdings
    for each row execute function set_updated_at();

create trigger sips_set_updated_at
    before update on sips
    for each row execute function set_updated_at();

create trigger financial_goals_set_updated_at
    before update on financial_goals
    for each row execute function set_updated_at();
