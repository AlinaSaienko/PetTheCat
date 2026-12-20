-- Pet Magic (1.3): treat packs are stored as purchases of kind 'treats'.
alter table public.purchases drop constraint if exists purchases_kind_check;
alter table public.purchases
  add constraint purchases_kind_check check (kind in ('box', 'pass', 'treats'));
