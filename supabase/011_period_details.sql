-- Lyfe step 11: period start AND end, with the time (morning / night), and flow.
-- Paste ALL of this into SQL Editor -> Run. Safe to run twice.

alter table public.period_starts
  add column if not exists started_at timestamptz,
  add column if not exists ended_at   timestamptz,
  add column if not exists flow       text check (flow is null or flow in ('spotting', 'light', 'medium', 'heavy')),
  add column if not exists note       text check (note is null or char_length(note) <= 300);

-- Old rows only had a date: use noon of that day as the start time.
update public.period_starts
set started_at = (start_date + time '12:00') at time zone 'Asia/Karachi'
where started_at is null;

-- The end can't be before the start.
alter table public.period_starts drop constraint if exists period_end_after_start;
alter table public.period_starts add constraint period_end_after_start
  check (ended_at is null or started_at is null or ended_at >= started_at);

-- Users can now edit (add the end, fix the time) their own periods.
drop policy if exists "period_starts: update own" on public.period_starts;
create policy "period_starts: update own" on public.period_starts for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
grant update on public.period_starts to authenticated;
