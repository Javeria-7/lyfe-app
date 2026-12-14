-- Lyfe build step 6: quick notes ("capture now, log later").
-- Paste ALL of this into SQL Editor -> Run.
create table if not exists public.quick_notes (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  text       text not null check (char_length(text) between 1 and 1000),
  created_at timestamptz not null default now(),
  logged_at  timestamptz            -- null = still waiting to be logged
);
create index if not exists quick_notes_user_time on public.quick_notes (user_id, created_at);

alter table public.quick_notes enable row level security;
create policy "quick_notes: read own"   on public.quick_notes for select to authenticated using ((select auth.uid()) = user_id);
create policy "quick_notes: insert own" on public.quick_notes for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "quick_notes: update own" on public.quick_notes for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "quick_notes: delete own" on public.quick_notes for delete to authenticated using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.quick_notes to authenticated;
