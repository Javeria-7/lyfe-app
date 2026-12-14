-- Lyfe build step 5: let "my foods" remember how many grams one serving is,
-- so you can log them in grams too. Paste into SQL Editor -> Run.
alter table public.my_foods add column if not exists serving_g numeric check (serving_g is null or serving_g > 0);
