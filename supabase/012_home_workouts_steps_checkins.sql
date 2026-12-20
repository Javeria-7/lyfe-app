-- Lyfe step 12: home workouts, steps, daily check-in (sleep, mood, energy, stress)
-- and a personal calorie target from your real maintenance.
-- Paste ALL of this into SQL Editor -> Run. Safe to run twice.

-- 1. Workouts: where (gym / home / outside) and more kinds
alter table public.workout_logs add column if not exists place text
  check (place is null or place in ('gym', 'home', 'outdoor'));
alter table public.workout_logs drop constraint if exists workout_logs_kind_check;
alter table public.workout_logs add constraint workout_logs_kind_check check (kind in (
  'push', 'pull', 'legs', 'upper', 'full_body', 'glutes', 'core', 'hiit', 'cardio',
  'walk', 'yoga', 'pilates', 'stretch', 'dance', 'sports', 'rest'));

-- 2. One row per person per day: steps + how they slept and felt
create table if not exists public.daily_checkins (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  day         date not null,
  steps       int     check (steps is null or (steps >= 0 and steps <= 100000)),
  sleep_hours numeric check (sleep_hours is null or (sleep_hours >= 0 and sleep_hours <= 24)),
  mood        text    check (mood is null or mood in ('great', 'good', 'okay', 'low', 'awful')),
  energy      int     check (energy is null or energy between 1 and 5),
  stress      int     check (stress is null or stress between 1 and 5),
  updated_at  timestamptz not null default now(),
  unique (user_id, day)
);
alter table public.daily_checkins enable row level security;
drop policy if exists "daily_checkins: read own"   on public.daily_checkins;
drop policy if exists "daily_checkins: insert own" on public.daily_checkins;
drop policy if exists "daily_checkins: update own" on public.daily_checkins;
drop policy if exists "daily_checkins: delete own" on public.daily_checkins;
create policy "daily_checkins: read own"   on public.daily_checkins for select to authenticated using ((select auth.uid()) = user_id);
create policy "daily_checkins: insert own" on public.daily_checkins for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "daily_checkins: update own" on public.daily_checkins for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "daily_checkins: delete own" on public.daily_checkins for delete to authenticated using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.daily_checkins to authenticated;

-- 3. Each person's own step goal
alter table public.profiles add column if not exists steps_goal int not null default 7000
  check (steps_goal between 1000 and 50000);

-- 4. Personal calorie target (chosen on the "my maintenance" screen). Empty = formula.
alter table public.profiles add column if not exists calorie_target int
  check (calorie_target is null or calorie_target between 1000 and 6000);
