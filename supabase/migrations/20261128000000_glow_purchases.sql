-- Pocket Purr backend: a record of Glow Fluff purchases (single boxes and the Glow Pass).
-- The app gives boxes on the phone (StoreKit checks Apple's signature); these tables are a
-- server-side ledger filled only by the edge functions, which confirm every transaction with
-- Apple's App Store Server API first.

create table public.players (
  id uuid primary key,                       -- random id the app makes once (appAccountToken)
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create table public.purchases (
  transaction_id text primary key,
  original_transaction_id text not null,
  player_id uuid references public.players (id),
  product_id text not null,
  kind text not null check (kind in ('box', 'pass')),
  quantity int not null default 1,
  purchased_at timestamptz not null,
  expires_at timestamptz,                    -- Glow Pass weeks only
  revoked_at timestamptz,                    -- refunds
  environment text not null,                 -- Sandbox / Production
  storefront text,
  price_milli bigint,                        -- price × 1000 in `currency`
  currency text,
  raw jsonb not null,                        -- the transaction as Apple returned it
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index purchases_player_idx on public.purchases (player_id);
create index purchases_original_idx on public.purchases (original_transaction_id);

create table public.store_notifications (
  notification_uuid text primary key,        -- App Store Server Notifications V2
  notification_type text not null,
  subtype text,
  original_transaction_id text,
  transaction_id text,
  environment text,
  payload jsonb not null,
  received_at timestamptz not null default now()
);

-- Closed to the app's publishable key: no policies, so only the service role
-- (the edge functions) can read or write.
alter table public.players enable row level security;
alter table public.purchases enable row level security;
alter table public.store_notifications enable row level security;
revoke all on public.players, public.purchases, public.store_notifications from anon, authenticated;
