-- 0007_statements.sql
-- Account/card statements. PDFs in Supabase Storage bucket 'statements'.
-- pdf_path = storage object key; signed URLs minted on demand by Edge Function.

create table statements (
    id              uuid primary key default gen_random_uuid(),
    user_id         uuid not null references auth.users(id) on delete cascade,
    -- Owner: account or card. Polymorphic — owner_id is the FK target.
    owner_kind      text not null,
    owner_id        uuid not null,
    owner_name      text not null,                              -- denormalized for fast list render
    period_start    date not null,
    period_end      date not null,
    closing_balance_minor bigint not null default 0,
    currency        text not null default 'INR',
    pdf_path        text,                                       -- storage key in 'statements' bucket
    is_pdf_available boolean generated always as (pdf_path is not null) stored,
    deleted_at      timestamptz,                                -- soft delete for retention
    created_at      timestamptz not null default now(),
    constraint statements_currency_chk check (currency in ('INR','USD')),
    constraint statements_owner_chk    check (owner_kind in ('account','card')),
    constraint statements_period_chk   check (period_end >= period_start)
);

create index statements_user_period_idx
    on statements (user_id, period_end desc) where deleted_at is null;

create index statements_owner_idx
    on statements (owner_kind, owner_id, period_end desc) where deleted_at is null;

create unique index statements_owner_period_idx
    on statements (owner_kind, owner_id, period_start, period_end)
    where deleted_at is null;

comment on column statements.pdf_path is
    'Storage object key in bucket ''statements''. Use Edge Function to mint signed URL.';
comment on column statements.owner_kind is
    'Polymorphic ref. ''account'' -> accounts.id; ''card'' -> cards.id. No FK due to polymorphism.';

-- Storage bucket is created via Supabase dashboard or seed script (cannot be in migration SQL
-- without storage extension calls). Add via:
--   insert into storage.buckets (id, name, public) values ('statements', 'statements', false);
-- See seed/storage_setup.sql.
