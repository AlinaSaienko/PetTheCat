-- When each paid box series is on sale. The app reads this with its publishable key
-- (Shop.swift, SaleSchedule) and caches it, so a series can ship in a build before its sale starts.
--   starts_at empty  → not on sale yet
--   ends_at empty    → on sale with no end
-- Times are absolute (timestamptz): '2027-01-07 09:00+00' starts at 9:00 UTC everywhere.

create table if not exists public.series_sales (
  series_id text primary key,               -- "glow", "cubs" … (Catalog.swift)
  name text not null,
  starts_at timestamptz,
  ends_at timestamptz,
  updated_at timestamptz not null default now(),
  check (ends_at is null or starts_at is null or ends_at > starts_at)
);

alter table public.series_sales enable row level security;
-- anyone (the app) may read the schedule; only the dashboard / service role can change it
drop policy if exists "series_sales are public" on public.series_sales;
create policy "series_sales are public" on public.series_sales for select to anon, authenticated using (true);
revoke all on public.series_sales from anon, authenticated;
grant select on public.series_sales to anon, authenticated;

insert into public.series_sales (series_id, name, starts_at, ends_at) values
  ('glow', 'Glow Fluff', '2026-11-01 00:00+00', null),   -- on sale as soon as the Glow build is out
  ('cubs', 'Wild Cubs', null, null)                       -- set starts_at when Wild Cubs should go on sale
on conflict (series_id) do nothing;
