-- supabase/seed.sql
-- Idempotent seed: 5 test personas + global catalogs.
-- Run via `supabase db reset` (local) or psql against linked remote.
--
-- Deterministic UUIDs: '00000000-0000-0000-0000-00000000000<N>' for user N.
-- Password for all 5 (email login): "Password123!"
-- OTP test code (set in Supabase dashboard → Auth → Phone): 123456
--
-- Persona index:
--   1 Ajay Girolkar    — Senior iOS eng, 33, ~₹6.5L, 2 cards, SIP, AI active
--   2 Shalini Bajpai   — Small biz owner, 38, ~₹18L, GST mandates    (TODO next session)
--   3 Ashish Girolkar  — Student, 22, ~₹35K, sparse history          (TODO next session)
--   4 Bhumesh Parate   — Retired, 64, ~₹1.2Cr MF+gold+EPF            (TODO next session)
--   5 Swapnil Thawkar  — Marketing mgr, 36, ~₹3.8L, 3 cards, EMIs    (TODO next session)
--
-- Sections in this file (persona 1 only currently written):
--   1. Reset
--   2. auth.users (all 5)
--   3. Global billers catalog
--   4. Persona 1: Ajay  ← THIS SESSION
--   5. Persona 2-5      ← stubbed; fill in subsequent sessions

\set ON_ERROR_STOP on
begin;

-- ============================================================
-- 1. Reset (safe re-runs)
-- ============================================================
-- ON DELETE CASCADE from auth.users wipes all owned rows in app tables.
delete from auth.users
 where id in (
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
 );

delete from billers
 where lower(name) in ('bescom', 'airtel dth', 'tata power', 'bwssb', 'act fibernet', 'lic india');

delete from offers
 where title in ('Festive Cashback', 'Zero-fee SIP Month');

-- ============================================================
-- 2. auth.users — 5 personas
-- ============================================================
insert into auth.users (
    instance_id, id, aud, role,
    email, phone,
    encrypted_password,
    email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
) values
('00000000-0000-0000-0000-000000000000',
 '00000000-0000-0000-0000-000000000001',
 'authenticated', 'authenticated',
 'ajay.test@finvault.app', '+919900000001',
 crypt('Password123!', gen_salt('bf')),
 now(), now(),
 '{"provider":"phone","providers":["phone","email"]}'::jsonb,
 '{"full_name":"Ajay Girolkar"}'::jsonb,
 now(), now(), '', '', '', ''),

('00000000-0000-0000-0000-000000000000',
 '00000000-0000-0000-0000-000000000002',
 'authenticated', 'authenticated',
 'shalini.test@finvault.app', '+919900000002',
 crypt('Password123!', gen_salt('bf')),
 now(), now(),
 '{"provider":"phone","providers":["phone","email"]}'::jsonb,
 '{"full_name":"Shalini Bajpai"}'::jsonb,
 now(), now(), '', '', '', ''),

('00000000-0000-0000-0000-000000000000',
 '00000000-0000-0000-0000-000000000003',
 'authenticated', 'authenticated',
 'ashish.test@finvault.app', '+919900000003',
 crypt('Password123!', gen_salt('bf')),
 now(), now(),
 '{"provider":"phone","providers":["phone","email"]}'::jsonb,
 '{"full_name":"Ashish Girolkar"}'::jsonb,
 now(), now(), '', '', '', ''),

('00000000-0000-0000-0000-000000000000',
 '00000000-0000-0000-0000-000000000004',
 'authenticated', 'authenticated',
 'bhumesh.test@finvault.app', '+919900000004',
 crypt('Password123!', gen_salt('bf')),
 now(), now(),
 '{"provider":"phone","providers":["phone","email"]}'::jsonb,
 '{"full_name":"Bhumesh Parate"}'::jsonb,
 now(), now(), '', '', '', ''),

('00000000-0000-0000-0000-000000000000',
 '00000000-0000-0000-0000-000000000005',
 'authenticated', 'authenticated',
 'swapnil.test@finvault.app', '+919900000005',
 crypt('Password123!', gen_salt('bf')),
 now(), now(),
 '{"provider":"phone","providers":["phone","email"]}'::jsonb,
 '{"full_name":"Swapnil Thawkar"}'::jsonb,
 now(), now(), '', '', '', '');

-- Matching identities row (Supabase needs it for password login flow on newer versions).
-- Skipped here; password sign-in still works via auth.users when identities absent on most versions.
-- Re-introduce via auth.admin API if login fails on a given supabase release.

-- ============================================================
-- 3. Global catalogs: billers + offers
-- ============================================================
insert into billers (name, category, icon, regions, requires_consumer_number, consumer_number_label) values
('BESCOM',        'electricity',   'bolt.fill',          array['KA'],  true,  'RR Number'),
('Tata Power',    'electricity',   'bolt.fill',          array['MH','DL'], true, 'Consumer Number'),
('BWSSB',         'water',         'drop.fill',          array['KA'],  true,  'RR Number'),
('Airtel DTH',    'dth',           'tv.fill',            array['ALL'], true,  'Customer ID'),
('ACT Fibernet',  'broadband',     'wifi',               array['ALL'], true,  'Account ID'),
('LIC India',     'insurance',     'shield.lefthalf.filled', array['ALL'], true, 'Policy Number');

insert into offers (title, subtitle, cta_title, deeplink, starts_at, ends_at, is_active) values
('Festive Cashback',    '5% on UPI payments above ₹500',         'Pay now',   'transactions', now() - interval '7 days', now() + interval '21 days', true),
('Zero-fee SIP Month',  'No transaction fee on SIPs this month', 'Start SIP', 'wealth',       now() - interval '3 days', now() + interval '27 days', true);

-- ============================================================
-- 4. Persona 1 — Ajay Girolkar
-- ============================================================

-- 4a. profile
insert into profiles (id, full_name, display_name, date_of_birth, email, phone, primary_upi_id, pan_masked, aadhaar_masked, kyc_status, theme, lock_timer_sec)
values (
    '00000000-0000-0000-0000-000000000001',
    'Ajay Girolkar', 'Ajay',
    '1992-08-14',
    'ajay.test@finvault.app', '+919900000001',
    'ajay@okhdfcbank',
    'ABCDE****1F', 'XXXX-XXXX-1234',
    'full', 'dark', 60
);

insert into notification_preferences (user_id, transaction_alerts, promotional_offers, security_alerts, bill_reminders)
values ('00000000-0000-0000-0000-000000000001', true, false, true, true)
on conflict (user_id) do nothing;

insert into payment_preferences (user_id, default_upi_id, per_transaction_limit_minor, daily_limit_minor, large_amount_otp_threshold_minor)
values ('00000000-0000-0000-0000-000000000001', 'ajay@okhdfcbank', 5000000, 10000000, 1000000)
on conflict (user_id) do nothing;

-- 4b. addresses
insert into addresses (user_id, label, line1, line2, city, state, pincode, country, is_primary) values
('00000000-0000-0000-0000-000000000001', 'Home',   '12 Brigade Road', 'Apt 4B',     'Bengaluru', 'KA', '560001', 'IN', true),
('00000000-0000-0000-0000-000000000001', 'Office', 'TIAA Tech Center', 'Manyata Embassy', 'Bengaluru', 'KA', '560045', 'IN', false);

-- 4c. accounts (3) — deterministic UUIDs for FK from txns / balance_history
insert into accounts (id, user_id, kind, display_name, account_number_suffix, balance_minor, currency, is_primary) values
('a1000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'checking',   'HDFC Salary',     '4231',  42500000, 'INR', true),
('a1000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'savings',    'ICICI Savings',    '8809',  19000000, 'INR', false),
('a1000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'investment', 'Zerodha Demat',    '6612',   4000000, 'INR', false);
-- total ≈ ₹6.55L

-- 4d. balance_history — 90 daily snapshots for primary checking
-- random walk around current balance ±5%
insert into balance_history (user_id, account_id, as_of_date, balance_minor, currency)
select
    '00000000-0000-0000-0000-000000000001',
    'a1000000-0000-0000-0000-000000000001',
    (current_date - g)::date,
    (42500000 + ((random() - 0.5) * 4000000)::bigint),
    'INR'
from generate_series(0, 89) as g
on conflict (account_id, as_of_date) do nothing;

-- 4e. transactions — ~25 across last 60 days, realistic categories
insert into transactions (user_id, account_id, ts, merchant, memo, amount_minor, direction, category) values
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Zomato',              'Dinner',         48000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '2 days', 'Uber',                'Office ride',    32000,  'debit',  'transport'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '3 days', 'BigBasket',           'Weekly groc.',  280000,  'debit',  'groceries'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '4 days', 'BESCOM',              'Electricity',   145000,  'debit',  'utilities'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '5 days', 'Amazon',              'Shopping',      650000,  'debit',  'shopping'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '6 days', 'Swiggy',              'Lunch',          42000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '7 days', 'Indian Oil',          'Fuel',          250000,  'debit',  'transport'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '8 days', 'PVR Cinemas',         'Movie',          80000,  'debit',  'entertainment'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '9 days', 'Apollo Pharmacy',     '',               31000,  'debit',  'health'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '10 days','TIAA Payroll',        'Salary Oct',  18500000,  'credit', 'salary'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '11 days','Brigade Estates',     'Rent Oct',     5500000,  'debit',  'rent'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '13 days','Netflix',             'Subscription',  64900,  'debit',  'subscriptions'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '15 days','Croma',               'Headphones',   1500000, 'debit',  'shopping'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '18 days','HDFC SIP',            'Bluechip SIP',  2000000, 'debit',  'investment'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '20 days','Airtel',              'Postpaid',      89900,  'debit',  'utilities'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '22 days','Starbucks',           'Coffee',        38000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '25 days','Decathlon',           'Running shoes',  890000, 'debit', 'shopping'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '28 days','MakeMyTrip',          'Goa weekend',  2200000, 'debit',  'travel'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '30 days','Refund: Flipkart',    '',              150000, 'credit', 'refund'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '35 days','LIC Premium',         'Quarterly',     500000, 'debit',  'insurance'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '40 days','TIAA Payroll',        'Salary Sep', 18500000, 'credit', 'salary'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '42 days','Brigade Estates',     'Rent Sep',    5500000, 'debit',  'rent'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '45 days','Dividend: Reliance',  '',              78000, 'credit', 'dividend'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '50 days','BigBasket',           'Groceries',    230000, 'debit',  'groceries'),
('00000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', now() - interval '55 days','Uber',                'Airport',       95000, 'debit',  'transport');

-- 4f. cards (2)
insert into cards (id, user_id, issuer, product_name, last_four, expiry_month, expiry_year, network, gradient_hint, outstanding_minor, available_credit_minor, credit_limit_minor, minimum_due_minor, total_due_minor, due_date, reward_points)
values
('c1000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'HDFC Bank', 'Millennia',    '4419', 11, 2028, 'mastercard', 'cobalt',   3800000, 16200000, 20000000, 380000,  3800000, current_date + interval '12 days', 18420),
('c1000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'Axis Bank', 'Flipkart Co-brand', '7732', 4, 2027, 'visa', 'rose', 1200000, 8800000, 10000000, 120000, 1200000, current_date + interval '20 days', 5600);

-- 4g. holdings (mix: stocks + MF + gold + EPF)
insert into holdings (id, user_id, asset_class, symbol, name, quantity, quantity_unit, average_buy_price_minor, current_price_minor, current_value_minor, invested_value_minor, day_delta_minor, day_delta_percent) values
('b1000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'stocks',        'RELIANCE',   'Reliance Industries',         25,   'shares', 245000,  271500,  6787500,  6125000,  18750,  0.2800),
('b1000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'stocks',        'TCS',        'Tata Consultancy Services',   12,   'shares', 365000,  398000,  4776000,  4380000, -24000, -0.5000),
('b1000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'mutual_fund',   'PARAGPARIKH','Parag Parikh Flexi Cap',    1820.5, 'units',   5800,    7240, 13180420, 10558900,  31200,  0.2400),
('b1000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001', 'mutual_fund',   'AXISBLUE',   'Axis Bluechip Fund',         950.0, 'units',   5200,    5980,  5681000,  4940000, -8400, -0.1500),
('b1000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000001', 'gold',          'SGB-2027',   'Sovereign Gold Bond 2027',    50,   'grams',  580000,  712000,35600000, 29000000,  85000,  0.2400),
('b1000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000001', 'epf',           'EPFO',       'Employee Provident Fund',      1,   'INR',  98000000, 98000000,98000000, 98000000,      0,  0.0000);

-- 4h. sips (1 active)
insert into sips (id, user_id, fund_name, monthly_amount_minor, status, start_date, next_installment_date, total_installments, completed_installments, linked_holding_id)
values
('51000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'Parag Parikh Flexi Cap', 2000000, 'active', current_date - interval '24 months', current_date + interval '8 days', 60, 24, 'b1000000-0000-0000-0000-000000000003');

-- 4i. financial_goals (2)
insert into financial_goals (id, user_id, icon, name, target_amount_minor, current_amount_minor, target_date, monthly_contribution_minor) values
('91000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'house.fill',         'Bengaluru Apartment', 2500000000,  650000000, current_date + interval '5 years',  5000000),
('91000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'figure.walk.motion', 'Retirement 2055',     5000000000, 1200000000, current_date + interval '30 years', 3000000);

-- link goals to holdings
insert into financial_goal_holdings (goal_id, holding_id) values
('91000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000005'),  -- house ← gold
('91000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000003'),  -- retirement ← Parag Parikh
('91000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000004'),  -- retirement ← Axis Blue
('91000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000006');  -- retirement ← EPF

-- 4j. beneficiaries (3)
insert into beneficiaries (user_id, display_name, vpa, bank_name, account_number_suffix, ifsc, is_favourite) values
('00000000-0000-0000-0000-000000000001', 'Mom',         'mom@okaxis',     null,        null,   null,            true),
('00000000-0000-0000-0000-000000000001', 'Brokerage',   null,             'Zerodha',   '6612', 'HDFC0000001',   false),
('00000000-0000-0000-0000-000000000001', 'Landlord',    'brigade@okhdfc', null,        null,   null,            true);

-- 4k. saved_bills (2)
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000001', id, name, 'Home Power', 'BLR-RR-009281', current_date + interval '8 days', 145000
  from billers where lower(name) = 'bescom';
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000001', id, name, 'Home Internet', 'ACT-BLR-44021', current_date + interval '15 days', 119900
  from billers where lower(name) = 'act fibernet';

-- 4l. mandates (1)
insert into mandates (user_id, biller_name, biller_icon, max_amount_minor, frequency, start_date, status) values
('00000000-0000-0000-0000-000000000001', 'BESCOM', 'bolt.fill', 300000, 'monthly', current_date - interval '6 months', 'active');

-- 4m. notifications (mix read/unread)
insert into notifications (user_id, title, body, deeplink, is_read, ts) values
('00000000-0000-0000-0000-000000000001', 'Salary credited',     '₹1,85,000 from TIAA Payroll',      'transactions', true,  now() - interval '10 days'),
('00000000-0000-0000-0000-000000000001', 'SIP executed',         'Parag Parikh Flexi Cap ₹20,000',   'wealth',       true,  now() - interval '18 days'),
('00000000-0000-0000-0000-000000000001', 'BESCOM bill due',      'Pay ₹1,450 by ' || to_char(current_date + interval '8 days', 'DD Mon'), 'accounts', false, now() - interval '1 hour'),
('00000000-0000-0000-0000-000000000001', 'Large payment',        '₹22,000 to MakeMyTrip',            'transactions', false, now() - interval '28 days'),
('00000000-0000-0000-0000-000000000001', 'New offer',            '5% cashback on UPI payments',      'none',         false, now() - interval '3 days'),
('00000000-0000-0000-0000-000000000001', 'Goal progress',        'Retirement 2055 is 24% funded',    'wealth',       false, now() - interval '5 days');

-- ============================================================
-- 5. Persona 2 — Shalini Bajpai (small business owner, 38)
-- ============================================================

-- 5a. profile
insert into profiles (id, full_name, display_name, date_of_birth, email, phone, primary_upi_id, pan_masked, aadhaar_masked, kyc_status, theme, lock_timer_sec)
values (
    '00000000-0000-0000-0000-000000000002',
    'Shalini Bajpai', 'Shalini',
    '1987-03-22',
    'shalini.test@finvault.app', '+919900000002',
    'shalini@okicici',
    'BJPSB****7K', 'XXXX-XXXX-4421',
    'full', 'light', 120
);

insert into notification_preferences (user_id, transaction_alerts, promotional_offers, security_alerts, bill_reminders)
values ('00000000-0000-0000-0000-000000000002', true, false, true, true)
on conflict (user_id) do nothing;

insert into payment_preferences (user_id, default_upi_id, per_transaction_limit_minor, daily_limit_minor, large_amount_otp_threshold_minor)
values ('00000000-0000-0000-0000-000000000002', 'shalini@okicici', 20000000, 50000000, 2500000)
on conflict (user_id) do nothing;

-- 5b. addresses
insert into addresses (user_id, label, line1, line2, city, state, pincode, country, is_primary) values
('00000000-0000-0000-0000-000000000002', 'Home',     '204 Mahalakshmi Heights', 'Plot 19',       'Pune', 'MH', '411001', 'IN', true),
('00000000-0000-0000-0000-000000000002', 'Shop',     'Bajpai Textiles, Laxmi Rd', 'Shop 12',     'Pune', 'MH', '411030', 'IN', false);

-- 5c. accounts (5) — current/GST/savings/FD/investment
insert into accounts (id, user_id, kind, display_name, account_number_suffix, balance_minor, currency, is_primary) values
('a2000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'checking',   'ICICI Current — Biz',    '7741',  82500000, 'INR', true),
('a2000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000002', 'checking',   'HDFC GST Collection',    '2298',  18400000, 'INR', false),
('a2000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000002', 'savings',    'SBI Personal',           '5563',  31200000, 'INR', false),
('a2000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000002', 'savings',    'Axis FD Linked',         '9912',  41800000, 'INR', false),
('a2000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000002', 'investment', 'Groww Demat',            '3320',   8500000, 'INR', false);
-- total ≈ ₹18.24L

-- 5d. balance_history — 90 daily snapshots, primary current account
insert into balance_history (user_id, account_id, as_of_date, balance_minor, currency)
select
    '00000000-0000-0000-0000-000000000002',
    'a2000000-0000-0000-0000-000000000001',
    (current_date - g)::date,
    (82500000 + ((random() - 0.5) * 10000000)::bigint),
    'INR'
from generate_series(0, 89) as g
on conflict (account_id, as_of_date) do nothing;

-- 5e. transactions — 30 entries, biz-flavoured (GST out, vendor pay, customer credits, salary out)
insert into transactions (user_id, account_id, ts, merchant, memo, amount_minor, direction, category) values
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Customer: Sharma & Co', 'Invoice INV-2210',   8500000,  'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Vendor: Reliable Cotton', 'Stock purchase',  6500000,  'debit',  'inventory'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '2 days', 'Customer: Patel Saree',  'INV-2208',         12500000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '3 days', 'Vendor: Gupta Silk',     'Bulk silk',         9200000, 'debit',  'inventory'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000002', now() - interval '4 days', 'GSTN',                   'GST Sep 18% slab',  4200000, 'debit',  'tax'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '5 days', 'Salary: Ramesh',         'Tailor wages',      3500000, 'debit',  'payroll'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '5 days', 'Salary: Anita',          'Counter staff',     2800000, 'debit',  'payroll'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '6 days', 'Customer: Walk-in UPI',  '',                   320000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '7 days', 'Shop Rent: Laxmi Rd',    'Monthly',           7500000, 'debit',  'rent'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '8 days', 'MSEDCL',                 'Shop electricity',  280000, 'debit',  'utilities'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000003', now() - interval '9 days', 'BigBasket',              'Home groceries',    340000, 'debit',  'groceries'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '10 days','Customer: Kulkarni Bros','INV-2204',          6800000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '12 days','Vendor: Surat Textiles', 'Wholesale',        15500000, 'debit',  'inventory'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000002', now() - interval '14 days','GSTN',                   'TDS deposit',       1850000, 'debit',  'tax'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '15 days','Zomato',                 'Lunch (client)',     85000, 'debit',  'dining'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '17 days','Customer: Deshmukh',     'INV-2199',          4500000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000003', now() - interval '20 days','HDFC Personal Loan',     'EMI',               4200000, 'debit',  'emi'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '22 days','Vendor: Logistic Express','Shipping Sep',     520000, 'debit',  'logistics'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '24 days','Customer: Mehta Family', 'INV-2192',          3200000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '26 days','Indian Oil',             'Delivery fuel',     145000, 'debit',  'transport'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000005', now() - interval '28 days','Groww',                  'Stock buy: ITC',    250000, 'debit',  'investment'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '30 days','Customer: Joshi',        'INV-2185',         11200000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000002', now() - interval '32 days','GSTN',                   'GST Aug 18% slab',  4800000, 'debit',  'tax'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '34 days','Vendor: Kanchipuram Co', 'Festive stock',    18500000, 'debit',  'inventory'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '36 days','Shop Rent: Laxmi Rd',    'Aug',              7500000, 'debit',  'rent'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '40 days','Customer: Walk-in UPI',  '',                  680000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000003', now() - interval '45 days','LIC Premium',            'Annual',           1800000, 'debit',  'insurance'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '50 days','Customer: Patel Saree',  'INV-2160',         15800000, 'credit', 'business_income'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000004', now() - interval '55 days','Axis Bank',              'FD interest',       420000, 'credit', 'interest'),
('00000000-0000-0000-0000-000000000002', 'a2000000-0000-0000-0000-000000000001', now() - interval '58 days','Vendor: Karol Bagh Co',  'Lehengas',         12800000, 'debit',  'inventory');

-- 5f. cards (2 business)
insert into cards (id, user_id, issuer, product_name, last_four, expiry_month, expiry_year, network, gradient_hint, outstanding_minor, available_credit_minor, credit_limit_minor, minimum_due_minor, total_due_minor, due_date, reward_points)
values
('c2000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'ICICI Bank', 'Business Advantage Black', '6612', 8, 2029, 'visa',       'cobalt',  18500000, 81500000, 100000000, 1850000, 18500000, current_date + interval '14 days', 42100),
('c2000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000002', 'HDFC Bank',  'Business Regalia',         '4408', 2, 2028, 'mastercard', 'teal',     6200000, 43800000,  50000000,  620000,  6200000, current_date + interval '22 days', 18900);

-- 5g. holdings — FD-heavy + some MF + stocks
insert into holdings (id, user_id, asset_class, symbol, name, quantity, quantity_unit, average_buy_price_minor, current_price_minor, current_value_minor, invested_value_minor, day_delta_minor, day_delta_percent) values
('b2000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'fixed_deposit', 'AXIS-FD-2027',  'Axis Bank FD 7.1% 2027',         1,    'INR', 40000000, 41800000, 41800000, 40000000,   8200,  0.0200),
('b2000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000002', 'fixed_deposit', 'SBI-FD-2026',   'SBI FD 6.8% 2026',                1,    'INR', 25000000, 25950000, 25950000, 25000000,   3800,  0.0150),
('b2000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000002', 'mutual_fund',   'MIRAESL',       'Mirae Asset Large Cap',         620.0, 'units', 7800,    9120,  5654400,  4836000,  12100,  0.2200),
('b2000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000002', 'stocks',        'ITC',           'ITC Limited',                   180,   'shares', 42000,  47800,  8604000,  7560000,  18000,  0.2200),
('b2000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000002', 'gold',          'SGB-2028',      'Sovereign Gold Bond 2028',       25,   'grams', 590000, 712000, 17800000, 14750000,  42500,  0.2400);

-- 5h. sips (1 small — biz owner reinvests profits, not heavy SIP user)
insert into sips (id, user_id, fund_name, monthly_amount_minor, status, start_date, next_installment_date, total_installments, completed_installments, linked_holding_id)
values
('52000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'Mirae Asset Large Cap', 1000000, 'active', current_date - interval '14 months', current_date + interval '5 days', 60, 14, 'b2000000-0000-0000-0000-000000000003');

-- 5i. financial_goals (2)
insert into financial_goals (id, user_id, icon, name, target_amount_minor, current_amount_minor, target_date, monthly_contribution_minor) values
('92000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'building.2.fill',    'Second Shop Branch',  4000000000, 1450000000, current_date + interval '3 years',  10000000),
('92000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000002', 'graduationcap.fill', 'Daughter Education',  2500000000,  680000000, current_date + interval '7 years',   5000000);

insert into financial_goal_holdings (goal_id, holding_id) values
('92000000-0000-0000-0000-000000000001', 'b2000000-0000-0000-0000-000000000001'),
('92000000-0000-0000-0000-000000000001', 'b2000000-0000-0000-0000-000000000002'),
('92000000-0000-0000-0000-000000000002', 'b2000000-0000-0000-0000-000000000003'),
('92000000-0000-0000-0000-000000000002', 'b2000000-0000-0000-0000-000000000005');

-- 5j. beneficiaries (4 — vendors + staff)
insert into beneficiaries (user_id, display_name, vpa, bank_name, account_number_suffix, ifsc, is_favourite) values
('00000000-0000-0000-0000-000000000002', 'Vendor: Surat Textiles', null,                 'HDFC Bank', '4421', 'HDFC0001234', true),
('00000000-0000-0000-0000-000000000002', 'Ramesh (Tailor)',        'ramesh@okhdfcbank',  null,        null,   null,         true),
('00000000-0000-0000-0000-000000000002', 'Anita (Counter)',        'anita.k@okaxis',     null,        null,   null,         false),
('00000000-0000-0000-0000-000000000002', 'CA Mr. Phadke',          'phadke.ca@okicici',  null,        null,   null,         false);

-- 5k. saved_bills (2 — shop electricity + GST advisory broadband)
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000002', id, name, 'Shop Power', 'PUN-MS-77821', current_date + interval '6 days', 280000
  from billers where lower(name) = 'tata power';
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000002', id, name, 'Shop Internet', 'ACT-PUN-99021', current_date + interval '11 days', 149900
  from billers where lower(name) = 'act fibernet';

-- 5l. mandates (4 — GST, payroll, rent, vendor)
insert into mandates (user_id, biller_name, biller_icon, max_amount_minor, frequency, start_date, status) values
('00000000-0000-0000-0000-000000000002', 'GSTN — Monthly Filing', 'doc.text.fill',     6000000,  'monthly',   current_date - interval '24 months', 'active'),
('00000000-0000-0000-0000-000000000002', 'Shop Rent (Laxmi Rd)',  'building.fill',     7500000,  'monthly',   current_date - interval '18 months', 'active'),
('00000000-0000-0000-0000-000000000002', 'Vendor: Surat Textiles','shippingbox.fill', 20000000,  'monthly',   current_date - interval '12 months', 'active'),
('00000000-0000-0000-0000-000000000002', 'LIC Annual Premium',    'shield.lefthalf.filled', 2000000, 'annually', current_date - interval '6 months',  'active');

-- 5m. notifications
insert into notifications (user_id, title, body, deeplink, is_read, ts) values
('00000000-0000-0000-0000-000000000002', 'Invoice paid',        '₹85,000 received from Sharma & Co',     'transactions', true,  now() - interval '1 day'),
('00000000-0000-0000-0000-000000000002', 'GST mandate executed','₹42,000 debited to GSTN',              'transactions', true,  now() - interval '4 days'),
('00000000-0000-0000-0000-000000000002', 'Vendor payment due',  'Surat Textiles mandate in 3 days',     'accounts',     false, now() - interval '2 hours'),
('00000000-0000-0000-0000-000000000002', 'Card statement',      'ICICI Business Black ₹1,85,000 due',   'transactions', false, now() - interval '6 days'),
('00000000-0000-0000-0000-000000000002', 'FD maturity alert',   'Axis FD matures in 60 days',           'wealth',       false, now() - interval '8 days'),
('00000000-0000-0000-0000-000000000002', 'New offer',           'Zero-fee SIP this month',              'wealth',       false, now() - interval '5 days');

-- ============================================================
-- 6. Persona 3 — Ashish Girolkar (student, 22, sparse / entry-state)
-- ============================================================

-- 6a. profile
insert into profiles (id, full_name, display_name, date_of_birth, email, phone, primary_upi_id, pan_masked, aadhaar_masked, kyc_status, theme, lock_timer_sec)
values (
    '00000000-0000-0000-0000-000000000003',
    'Ashish Girolkar', 'Ashish',
    '2003-11-08',
    'ashish.test@finvault.app', '+919900000003',
    'ashish@oksbi',
    'GIRPA****3K', 'XXXX-XXXX-8842',
    'minimum', 'system', 30
);

insert into notification_preferences (user_id, transaction_alerts, promotional_offers, security_alerts, bill_reminders)
values ('00000000-0000-0000-0000-000000000003', true, true, true, false)
on conflict (user_id) do nothing;

insert into payment_preferences (user_id, default_upi_id, per_transaction_limit_minor, daily_limit_minor, large_amount_otp_threshold_minor)
values ('00000000-0000-0000-0000-000000000003', 'ashish@oksbi', 1000000, 2000000, 500000)
on conflict (user_id) do nothing;

-- 6b. addresses (hostel only)
insert into addresses (user_id, label, line1, line2, city, state, pincode, country, is_primary) values
('00000000-0000-0000-0000-000000000003', 'Hostel', 'BITS Pilani Hyderabad Campus', 'Hostel B-204', 'Hyderabad', 'TG', '500078', 'IN', true);

-- 6c. accounts (1)
insert into accounts (id, user_id, kind, display_name, account_number_suffix, balance_minor, currency, is_primary) values
('a3000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000003', 'savings', 'SBI Student',  '1129',  3500000, 'INR', true);
-- total ≈ ₹35K

-- 6d. balance_history — 30 days only (sparse history matches entry-state UX)
insert into balance_history (user_id, account_id, as_of_date, balance_minor, currency)
select
    '00000000-0000-0000-0000-000000000003',
    'a3000000-0000-0000-0000-000000000001',
    (current_date - g)::date,
    (3500000 + ((random() - 0.5) * 800000)::bigint),
    'INR'
from generate_series(0, 29) as g
on conflict (account_id, as_of_date) do nothing;

-- 6e. transactions — sparse, ~10 entries last 30 days (student spending)
insert into transactions (user_id, account_id, ts, merchant, memo, amount_minor, direction, category) values
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '2 days',  'Swiggy',       'Late-night order', 28000, 'debit',  'dining'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '4 days',  'Amazon',       'Textbooks',       145000, 'debit',  'shopping'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '5 days',  'Father (Dad)', 'Monthly pocket',  800000, 'credit', 'transfer'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '8 days',  'Spotify',      'Student plan',     5900, 'debit',  'subscriptions'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '10 days', 'Uber',         'Cab home',        18000, 'debit',  'transport'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '14 days', 'Zomato',       'Group dinner',    42000, 'debit',  'dining'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '17 days', 'BookMyShow',   'Movie',           60000, 'debit',  'entertainment'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '20 days', 'BITS Mess',    'Mess fees',      350000, 'debit',  'food'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '23 days', 'Mom (UPI)',    'Birthday gift',  200000, 'credit', 'transfer'),
('00000000-0000-0000-0000-000000000003', 'a3000000-0000-0000-0000-000000000001', now() - interval '27 days', 'Apollo',       'Cold meds',       22000, 'debit',  'health');

-- 6f. cards (1 student card)
insert into cards (id, user_id, issuer, product_name, last_four, expiry_month, expiry_year, network, gradient_hint, outstanding_minor, available_credit_minor, credit_limit_minor, minimum_due_minor, total_due_minor, due_date, reward_points)
values
('c3000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000003', 'SBI Card', 'SimplyCLICK Student', '8821', 7, 2027, 'visa', 'graphite', 320000, 1680000, 2000000, 32000, 320000, current_date + interval '18 days', 1240);

-- 6g. holdings — none (entry-state)
-- 6h. sips — none
-- 6i. goals — none

-- 6j. beneficiaries (2 — family)
insert into beneficiaries (user_id, display_name, vpa, bank_name, account_number_suffix, ifsc, is_favourite) values
('00000000-0000-0000-0000-000000000003', 'Dad', 'rajesh.g@okhdfc', null, null, null, true),
('00000000-0000-0000-0000-000000000003', 'Mom', 'sunita@okaxis',  null, null, null, true);

-- 6k. saved_bills — none (mess covers utilities)
-- 6l. mandates — none

-- 6m. notifications (mostly promotional — student profile)
insert into notifications (user_id, title, body, deeplink, is_read, ts) values
('00000000-0000-0000-0000-000000000003', 'Money received',  '₹8,000 from Dad',                  'transactions', true,  now() - interval '5 days'),
('00000000-0000-0000-0000-000000000003', 'Card statement',  'SBI SimplyCLICK ₹3,200 due',       'transactions', false, now() - interval '6 days'),
('00000000-0000-0000-0000-000000000003', 'New offer',       '5% cashback on UPI payments',      'none',         false, now() - interval '3 days'),
('00000000-0000-0000-0000-000000000003', 'Welcome',         'Track spends, save smart',         'none',         true,  now() - interval '20 days');

-- ============================================================
-- 7. Persona 4 — Bhumesh Parate (retired, 64, ₹1.2Cr+ wealth)
-- ============================================================

-- 7a. profile
insert into profiles (id, full_name, display_name, date_of_birth, email, phone, primary_upi_id, pan_masked, aadhaar_masked, kyc_status, theme, lock_timer_sec)
values (
    '00000000-0000-0000-0000-000000000004',
    'Bhumesh Parate', 'Bhumesh',
    '1961-07-19',
    'bhumesh.test@finvault.app', '+919900000004',
    'bhumesh@oksbi',
    'PARAT****9P', 'XXXX-XXXX-2210',
    'full', 'light', 180
);

insert into notification_preferences (user_id, transaction_alerts, promotional_offers, security_alerts, bill_reminders)
values ('00000000-0000-0000-0000-000000000004', true, false, true, true)
on conflict (user_id) do nothing;

insert into payment_preferences (user_id, default_upi_id, per_transaction_limit_minor, daily_limit_minor, large_amount_otp_threshold_minor)
values ('00000000-0000-0000-0000-000000000004', 'bhumesh@oksbi', 5000000, 10000000, 500000)
on conflict (user_id) do nothing;

-- 7b. addresses
insert into addresses (user_id, label, line1, line2, city, state, pincode, country, is_primary) values
('00000000-0000-0000-0000-000000000004', 'Home', 'Plot 47, Civil Lines', 'Bungalow', 'Nagpur', 'MH', '440001', 'IN', true);

-- 7c. accounts (2)
insert into accounts (id, user_id, kind, display_name, account_number_suffix, balance_minor, currency, is_primary) values
('a4000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'savings',    'SBI Pension',     '4421',  68000000, 'INR', true),
('a4000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', 'investment', 'HDFC Sec Demat',  '9981',  42000000, 'INR', false);
-- liquid ≈ ₹11L; holdings carry rest

-- 7d. balance_history — 90 days, pension account
insert into balance_history (user_id, account_id, as_of_date, balance_minor, currency)
select
    '00000000-0000-0000-0000-000000000004',
    'a4000000-0000-0000-0000-000000000001',
    (current_date - g)::date,
    (68000000 + ((random() - 0.5) * 4000000)::bigint),
    'INR'
from generate_series(0, 89) as g
on conflict (account_id, as_of_date) do nothing;

-- 7e. transactions — pension in, dividend/interest credits, lifestyle out
insert into transactions (user_id, account_id, ts, merchant, memo, amount_minor, direction, category) values
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Pension: EPFO',          'Monthly pension',     8500000, 'credit', 'pension'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '2 days', 'Dividend: HDFC AMC',     '',                     180000, 'credit', 'dividend'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '3 days', 'Apollo Hospital',         'Consultation',         320000, 'debit',  'health'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '5 days', 'Big Bazaar',              'Monthly groceries',    580000, 'debit',  'groceries'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '6 days', 'MSEDCL',                  'Electricity',          240000, 'debit',  'utilities'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000002', now() - interval '7 days', 'Dividend: ITC',           '',                     420000, 'credit', 'dividend'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '10 days','Indian Oil',              'Car fuel',             180000, 'debit',  'transport'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '12 days','BSNL',                    'Landline + bband',     128000, 'debit',  'utilities'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '14 days','Star Health',             'Premium',              980000, 'debit',  'insurance'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '16 days','IRCTC',                   'Train booking',        320000, 'debit',  'travel'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000002', now() - interval '18 days','Dividend: Reliance',      '',                     220000, 'credit', 'dividend'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '20 days','Apollo Pharmacy',         'BP/diabetes meds',     220000, 'debit',  'health'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '24 days','Grandkids (UPI)',         'Diwali gift',         1000000, 'debit',  'transfer'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '28 days','Property Tax: NMC',       'Annual',              1850000, 'debit',  'tax'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '31 days','Pension: EPFO',           'Monthly pension',     8500000, 'credit', 'pension'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000002', now() - interval '34 days','SBI MF Redemption',       'Partial redeem',     2500000, 'credit', 'investment'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '38 days','HDFC FD',                 'Interest credit',     680000, 'credit', 'interest'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '45 days','Charity: Akshaya Patra',  'Donation',            500000, 'debit',  'donation'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '52 days','Big Bazaar',              'Monthly groceries',    620000, 'debit',  'groceries'),
('00000000-0000-0000-0000-000000000004', 'a4000000-0000-0000-0000-000000000001', now() - interval '60 days','Tata AIG',                'Car insurance',        780000, 'debit',  'insurance');

-- 7f. cards (1 — minimal use)
insert into cards (id, user_id, issuer, product_name, last_four, expiry_month, expiry_year, network, gradient_hint, outstanding_minor, available_credit_minor, credit_limit_minor, minimum_due_minor, total_due_minor, due_date, reward_points)
values
('c4000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'SBI Card', 'Senior Citizen Prime', '3309', 9, 2027, 'mastercard', 'graphite', 480000, 4520000, 5000000, 48000, 480000, current_date + interval '15 days', 8200);

-- 7g. holdings — heavy MF + gold + EPF + FD (₹1.2Cr+)
insert into holdings (id, user_id, asset_class, symbol, name, quantity, quantity_unit, average_buy_price_minor, current_price_minor, current_value_minor, invested_value_minor, day_delta_minor, day_delta_percent) values
('b4000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'mutual_fund',   'HDFCBAL',   'HDFC Balanced Advantage',     12450.0, 'units',   3200,   4180, 52041000, 39840000,  85400,  0.1600),
('b4000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', 'mutual_fund',   'SBIBLUE',   'SBI Bluechip Fund',            8200.0, 'units',   5400,   6920, 56744000, 44280000,  92100,  0.1620),
('b4000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000004', 'mutual_fund',   'ICICIPRU',  'ICICI Pru Equity & Debt',      5640.0, 'units',   4900,   6180, 34855200, 27636000, -42100, -0.1200),
('b4000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000004', 'gold',          'SGB-2026',  'Sovereign Gold Bond 2026',      120,   'grams', 540000, 712000, 85440000, 64800000, 204000,  0.2400),
('b4000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000004', 'epf',           'EPFO',      'EPF Corpus (retired)',           1,    'INR', 320000000,320000000,320000000,320000000,    0, 0.0000),
('b4000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000004', 'fixed_deposit', 'SBI-FD-2027','SBI Senior FD 7.5% 2027',       1,    'INR', 150000000,156500000,156500000,150000000, 18000, 0.0115),
('b4000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-000000000004', 'stocks',        'ITC',       'ITC Limited',                   850,   'shares', 38000,  47800, 40630000, 32300000,  62500,  0.2000),
('b4000000-0000-0000-0000-000000000008', '00000000-0000-0000-0000-000000000004', 'nps',           'NPS-T1',    'NPS Tier-1 Corpus',              1,    'INR',  92000000, 92000000, 92000000, 92000000,     0,  0.0000);
-- portfolio total ≈ ₹8.39Cr listed value (over target — retired with large corpus is realistic)

-- 7h. sips — NONE (retired, no fresh contributions; dividends/interest only)

-- 7i. financial_goals (2 — legacy + travel)
insert into financial_goals (id, user_id, icon, name, target_amount_minor, current_amount_minor, target_date, monthly_contribution_minor) values
('94000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'heart.fill',         'Grandkids Education Fund', 5000000000, 2200000000, current_date + interval '10 years', 0),
('94000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', 'airplane',           'Europe Trip 2027',          800000000,  280000000, current_date + interval '18 months', 0);

insert into financial_goal_holdings (goal_id, holding_id) values
('94000000-0000-0000-0000-000000000001', 'b4000000-0000-0000-0000-000000000004'),  -- legacy ← gold
('94000000-0000-0000-0000-000000000001', 'b4000000-0000-0000-0000-000000000006'),  -- legacy ← FD
('94000000-0000-0000-0000-000000000002', 'b4000000-0000-0000-0000-000000000001');  -- travel ← HDFC bal

-- 7j. beneficiaries (3 — children + grandkid)
insert into beneficiaries (user_id, display_name, vpa, bank_name, account_number_suffix, ifsc, is_favourite) values
('00000000-0000-0000-0000-000000000004', 'Son: Rohan',     'rohan.p@okhdfc',   null,        null,   null,          true),
('00000000-0000-0000-0000-000000000004', 'Daughter: Priya','priya.p@okicici',  null,        null,   null,          true),
('00000000-0000-0000-0000-000000000004', 'Grandkid: Aarav', null,              'HDFC Bank', '7821', 'HDFC0000456', false);

-- 7k. saved_bills (2)
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000004', id, name, 'Home Power', 'NGP-MS-44021', current_date + interval '4 days', 240000
  from billers where lower(name) = 'tata power';
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000004', id, name, 'LIC Annuity', 'LIC-NGP-88210', current_date + interval '20 days', 980000
  from billers where lower(name) = 'lic india';

-- 7l. mandates (2 — Health insurance + utilities)
insert into mandates (user_id, biller_name, biller_icon, max_amount_minor, frequency, start_date, status) values
('00000000-0000-0000-0000-000000000004', 'Star Health Premium',  'shield.lefthalf.filled',  1000000, 'monthly', current_date - interval '36 months', 'active'),
('00000000-0000-0000-0000-000000000004', 'Tata Power (Home)',    'bolt.fill',                300000, 'monthly', current_date - interval '18 months', 'active');

-- 7m. notifications
insert into notifications (user_id, title, body, deeplink, is_read, ts) values
('00000000-0000-0000-0000-000000000004', 'Pension credited',     '₹85,000 from EPFO',                 'transactions', true,  now() - interval '1 day'),
('00000000-0000-0000-0000-000000000004', 'Dividend received',    '₹1,800 from HDFC AMC',              'transactions', true,  now() - interval '2 days'),
('00000000-0000-0000-0000-000000000004', 'Health premium due',   'Star Health mandate in 3 days',    'accounts',     false, now() - interval '3 hours'),
('00000000-0000-0000-0000-000000000004', 'Goal progress',        'Grandkids Education at 44%',       'wealth',       false, now() - interval '4 days'),
('00000000-0000-0000-0000-000000000004', 'FD maturity alert',    'SBI Senior FD matures in 90 days', 'wealth',       false, now() - interval '7 days'),
('00000000-0000-0000-0000-000000000004', 'Security alert',       'New login from Nagpur device',     'none',         true,  now() - interval '10 days');

-- ============================================================
-- 8. Persona 5 — Swapnil Thawkar (marketing mgr, 36, heavy spender)
-- ============================================================

-- 8a. profile
insert into profiles (id, full_name, display_name, date_of_birth, email, phone, primary_upi_id, pan_masked, aadhaar_masked, kyc_status, theme, lock_timer_sec)
values (
    '00000000-0000-0000-0000-000000000005',
    'Swapnil Thawkar', 'Swapnil',
    '1989-12-04',
    'swapnil.test@finvault.app', '+919900000005',
    'swapnil@okhdfcbank',
    'THWPS****2K', 'XXXX-XXXX-6671',
    'full', 'dark', 60
);

insert into notification_preferences (user_id, transaction_alerts, promotional_offers, security_alerts, bill_reminders)
values ('00000000-0000-0000-0000-000000000005', true, true, true, true)
on conflict (user_id) do nothing;

insert into payment_preferences (user_id, default_upi_id, per_transaction_limit_minor, daily_limit_minor, large_amount_otp_threshold_minor)
values ('00000000-0000-0000-0000-000000000005', 'swapnil@okhdfcbank', 10000000, 20000000, 1500000)
on conflict (user_id) do nothing;

-- 8b. addresses
insert into addresses (user_id, label, line1, line2, city, state, pincode, country, is_primary) values
('00000000-0000-0000-0000-000000000005', 'Home',   '802 Lodha Splendora', 'Tower 4',           'Mumbai', 'MH', '400607', 'IN', true),
('00000000-0000-0000-0000-000000000005', 'Office', 'BKC Block-G',         'Maker Maxity',      'Mumbai', 'MH', '400051', 'IN', false);

-- 8c. accounts (2)
insert into accounts (id, user_id, kind, display_name, account_number_suffix, balance_minor, currency, is_primary) values
('a5000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000005', 'checking', 'HDFC Salary',   '6612',  31200000, 'INR', true),
('a5000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005', 'savings',  'Kotak 811',     '4498',   6800000, 'INR', false);
-- total ≈ ₹3.80L

-- 8d. balance_history — 90 days, salary account
insert into balance_history (user_id, account_id, as_of_date, balance_minor, currency)
select
    '00000000-0000-0000-0000-000000000005',
    'a5000000-0000-0000-0000-000000000001',
    (current_date - g)::date,
    (31200000 + ((random() - 0.5) * 6000000)::bigint),
    'INR'
from generate_series(0, 89) as g
on conflict (account_id, as_of_date) do nothing;

-- 8e. transactions — 35 entries (heavy lifestyle + EMIs + dining); represents thicker churn
insert into transactions (user_id, account_id, ts, merchant, memo, amount_minor, direction, category) values
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Swiggy',              'Late dinner',       62000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '1 day',  'Uber',                'Bandra',            41000,  'debit',  'transport'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '2 days', 'BlueTokai',           'Coffee',            38000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '2 days', 'Zomato',              'Lunch (office)',    34000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '3 days', 'BookMyShow',          'Movie + dinner',   180000,  'debit',  'entertainment'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '4 days', 'Amazon',              'Wireless earbuds', 1200000,  'debit',  'shopping'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '5 days', 'Uber',                'Airport',           95000,  'debit',  'transport'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '5 days', 'IndiGo',              'BLR weekend trip',  850000,  'debit',  'travel'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '6 days', 'Marriott BLR',        'Hotel 2 nights',  1450000,  'debit',  'travel'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '7 days', 'Hertz',               'Self-drive',       480000,  'debit',  'travel'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '8 days', 'Indian Oil',          'Fuel',             300000,  'debit',  'transport'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '9 days', 'Cult Fit',            'Annual membership',2400000,  'debit',  'fitness'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '10 days','BigBasket',           'Groceries',        420000,  'debit',  'groceries'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '10 days','MaxLife Co.',         'Salary Oct',     28500000, 'credit', 'salary'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '11 days','HDFC Home Loan',      'EMI Oct',         8500000,  'debit',  'emi'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '11 days','Bajaj Finserv',       'Bike EMI',        1200000,  'debit',  'emi'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '12 days','Lodha Splendora',     'Maintenance',     1100000,  'debit',  'rent'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '13 days','Netflix',             'Premium',           64900,  'debit',  'subscriptions'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '13 days','Spotify',             'Family plan',      17900,  'debit',  'subscriptions'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '14 days','Apple iCloud',        '200GB',              7500,  'debit',  'subscriptions'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '15 days','Croma',               'iPad Air',        6800000,  'debit',  'shopping'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '17 days','Smaaash',             'Friends night',    420000,  'debit',  'entertainment'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '19 days','Zara',                'Apparel',         480000,  'debit',  'shopping'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '22 days','Foodhall',            'Premium groceries',680000,  'debit',  'groceries'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000002', now() - interval '24 days','Self transfer',       'To savings',     1500000,  'debit',  'transfer'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '26 days','Theobroma',           'Birthday cake',    140000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '30 days','Adani Electricity',   'Bill',             340000,  'debit',  'utilities'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '32 days','Tata Sky',            'DTH',              108000,  'debit',  'utilities'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '36 days','BlueTokai',           'Coffee',            32000,  'debit',  'dining'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '40 days','MaxLife Co.',         'Salary Sep',     28500000, 'credit', 'salary'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '41 days','HDFC Home Loan',      'EMI Sep',         8500000,  'debit',  'emi'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '41 days','Bajaj Finserv',       'Bike EMI',        1200000,  'debit',  'emi'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '48 days','Goa Resort',          'Beach holiday',   3800000,  'debit',  'travel'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '55 days','Cashback: HDFC Card', '',                  68000,  'credit', 'cashback'),
('00000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000001', now() - interval '60 days','Apple Store',         'AirPods Pro',     2700000,  'debit',  'shopping');

-- 8f. cards (3 — heavy spender)
insert into cards (id, user_id, issuer, product_name, last_four, expiry_month, expiry_year, network, gradient_hint, outstanding_minor, available_credit_minor, credit_limit_minor, minimum_due_minor, total_due_minor, due_date, reward_points)
values
('c5000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000005', 'HDFC Bank',    'Infinia',           '2284', 3, 2029, 'visa',       'graphite', 18500000, 31500000, 50000000, 1850000, 18500000, current_date + interval '8 days',  62400),
('c5000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005', 'American Express','Platinum Travel','7798', 6, 2028, 'amex',       'rose',      8200000, 26800000, 35000000,  820000,  8200000, current_date + interval '16 days', 41200),
('c5000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000005', 'Axis Bank',    'Magnus',             '6601', 10,2027, 'mastercard', 'teal',      4400000, 25600000, 30000000,  440000,  4400000, current_date + interval '24 days', 22800);

-- 8g. holdings (light — most savings tied in EMIs)
insert into holdings (id, user_id, asset_class, symbol, name, quantity, quantity_unit, average_buy_price_minor, current_price_minor, current_value_minor, invested_value_minor, day_delta_minor, day_delta_percent) values
('b5000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000005', 'mutual_fund', 'AXISMID',   'Axis Midcap Fund',     680.0, 'units',  6200,  7480,  5086400,  4216000,  18200, 0.3600),
('b5000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005', 'stocks',      'HDFCBANK',  'HDFC Bank',             40,   'shares',152000,164500,  6580000,  6080000, -22000, -0.3300),
('b5000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000005', 'epf',         'EPFO',      'EPF Corpus',            1,    'INR', 28000000,28000000,28000000,28000000,     0,  0.0000);

-- 8h. sips (1)
insert into sips (id, user_id, fund_name, monthly_amount_minor, status, start_date, next_installment_date, total_installments, completed_installments, linked_holding_id)
values
('55000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000005', 'Axis Midcap Fund', 1000000, 'active', current_date - interval '12 months', current_date + interval '10 days', 60, 12, 'b5000000-0000-0000-0000-000000000001');

-- 8i. financial_goals (2)
insert into financial_goals (id, user_id, icon, name, target_amount_minor, current_amount_minor, target_date, monthly_contribution_minor) values
('95000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000005', 'car.fill',  'BMW 3-Series Down Pmt',  1500000000,  240000000, current_date + interval '24 months', 5000000),
('95000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005', 'airplane',  'Europe Trip 2026',        500000000,  120000000, current_date + interval '12 months', 3000000);

insert into financial_goal_holdings (goal_id, holding_id) values
('95000000-0000-0000-0000-000000000001', 'b5000000-0000-0000-0000-000000000002'),
('95000000-0000-0000-0000-000000000002', 'b5000000-0000-0000-0000-000000000001');

-- 8j. beneficiaries (3)
insert into beneficiaries (user_id, display_name, vpa, bank_name, account_number_suffix, ifsc, is_favourite) values
('00000000-0000-0000-0000-000000000005', 'Wife: Neha',     'neha.t@okhdfc',     null,        null,   null,           true),
('00000000-0000-0000-0000-000000000005', 'Cook (Sunita)',  'sunita.k@okpaytm',  null,        null,   null,           false),
('00000000-0000-0000-0000-000000000005', 'Driver (Mahesh)','mahesh@okhdfcbank', null,        null,   null,           false);

-- 8k. saved_bills (2)
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000005', id, name, 'Home Power', 'MUM-AE-66120', current_date + interval '5 days', 340000
  from billers where lower(name) = 'tata power';
insert into saved_bills (user_id, biller_id, biller_name, nickname, consumer_number, due_date, amount_due_minor)
select '00000000-0000-0000-0000-000000000005', id, name, 'Home Internet', 'ACT-MUM-22014', current_date + interval '9 days', 189900
  from billers where lower(name) = 'act fibernet';

-- 8l. mandates (4 — EMIs, rent, fitness)
insert into mandates (user_id, biller_name, biller_icon, max_amount_minor, frequency, start_date, status) values
('00000000-0000-0000-0000-000000000005', 'HDFC Home Loan EMI',  'house.fill',           9000000, 'monthly', current_date - interval '48 months', 'active'),
('00000000-0000-0000-0000-000000000005', 'Bajaj Bike EMI',      'bicycle',              1500000, 'monthly', current_date - interval '18 months', 'active'),
('00000000-0000-0000-0000-000000000005', 'Lodha Maintenance',   'building.2.fill',      1200000, 'monthly', current_date - interval '36 months', 'active'),
('00000000-0000-0000-0000-000000000005', 'Cult Fit Membership', 'figure.run',           2500000, 'annually',current_date - interval '2 months',  'active');

-- 8m. notifications
insert into notifications (user_id, title, body, deeplink, is_read, ts) values
('00000000-0000-0000-0000-000000000005', 'Salary credited',     '₹2,85,000 from MaxLife Co.',         'transactions', true,  now() - interval '10 days'),
('00000000-0000-0000-0000-000000000005', 'EMI executed',         'HDFC Home Loan ₹85,000',            'transactions', true,  now() - interval '11 days'),
('00000000-0000-0000-0000-000000000005', 'Card statement',      'HDFC Infinia ₹1,85,000 due',         'transactions', false, now() - interval '5 days'),
('00000000-0000-0000-0000-000000000005', 'Spending alert',      'Travel up 60% MoM',                  'transactions', false, now() - interval '2 days'),
('00000000-0000-0000-0000-000000000005', 'Large payment',       '₹14,500 to Marriott BLR',            'transactions', false, now() - interval '6 days'),
('00000000-0000-0000-0000-000000000005', 'Reward points',       '62,400 Infinia pts available',       'transactions', false, now() - interval '4 days'),
('00000000-0000-0000-0000-000000000005', 'New offer',           '5% cashback on UPI payments',        'none',         true,  now() - interval '3 days');

commit;

\echo '----------------------------------------------'
\echo 'Seed complete. All 5 personas loaded:'
\echo '  1 Ajay     +919900000001 / ajay.test@finvault.app'
\echo '  2 Shalini  +919900000002 / shalini.test@finvault.app'
\echo '  3 Ashish   +919900000003 / ashish.test@finvault.app'
\echo '  4 Bhumesh  +919900000004 / bhumesh.test@finvault.app'
\echo '  5 Swapnil  +919900000005 / swapnil.test@finvault.app'
\echo 'Password: Password123! | Phone OTP: 123456 (set in dashboard)'
\echo '----------------------------------------------'
