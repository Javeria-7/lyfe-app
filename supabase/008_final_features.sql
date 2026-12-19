-- Lyfe build step 8: settings, Ramadan, cycle, insights.
-- Paste ALL of this into SQL Editor -> Run.

-- Settings + Ramadan + cycle on the profile
alter table public.profiles
  add column if not exists hide_numbers boolean not null default false,
  add column if not exists ramadan_mode boolean not null default false,
  add column if not exists suhoor_time  text,
  add column if not exists iftar_time   text,
  add column if not exists cycle_length int check (cycle_length is null or cycle_length between 20 and 45);

-- 80/20 score needs to know if a logged food was a treat
alter table public.food_logs add column if not exists tag text;

-- Period start dates (only for users who turn on cycle syncing)
create table if not exists public.period_starts (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  start_date date not null,
  unique (user_id, start_date)
);
alter table public.period_starts enable row level security;
create policy "period_starts: read own"   on public.period_starts for select to authenticated using ((select auth.uid()) = user_id);
create policy "period_starts: insert own" on public.period_starts for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "period_starts: delete own" on public.period_starts for delete to authenticated using ((select auth.uid()) = user_id);
grant select, insert, delete on public.period_starts to authenticated;
