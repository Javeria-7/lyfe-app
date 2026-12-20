-- Lyfe step 13: several goals at once + macro style.
-- Paste ALL of this into SQL Editor -> Run. Safe to run twice.
alter table public.profiles add column if not exists goals jsonb not null default '[]'::jsonb;
alter table public.profiles add column if not exists macro_style text not null default 'auto';
alter table public.profiles drop constraint if exists profiles_macro_style_check;
alter table public.profiles add constraint profiles_macro_style_check
  check (macro_style in ('auto', 'balanced', 'high_protein', 'lower_carb', 'performance'));
