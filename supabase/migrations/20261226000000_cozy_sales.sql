-- Cozy Corner parts go on sale the same way as box series: one row per part in series_sales, read by the app
-- (Shop.swift, SaleSchedule.cozyOpen). A part with no row, or with starts_at empty, is hidden in the app,
-- debug builds included. To start selling a part later, set its starts_at, for example:
--   update public.series_sales set starts_at = now(), updated_at = now() where series_id = 'cozy_rooms';
-- To stop selling a part, set ends_at (what players bought keeps showing). Clearing starts_at hides it everywhere.
insert into public.series_sales (series_id, name, starts_at, ends_at) values
  ('cozy_bed',   'Cozy Corner: beds',      now(), null),
  ('cozy_toy',   'Cozy Corner: toys',      now(), null),
  ('cozy_wall',  'Cozy Corner: wall',      now(), null),
  ('cozy_floor', 'Cozy Corner: floor',     now(), null),
  ('cozy_rooms', 'Cozy Corner: rooms',     null,  null),
  ('cozy_climb', 'Cozy Corner: climbers',  null,  null)
on conflict (series_id) do nothing;
