-- Lyfe step 16: body measurements (waist, hips, chest, arm, thigh, neck), stored in cm.
-- Paste ALL of this into SQL Editor -> Run. Safe to run twice.
create table if not exists public.body_measurements (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  measured_on date not null,
  waist_cm    numeric check (waist_cm is null or waist_cm between 10 and 250),
  hip_cm      numeric check (hip_cm   is null or hip_cm   between 10 and 250),
  chest_cm    numeric check (chest_cm is null or chest_cm between 10 and 250),
  arm_cm      numeric check (arm_cm   is null or arm_cm   between 10 and 250),
  thigh_cm    numeric check (thigh_cm is null or thigh_cm between 10 and 250),
  neck_cm     numeric check (neck_cm  is null or neck_cm  between 10 and 250),
  unique (user_id, measured_on)
);
alter table public.body_measurements enable row level security;
drop policy if exists "body_measurements: read own"   on public.body_measurements;
drop policy if exists "body_measurements: insert own" on public.body_measurements;
drop policy if exists "body_measurements: update own" on public.body_measurements;
drop policy if exists "body_measurements: delete own" on public.body_measurements;
create policy "body_measurements: read own"   on public.body_measurements for select to authenticated using ((select auth.uid()) = user_id);
create policy "body_measurements: insert own" on public.body_measurements for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "body_measurements: update own" on public.body_measurements for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "body_measurements: delete own" on public.body_measurements for delete to authenticated using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.body_measurements to authenticated;

alter table public.profiles add column if not exists measure_unit text not null default 'in';
alter table public.profiles drop constraint if exists profiles_measure_unit_check;
alter table public.profiles add constraint profiles_measure_unit_check check (measure_unit in ('in', 'cm'));
