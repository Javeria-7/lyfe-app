-- Lyfe step 15: "my focus" (skin, hair, colour, muscle, lean, bloating, energy) + bloating in check-in.
-- Paste ALL of this into SQL Editor -> Run. Safe to run twice.
alter table public.profiles add column if not exists focus_areas jsonb not null default '[]'::jsonb;
alter table public.daily_checkins add column if not exists bloating int
  check (bloating is null or bloating between 0 and 3);
