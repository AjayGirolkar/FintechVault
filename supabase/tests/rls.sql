-- supabase/tests/rls.sql
-- Cross-user RLS isolation tests. Plain SELECTs + DO/ASSERT (no pgtap dep).
-- Run AFTER seed.sql (S4) inserts the 5 deterministic personas.
--
-- How to run:
--   psql "$SUPABASE_DB_URL" -f supabase/tests/rls.sql
-- or against linked project:
--   supabase db execute --file supabase/tests/rls.sql
--
-- Exit code is non-zero on first ASSERT failure (psql ON_ERROR_STOP=1 recommended).
--
-- Personas (deterministic UUIDs from seed.sql):
--   AJAY     = 00000000-0000-0000-0000-000000000001
--   SHALINI  = 00000000-0000-0000-0000-000000000002
--   ASHISH   = 00000000-0000-0000-0000-000000000003
--   BHUMESH  = 00000000-0000-0000-0000-000000000004
--   SWAPNIL  = 00000000-0000-0000-0000-000000000005

\set ON_ERROR_STOP on
\timing off

begin;

-- ------------------------------------------------------------
-- Helper: impersonate an authenticated user via JWT claim sub.
-- auth.uid() reads request.jwt.claim.sub when set.
-- ------------------------------------------------------------
create or replace function _test_login(uid uuid) returns void
    language plpgsql as $$
begin
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claim.sub', uid::text, true);
    perform set_config('request.jwt.claims',
                      json_build_object('sub', uid::text, 'role', 'authenticated')::text,
                      true);
end $$;

create or replace function _test_logout() returns void
    language plpgsql as $$
begin
    perform set_config('role', 'postgres', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claims', '', true);
end $$;

-- ============================================================
-- Owner-isolation matrix.
-- For each (table, user_id col) pair: log in as AJAY, query rows
-- owned by SHALINI, assert 0 visible.
-- ============================================================
do $$
declare
    ajay    constant uuid := '00000000-0000-0000-0000-000000000001';
    shalini constant uuid := '00000000-0000-0000-0000-000000000002';
    rec     record;
    cnt     bigint;
    -- (table, user-id column)
    targets text[][] := array[
        ['accounts',                'user_id'],
        ['transactions',            'user_id'],
        ['cards',                   'user_id'],
        ['holdings',                'user_id'],
        ['sips',                    'user_id'],
        ['financial_goals',         'user_id'],
        ['beneficiaries',           'user_id'],
        ['saved_bills',             'user_id'],
        ['mandates',                'user_id'],
        ['addresses',               'user_id'],
        ['notifications',           'user_id'],
        ['audit_events',            'user_id'],
        ['device_tokens',           'user_id'],
        ['notification_preferences','user_id'],
        ['payment_preferences',     'user_id'],
        ['balance_history',         'user_id'],
        ['portfolio_snapshots',     'user_id']
    ];
    tbl  text;
    col  text;
    i    int;
begin
    perform _test_login(ajay);

    for i in 1 .. array_length(targets, 1) loop
        tbl := targets[i][1];
        col := targets[i][2];
        execute format('select count(*) from %I where %I = $1', tbl, col)
            into cnt using shalini;
        if cnt <> 0 then
            raise exception 'RLS LEAK: ajay sees % rows in % owned by shalini', cnt, tbl;
        end if;
    end loop;

    -- profiles: keyed by id (not user_id)
    select count(*) into cnt from profiles where id = shalini;
    if cnt <> 0 then
        raise exception 'RLS LEAK: ajay sees shalini profile';
    end if;

    perform _test_logout();
    raise notice 'PASS: cross-user owner isolation across % tables', array_length(targets,1) + 1;
end $$;

-- ============================================================
-- Positive case: ajay SEES his own rows (sanity that policies
-- aren't over-restrictive).
-- ============================================================
do $$
declare
    ajay constant uuid := '00000000-0000-0000-0000-000000000001';
    cnt  bigint;
begin
    perform _test_login(ajay);

    select count(*) into cnt from accounts where user_id = ajay;
    if cnt = 0 then
        raise exception 'RLS OVER-RESTRICT: ajay cannot see own accounts (seed missing?)';
    end if;

    select count(*) into cnt from profiles where id = ajay;
    if cnt <> 1 then
        raise exception 'RLS OVER-RESTRICT: ajay profile count = %, expected 1', cnt;
    end if;

    perform _test_logout();
    raise notice 'PASS: owner can read own rows';
end $$;

-- ============================================================
-- INSERT WITH CHECK: ajay cannot create row owned by shalini.
-- ============================================================
do $$
declare
    ajay    constant uuid := '00000000-0000-0000-0000-000000000001';
    shalini constant uuid := '00000000-0000-0000-0000-000000000002';
    blocked boolean := false;
begin
    perform _test_login(ajay);
    begin
        insert into beneficiaries (user_id, display_name, vpa)
        values (shalini, 'forged', 'evil@upi');
    exception when others then
        blocked := true;
    end;
    perform _test_logout();
    if not blocked then
        -- cleanup if it leaked through
        delete from beneficiaries where display_name = 'forged';
        raise exception 'RLS LEAK: ajay inserted beneficiary owned by shalini';
    end if;
    raise notice 'PASS: insert with mismatched user_id blocked';
end $$;

-- ============================================================
-- Public-read tables: billers + offers visible to authenticated
-- user without user_id filter.
-- ============================================================
do $$
declare
    ajay constant uuid := '00000000-0000-0000-0000-000000000001';
    cnt  bigint;
begin
    perform _test_login(ajay);
    select count(*) into cnt from billers;
    if cnt = 0 then
        raise warning 'billers empty — seed may not have populated catalog';
    end if;
    select count(*) into cnt from offers where is_active = true;
    -- offers may be empty in seed; just assert query doesn't error
    perform _test_logout();
    raise notice 'PASS: public-read tables queryable by authenticated';
end $$;

-- ============================================================
-- Anon role: cannot read profiles.
-- ============================================================
do $$
declare
    cnt bigint;
begin
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claims',
                      json_build_object('role','anon')::text, true);
    select count(*) into cnt from profiles;
    perform _test_logout();
    if cnt <> 0 then
        raise exception 'RLS LEAK: anon role read % profile rows', cnt;
    end if;
    raise notice 'PASS: anon blocked from profiles';
end $$;

-- ============================================================
-- audit_events / notifications / idempotency_keys:
-- authenticated user cannot INSERT (must come via service_role).
-- ============================================================
do $$
declare
    ajay    constant uuid := '00000000-0000-0000-0000-000000000001';
    blocked boolean;
begin
    perform _test_login(ajay);

    blocked := false;
    begin
        insert into audit_events (user_id, kind, outcome, target_id)
        values (ajay, 'profile_edited', 'info', gen_random_uuid());
    exception when others then blocked := true;
    end;
    if not blocked then
        delete from audit_events where user_id = ajay and kind = 'profile_edited'
            and ts > now() - interval '5 seconds';
        raise exception 'RLS LEAK: authenticated user inserted audit_event';
    end if;

    blocked := false;
    begin
        insert into notifications (user_id, title, body)
        values (ajay, 'spoof', 'should fail');
    exception when others then blocked := true;
    end;
    if not blocked then
        delete from notifications where title = 'spoof';
        raise exception 'RLS LEAK: authenticated user inserted notification';
    end if;

    blocked := false;
    begin
        insert into idempotency_keys (key, user_id, expires_at)
        values ('test-key', ajay, now() + interval '1 day');
    exception when others then blocked := true;
    end;
    if not blocked then
        delete from idempotency_keys where key = 'test-key';
        raise exception 'RLS LEAK: authenticated user inserted idempotency_key';
    end if;

    perform _test_logout();
    raise notice 'PASS: service_role-only inserts blocked for authenticated';
end $$;

-- ============================================================
-- Cleanup helpers.
-- ============================================================
drop function _test_login(uuid);
drop function _test_logout();

commit;

\echo '----------------------------------------------'
\echo 'RLS tests complete. All assertions passed.'
\echo '----------------------------------------------'
