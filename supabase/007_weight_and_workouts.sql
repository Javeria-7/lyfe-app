-- Lyfe build step 7: weight check-ins and workouts.
-- Paste ALL of this into SQL Editor -> Run.

create table if not exists public.weight_logs (
  id        bigint generated always as identity primary key,
  user_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kg        numeric not null check (kg > 30 and kg < 300),
  logged_at timestamptz not null default now()
);
create index if not exists weight_logs_user_time on public.weight_logs (user_id, logged_at);

create table if not exists public.workout_logs (
  id           bigint generated always as identity primary key,
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kind         text not null check (kind in ('push','pull','legs','upper','full_body','cardio','sports','rest')),
  duration_min int  check (duration_min is null or (duration_min >= 0 and duration_min <= 600)),
  exercises    jsonb not null default '[]',   -- [{name, sets, reps, kg}]
  logged_at    timestamptz not null default now()
);
create index if not exists workout_logs_user_time on public.workout_logs (user_id, logged_at);

alter table public.weight_logs  enable row level security;
alter table public.workout_logs enable row level security;

create policy "weight_logs: read own"   on public.weight_logs for select to authenticated using ((select auth.uid()) = user_id);
create policy "weight_logs: insert own" on public.weight_logs for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "weight_logs: delete own" on public.weight_logs for delete to authenticated using ((select auth.uid()) = user_id);

create policy "workout_logs: read own"   on public.workout_logs for select to authenticated using ((select auth.uid()) = user_id);
create policy "workout_logs: insert own" on public.workout_logs for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "workout_logs: delete own" on public.workout_logs for delete to authenticated using ((select auth.uid()) = user_id);

grant select, insert, delete on public.weight_logs, public.workout_logs to authenticated;
