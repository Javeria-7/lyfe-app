-- Lyfe build step 2: extra profile fields for onboarding.
-- Paste into Supabase -> SQL Editor -> New query -> Run.
alter table public.profiles
  add column if not exists goal_detail        text,
  add column if not exists role               text,
  add column if not exists eat_place          text,
  add column if not exists food_budget        text,
  add column if not exists wake_time          text,
  add column if not exists sleep_time         text,
  add column if not exists avoid_foods        jsonb   not null default '[]',
  add column if not exists supplements        jsonb   not null default '[]',
  add column if not exists cycle_sync         boolean not null default false,
  add column if not exists ai_improve_opt_in  boolean not null default false,
  add column if not exists onboarded_at       timestamptz;
