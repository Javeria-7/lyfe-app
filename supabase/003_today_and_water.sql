-- Lyfe build step 3: Today dashboard + water tracking.
-- Paste ALL of this into Supabase -> SQL Editor -> New query -> Run.

-- 1. Each food log keeps its own nutrition numbers (so Today can add them up)
alter table public.food_logs
  add column if not exists name      text,
  add column if not exists kcal      numeric,
  add column if not exists protein_g numeric,
  add column if not exists carbs_g   numeric,
  add column if not exists fat_g     numeric,
  add column if not exists sodium_mg numeric;

-- 2. Water logs (one row per glass/bottle)
create table if not exists public.water_logs (
  id        bigint generated always as identity primary key,
  user_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  ml        int  not null check (ml > 0 and ml <= 2000),
  logged_at timestamptz not null default now()
);
create index if not exists water_logs_user_time on public.water_logs (user_id, logged_at);

-- 3. Privacy: each user sees only their own water logs
alter table public.water_logs enable row level security;
create policy "water_logs: read own"   on public.water_logs for select to authenticated using ((select auth.uid()) = user_id);
create policy "water_logs: insert own" on public.water_logs for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "water_logs: delete own" on public.water_logs for delete to authenticated using ((select auth.uid()) = user_id);

-- 4. Permission for logged-in users (needed on this Supabase project)
grant select, insert, delete on public.water_logs to authenticated;
