-- Google Play purchases from the Android app go into the same purchases table.
-- `store` tells them apart; for Play rows transaction_id is the order id ("GPA.…", a renewal
-- adds "..N") and original_transaction_id is the order id without that suffix.
-- Written to be safe to rerun: the live database already had these two columns.
alter table public.purchases
  add column if not exists store text not null default 'app_store',
  add column if not exists purchase_token text;               -- Play only

do $$ begin
  if not exists (select 1 from pg_constraint
                 where conrelid = 'public.purchases'::regclass and conname = 'purchases_store_check') then
    alter table public.purchases
      add constraint purchases_store_check check (store in ('app_store', 'google_play'));
  end if;
end $$;

create index if not exists purchases_token_idx on public.purchases (purchase_token);
