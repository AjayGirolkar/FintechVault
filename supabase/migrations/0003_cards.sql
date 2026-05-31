-- 0003_cards.sql
-- Credit/debit cards. PAN never stored — only last4 + KMS cipher ref.
-- Money rule: bigint minor units + companion currency.

create type card_network      as enum ('visa', 'mastercard', 'rupay', 'amex');
create type card_gradient_hint as enum ('teal', 'cobalt', 'graphite', 'rose');

create table cards (
    id                    uuid primary key default gen_random_uuid(),
    user_id               uuid not null references auth.users(id) on delete cascade,
    issuer                text not null,                          -- e.g. "HDFC Bank"
    product_name          text not null,                          -- e.g. "Millennia"
    last_four             text not null,
    -- Plaintext PAN never persisted. cipher_ref points to KMS-wrapped object.
    encrypted_pan_ref     text,
    encrypted_cvv_ref     text,
    expiry_month          smallint not null,
    expiry_year           smallint not null,
    network               card_network not null,
    gradient_hint         card_gradient_hint not null default 'cobalt',
    outstanding_minor     bigint not null default 0,
    available_credit_minor bigint not null default 0,
    credit_limit_minor    bigint not null default 0,
    minimum_due_minor     bigint not null default 0,
    total_due_minor       bigint not null default 0,
    due_date              date,
    reward_points         integer not null default 0,
    currency              text   not null default 'INR',
    is_frozen             boolean not null default false,
    deleted_at            timestamptz,
    created_at            timestamptz not null default now(),
    updated_at            timestamptz not null default now(),
    constraint cards_currency_chk     check (currency in ('INR','USD')),
    constraint cards_last_four_chk    check (last_four ~ '^[0-9]{4}$'),
    constraint cards_expiry_month_chk check (expiry_month between 1 and 12),
    constraint cards_expiry_year_chk  check (expiry_year between 2024 and 2099),
    constraint cards_amounts_chk      check (
        outstanding_minor >= 0
        and available_credit_minor >= 0
        and credit_limit_minor >= 0
        and minimum_due_minor >= 0
        and total_due_minor >= 0
        and reward_points >= 0
    )
);

create index cards_user_idx on cards (user_id) where deleted_at is null;

comment on column cards.encrypted_pan_ref is 'KMS-wrapped ciphertext object key. Plaintext never stored.';
comment on column cards.encrypted_cvv_ref is 'KMS-wrapped ciphertext object key. Plaintext never stored.';

create trigger cards_set_updated_at
    before update on cards
    for each row execute function set_updated_at();
