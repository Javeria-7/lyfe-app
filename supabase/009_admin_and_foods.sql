-- Lyfe step 9: owner panel (admin), feedback, announcements, Pakistani foods.
-- Paste ALL of this into SQL Editor -> Run.

-- 1. Who is an admin (only you). Users can only check their OWN row.
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "admins: see self" on public.admins;
create policy "admins: see self" on public.admins for select to authenticated using ((select auth.uid()) = user_id);
grant select on public.admins to authenticated;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.admins where user_id = (select auth.uid()));
$$;
grant execute on function public.is_admin() to authenticated;

-- 2. Admin can add / edit / delete shared foods
drop policy if exists "foods: admin insert" on public.foods;
drop policy if exists "foods: admin update" on public.foods;
drop policy if exists "foods: admin delete" on public.foods;
create policy "foods: admin insert" on public.foods for insert to authenticated with check (public.is_admin());
create policy "foods: admin update" on public.foods for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "foods: admin delete" on public.foods for delete to authenticated using (public.is_admin());
grant insert, update, delete on public.foods to authenticated;

-- 3. Feedback: users send, only admin reads
create table if not exists public.feedback (
  id         bigint generated always as identity primary key,
  user_id    uuid default auth.uid() references auth.users(id) on delete set null,
  message    text not null check (char_length(message) between 1 and 2000),
  status     text not null default 'new' check (status in ('new', 'done')),
  created_at timestamptz not null default now()
);
alter table public.feedback enable row level security;
drop policy if exists "feedback: user sends" on public.feedback;
drop policy if exists "feedback: admin reads" on public.feedback;
drop policy if exists "feedback: admin updates" on public.feedback;
drop policy if exists "feedback: admin deletes" on public.feedback;
create policy "feedback: user sends"    on public.feedback for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "feedback: admin reads"   on public.feedback for select to authenticated using (public.is_admin());
create policy "feedback: admin updates" on public.feedback for update to authenticated using (public.is_admin());
create policy "feedback: admin deletes" on public.feedback for delete to authenticated using (public.is_admin());
grant select, insert, update, delete on public.feedback to authenticated;

-- 4. App switches (everyone reads, only admin changes)
create table if not exists public.app_settings (
  key   text primary key,
  value text not null default ''
);
alter table public.app_settings enable row level security;
drop policy if exists "app_settings: everyone reads" on public.app_settings;
drop policy if exists "app_settings: admin writes" on public.app_settings;
create policy "app_settings: everyone reads" on public.app_settings for select to authenticated using (true);
create policy "app_settings: admin writes"   on public.app_settings for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant select, insert, update on public.app_settings to authenticated;
insert into public.app_settings (key, value) values ('announcement', '') on conflict (key) do nothing;

-- 5. Numbers for the owner panel (counts only, never anyone's private data)
create or replace function public.admin_stats() returns json
language plpgsql stable security definer set search_path = '' as $$
declare today_start timestamptz := date_trunc('day', now() at time zone 'Asia/Karachi') at time zone 'Asia/Karachi';
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return json_build_object(
    'users',          (select count(*) from auth.users),
    'new_7d',         (select count(*) from auth.users where created_at > now() - interval '7 days'),
    'onboarded',      (select count(*) from public.profiles where onboarded_at is not null),
    'active_today',   (select count(distinct user_id) from public.food_logs where eaten_at >= today_start),
    'active_7d',      (select count(distinct user_id) from public.food_logs where eaten_at > now() - interval '7 days'),
    'logs_today',     (select count(*) from public.food_logs where eaten_at >= today_start),
    'feedback_new',   (select count(*) from public.feedback where status = 'new'),
    'foods',          (select count(*) from public.foods)
  );
end $$;
grant execute on function public.admin_stats() to authenticated;

-- 6. Make YOU the admin. Change the email if you log in to Lyfe with a different one.
insert into public.admins (user_id)
select id from auth.users where email = 'javeria.rjp@gmail.com'
on conflict do nothing;

-- 7. Common Pakistani foods. Values per 100 g are ESTIMATES for home-style/typical
--    recipes and must be checked against a trusted source before launch.
insert into public.foods (id, name, name_urdu, serving_name, serving_g, kcal, protein_g, carbs_g, fat_g, sodium_mg, tag, source) values
  ('roti',            'Roti / chapati',            'روٹی',        '1 roti',          40,  280, 9.6, 50,  4.5, 300, 'balanced',   'ESTIMATE - verify'),
  ('naan',            'Naan',                      'نان',         '1 naan',          90,  290, 9.0, 50,  5.7, 465, 'balanced',   'ESTIMATE - verify'),
  ('paratha',         'Paratha (plain)',           'پراٹھا',      '1 paratha',       80,  326, 6.4, 45,  13,  400, 'treat',      'ESTIMATE - verify'),
  ('aloo_paratha',    'Aloo paratha',              'آلو پراٹھا',  '1 paratha',       120, 260, 5.0, 35,  11,  350, 'treat',      'ESTIMATE - verify'),
  ('bread_white',     'Bread (white slice)',       'ڈبل روٹی',    '1 slice',         28,  265, 9.0, 49,  3.2, 490, 'balanced',   'ESTIMATE - verify'),
  ('daal_tarka',      'Daal (home-style, tarka)',  'دال',         '1 bowl',          200, 120, 6.0, 14,  4.5, 300, 'nourishing', 'ESTIMATE - verify'),
  ('daal_mash',       'Daal mash',                 'دال ماش',     '1 bowl',          200, 130, 7.0, 14,  5.0, 300, 'nourishing', 'ESTIMATE - verify'),
  ('chana_curry',     'Chanay (chickpea curry)',   'چنے',         '1 bowl',          200, 150, 7.0, 18,  5.5, 300, 'nourishing', 'ESTIMATE - verify'),
  ('chickpeas_boiled','Chickpeas (boiled, plain)', 'ابلے چنے',    '1 bowl',          150, 164, 8.9, 27.4,2.6, 7,   'nourishing', 'ESTIMATE - verify'),
  ('aloo_gosht',      'Aloo gosht',                'آلو گوشت',    '1 bowl',          250, 140, 9.0, 7,   8.5, 350, 'balanced',   'ESTIMATE - verify'),
  ('chicken_karahi',  'Chicken karahi',            'چکن کڑاہی',   '1 plate',         250, 190, 16,  4,   12,  400, 'balanced',   'ESTIMATE - verify'),
  ('chicken_biryani', 'Chicken biryani',           'بریانی',      '1 plate',         300, 175, 8.0, 22,  6.0, 350, 'balanced',   'ESTIMATE - verify'),
  ('chicken_pulao',   'Chicken pulao',             'پلاؤ',        '1 plate',         300, 160, 7.0, 22,  5.0, 300, 'balanced',   'ESTIMATE - verify'),
  ('chicken_tikka',   'Chicken tikka',             'چکن تکہ',     '1 piece',         150, 150, 24,  3,   5.0, 500, 'nourishing', 'ESTIMATE - verify'),
  ('seekh_kebab',     'Seekh kebab',               'سیخ کباب',    '1 kebab',         50,  250, 16,  4,   19,  450, 'balanced',   'ESTIMATE - verify'),
  ('shami_kebab',     'Shami kebab',               'شامی کباب',   '1 kebab',         60,  230, 14,  10,  15,  400, 'balanced',   'ESTIMATE - verify'),
  ('haleem',          'Haleem',                    'حلیم',        '1 bowl',          250, 140, 9.0, 13,  6.0, 350, 'balanced',   'ESTIMATE - verify'),
  ('nihari',          'Nihari',                    'نہاری',       '1 bowl',          250, 170, 13,  5,   11,  400, 'treat',      'ESTIMATE - verify'),
  ('mixed_sabzi',     'Mixed sabzi',               'سبزی',        '1 bowl',          150, 90,  2.5, 9,   5.0, 250, 'nourishing', 'ESTIMATE - verify'),
  ('bhindi',          'Bhindi',                    'بھنڈی',       '1 bowl',          150, 110, 2.0, 9,   8.0, 250, 'nourishing', 'ESTIMATE - verify'),
  ('omelette',        'Omelette (2 eggs, desi)',   'آملیٹ',       '1 omelette',      120, 180, 11,  2,   14,  350, 'nourishing', 'ESTIMATE - verify'),
  ('dahi',            'Dahi (plain yogurt)',       'دہی',         '1 cup',           200, 61,  3.5, 4.7, 3.3, 46,  'nourishing', 'ESTIMATE - verify'),
  ('raita',           'Raita',                     'رائتہ',       '1 bowl',          100, 60,  3.0, 5,   3.0, 150, 'nourishing', 'ESTIMATE - verify'),
  ('lassi_sweet',     'Lassi (sweet)',             'میٹھی لسی',   '1 glass',         250, 90,  3.0, 14,  2.5, 50,  'balanced',   'ESTIMATE - verify'),
  ('lassi_salty',     'Lassi (salty)',             'نمکین لسی',   '1 glass',         250, 45,  3.0, 4,   2.0, 250, 'nourishing', 'ESTIMATE - verify'),
  ('chai',            'Chai (doodh patti, sugar)', 'چائے',        '1 cup',           150, 60,  1.8, 9,   2.0, 25,  'balanced',   'ESTIMATE - verify'),
  ('oats_milk',       'Oats with milk',            'دلیہ',        '1 bowl',          250, 90,  4.0, 13,  2.5, 50,  'nourishing', 'ESTIMATE - verify'),
  ('fruit_chaat',     'Fruit chaat',               'فروٹ چاٹ',    '1 bowl',          200, 70,  0.8, 17,  0.3, 100, 'nourishing', 'ESTIMATE - verify'),
  ('chana_chaat',     'Chana chaat',               'چنا چاٹ',     '1 bowl',          200, 140, 6.0, 21,  3.5, 350, 'nourishing', 'ESTIMATE - verify'),
  ('dahi_bhalla',     'Dahi bhalla',               'دہی بھلے',    '1 plate',         200, 150, 5.0, 22,  5.0, 300, 'balanced',   'ESTIMATE - verify'),
  ('samosa',          'Samosa (aloo)',             'سموسہ',       '1 samosa',        70,  260, 4.5, 28,  15,  420, 'treat',      'ESTIMATE - verify'),
  ('pakora',          'Pakoray',                   'پکوڑے',       '5 pieces',        80,  300, 8.0, 25,  18,  450, 'treat',      'ESTIMATE - verify'),
  ('jalebi',          'Jalebi',                    'جلیبی',       '2 pieces',        50,  375, 2.0, 58,  15,  20,  'treat',      'ESTIMATE - verify'),
  ('gulab_jamun',     'Gulab jamun',               'گلاب جامن',   '1 piece',         40,  320, 5.0, 50,  12,  60,  'treat',      'ESTIMATE - verify'),
  ('suji_halwa',      'Suji halwa',                'حلوہ',        '1 serving',       100, 350, 4.0, 50,  15,  50,  'treat',      'ESTIMATE - verify'),
  ('dates',           'Dates (khajoor)',           'کھجور',       '3 dates',         24,  280, 2.5, 75,  0.4, 2,   'nourishing', 'ESTIMATE - verify'),
  ('rooh_afza',       'Rooh Afza drink',           'روح افزا',    '1 glass',         250, 40,  0,   10,  0,   5,   'treat',      'ESTIMATE - verify'),
  ('apple',           'Apple',                     'سیب',         '1 medium',        180, 52,  0.3, 14,  0.2, 1,   'nourishing', 'ESTIMATE - verify'),
  ('mango',           'Mango',                     'آم',          '1 cup',           165, 60,  0.8, 15,  0.4, 1,   'nourishing', 'ESTIMATE - verify'),
  ('peanuts',         'Peanuts (roasted)',         'مونگ پھلی',   '1 handful',       30,  585, 24,  21,  50,  6,   'nourishing', 'ESTIMATE - verify'),
  ('zinger_burger',   'Zinger burger',             'زنگر برگر',   '1 burger',        220, 250, 12,  25,  12,  600, 'treat',      'ESTIMATE - verify'),
  ('shawarma',        'Chicken shawarma',          'شوارما',      '1 roll',          250, 220, 11,  20,  10,  500, 'treat',      'ESTIMATE - verify'),
  ('pizza_slice',     'Pizza',                     'پیزا',        '1 slice',         107, 266, 11,  33,  10,  600, 'treat',      'ESTIMATE - verify'),
  ('fries',           'Fries',                     'فرائز',       '1 medium',        117, 312, 3.4, 41,  15,  210, 'treat',      'ESTIMATE - verify'),
  ('cola',            'Cola (regular)',            'کولڈ ڈرنک',   '1 can',           330, 42,  0,   10.6,0,   4,   'treat',      'ESTIMATE - verify')
on conflict (id) do nothing;
