-- Lyfe build step 4: food list, "my foods", and logging food.
-- Paste ALL of this into Supabase -> SQL Editor -> New query -> Run.

-- 1. Shared food list (read-only for users)
create table if not exists public.foods (
  id           text primary key,
  name         text not null,
  name_urdu    text,
  serving_name text not null,
  serving_g    numeric not null,
  -- nutrition per 100 g
  kcal numeric, protein_g numeric, carbs_g numeric, fat_g numeric, sodium_mg numeric,
  tag          text check (tag in ('nourishing', 'balanced', 'treat')),
  source       text not null
);
alter table public.foods enable row level security;
create policy "foods: logged-in users can read" on public.foods for select to authenticated using (true);
grant select on public.foods to authenticated;

-- Starter foods. Values are APPROXIMATE (USDA SR Legacy) and must be verified
-- before launch. The verified Pakistani food list comes in a later step.
insert into public.foods (id, name, name_urdu, serving_name, serving_g, kcal, protein_g, carbs_g, fat_g, sodium_mg, tag, source) values
  ('egg_boiled',            'Egg (boiled)',              'ابلا انڈا',     '1 large egg', 50,  155, 12.6, 1.1,  10.6, 124, 'nourishing', 'APPROX USDA SR Legacy - verify'),
  ('milk_whole',            'Milk (whole cow)',          'دودھ',          '1 glass',     240, 61,  3.2,  4.8,  3.3,  43,  'nourishing', 'APPROX USDA SR Legacy - verify'),
  ('masoor_dal_cooked',     'Masoor dal (plain, boiled)', 'مسور دال',     '1 bowl',      200, 116, 9.0,  20.1, 0.4,  2,   'nourishing', 'APPROX USDA SR Legacy - verify'),
  ('banana',                'Banana',                    'کیلا',          '1 medium',    118, 89,  1.1,  22.8, 0.3,  1,   'nourishing', 'APPROX USDA SR Legacy - verify'),
  ('rice_white_cooked',     'White rice (boiled)',       'ابلے چاول',     '1 plate',     200, 130, 2.7,  28.2, 0.3,  1,   'balanced',   'APPROX USDA SR Legacy - verify'),
  ('chicken_breast_cooked', 'Chicken breast (roasted)',  'مرغی کا سینہ',  '1 piece',     120, 165, 31.0, 0,    3.6,  74,  'nourishing', 'APPROX USDA SR Legacy - verify')
on conflict (id) do nothing;

-- 2. Each user's own saved foods (snacks from labels, homemade dishes...)
create table if not exists public.my_foods (
  id           bigint generated always as identity primary key,
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name         text not null,
  serving_name text not null default '1 serving',
  -- nutrition per ONE serving
  kcal numeric not null, protein_g numeric, carbs_g numeric, fat_g numeric, sodium_mg numeric,
  tag          text check (tag in ('nourishing', 'balanced', 'treat')),
  created_at   timestamptz not null default now()
);
alter table public.my_foods enable row level security;
create policy "my_foods: read own"   on public.my_foods for select to authenticated using ((select auth.uid()) = user_id);
create policy "my_foods: insert own" on public.my_foods for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "my_foods: update own" on public.my_foods for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "my_foods: delete own" on public.my_foods for delete to authenticated using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.my_foods to authenticated;

-- 3. Food logs: allow "my foods" (no grams) and remember how many servings
alter table public.food_logs alter column grams drop not null;
alter table public.food_logs add column if not exists servings numeric;
