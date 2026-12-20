-- Lyfe step 14: Lahori / Pakistani foods, Roman Urdu search words, labels with
-- pieces & packs, and "my daily" products. Paste ALL into SQL Editor -> Run. Safe to run twice.

-- 1. Extra search words (Roman Urdu / other spellings)
alter table public.foods add column if not exists aliases text;

-- 2. My foods: pieces and packs from the label, barcode, and "I eat this daily"
alter table public.my_foods add column if not exists pieces_per_serving numeric
  check (pieces_per_serving is null or pieces_per_serving > 0);
alter table public.my_foods add column if not exists servings_per_pack numeric
  check (servings_per_pack is null or servings_per_pack > 0);
alter table public.my_foods add column if not exists barcode text;
alter table public.my_foods add column if not exists is_daily boolean not null default false;

-- 3. More Pakistani / Lahori foods (per 100 g). ESTIMATES for typical recipes: verify before launch.
insert into public.foods (id, name, name_urdu, serving_name, serving_g, kcal, protein_g, carbs_g, fat_g, sodium_mg, tag, source,
  sugar_g, fiber_g, sat_fat_g, iron_mg, calcium_mg, vit_c_mg, potassium_mg, magnesium_mg, zinc_mg, vit_a_mcg, vit_d_mcg, b12_mcg, folate_mcg, caffeine_mg, aliases) values
  ('puri', 'Puri', 'پوری', '1 puri', 35, 340, 6, 40, 17, 300, 'treat', 'ESTIMATE - verify', 1, 2, 3, 2, 20, 0, 100, 20, 0.6, 0, 0, 0, 30, 0, 'poori'),
  ('lahori_cholay', 'Lahori cholay (halwa puri wale)', 'لاہوری چنے', '1 bowl', 200, 170, 7, 18, 8, 380, 'balanced', 'ESTIMATE - verify', 3, 5, 1.5, 2.3, 45, 4, 250, 35, 1.2, 20, 0, 0, 100, 0, 'cholay, chanay, chole, halwa puri chana'),
  ('siri_paye', 'Siri paye', 'سری پائے', '1 bowl', 300, 120, 9, 3, 8, 350, 'treat', 'ESTIMATE - verify', 0.5, 0.3, 3.5, 1, 30, 1, 120, 10, 1.5, 10, 0, 1.0, 5, 0, 'paye, paaye, siri paya, trotters'),
  ('mutton_karahi', 'Mutton karahi', 'مٹن کڑاہی', '1 plate', 250, 220, 15, 4, 16, 420, 'balanced', 'ESTIMATE - verify', 2, 1, 6, 2, 25, 8, 300, 22, 3.5, 30, 0.1, 1.8, 12, 0, 'gosht karahi, lamb karahi'),
  ('beef_pulao', 'Beef / mutton pulao', 'پلاؤ', '1 plate', 300, 180, 8, 22, 7, 320, 'balanced', 'ESTIMATE - verify', 1, 0.8, 2.5, 1.2, 15, 1, 140, 18, 1.8, 10, 0.1, 0.8, 8, 0, 'yakhni pulao, gosht pulao'),
  ('saag', 'Sarson ka saag', 'سرسوں کا ساگ', '1 bowl', 200, 110, 3.5, 7, 8, 300, 'nourishing', 'ESTIMATE - verify', 2, 4, 3.5, 2, 150, 30, 350, 40, 0.5, 350, 0, 0, 120, 0, 'saag, sag, mustard greens'),
  ('makki_roti', 'Makki ki roti', 'مکئی کی روٹی', '1 roti', 70, 300, 6, 50, 9, 250, 'balanced', 'ESTIMATE - verify', 1, 6, 3, 2, 10, 0, 250, 90, 1.6, 10, 0, 0, 25, 0, 'makai roti, corn roti'),
  ('kulcha', 'Kulcha', 'کلچہ', '1 kulcha', 80, 300, 9, 52, 6, 450, 'balanced', 'ESTIMATE - verify', 3, 2.5, 1.5, 2, 60, 0, 120, 25, 0.8, 0, 0, 0.1, 60, 0, 'kulchay'),
  ('anda_paratha', 'Anda paratha', 'انڈا پراٹھا', '1 paratha', 130, 280, 9, 30, 14, 400, 'treat', 'ESTIMATE - verify', 1.5, 3, 5, 2, 40, 0, 150, 30, 1.2, 80, 0.8, 0.4, 40, 0, 'egg paratha'),
  ('daal_chawal', 'Daal chawal', 'دال چاول', '1 plate', 300, 140, 5, 24, 3, 250, 'balanced', 'ESTIMATE - verify', 1, 2.5, 0.8, 1.4, 15, 1, 150, 25, 0.8, 5, 0, 0, 50, 0, 'dal chawal, dal rice'),
  ('kadhi_pakora', 'Kadhi pakora', 'کڑھی پکوڑا', '1 bowl', 250, 120, 4, 10, 7, 380, 'balanced', 'ESTIMATE - verify', 3, 1.2, 2.5, 0.8, 90, 1, 180, 15, 0.5, 20, 0.1, 0.2, 20, 0, 'karhi, kadhi'),
  ('aloo_keema', 'Aloo keema', 'آلو قیمہ', '1 plate', 250, 160, 10, 8, 10, 400, 'balanced', 'ESTIMATE - verify', 1.5, 1.5, 3.5, 1.6, 20, 8, 350, 25, 2.5, 15, 0.1, 1.2, 15, 0, 'keema, qeema, mince'),
  ('aloo_sabzi', 'Aloo ki sabzi (bhujia)', 'آلو کی سبزی', '1 bowl', 150, 120, 2, 15, 6, 300, 'balanced', 'ESTIMATE - verify', 1, 2, 1, 0.6, 15, 10, 350, 22, 0.3, 10, 0, 0, 15, 0, 'aloo bhujia, potato curry'),
  ('aloo_palak', 'Aloo palak', 'آلو پالک', '1 bowl', 150, 90, 3, 10, 4.5, 280, 'nourishing', 'ESTIMATE - verify', 1.5, 3, 0.8, 1.8, 70, 15, 450, 50, 0.5, 280, 0, 0, 100, 0, 'palak, spinach'),
  ('lobia', 'Lobia curry', 'لوبیا', '1 bowl', 200, 120, 7, 16, 3.5, 300, 'nourishing', 'ESTIMATE - verify', 2, 5.5, 0.8, 2.2, 30, 1, 300, 45, 1.1, 10, 0, 0, 140, 0, 'lobiya, black eyed beans'),
  ('chapli_kabab', 'Chapli kabab', 'چپلی کباب', '1 kabab', 100, 290, 16, 6, 23, 500, 'treat', 'ESTIMATE - verify', 1, 1, 8, 2.4, 25, 5, 280, 22, 4, 20, 0.1, 2.0, 10, 0, 'chapli kebab'),
  ('fried_fish', 'Lahori fried fish', 'لاہوری مچھلی', '1 plate', 150, 230, 18, 9, 14, 450, 'balanced', 'ESTIMATE - verify', 0.5, 0.8, 2.5, 1, 40, 1, 350, 30, 0.6, 20, 3, 1.5, 20, 0, 'machli, fish fry'),
  ('sajji', 'Chicken sajji', 'سجی', '1 quarter', 250, 190, 24, 2, 10, 500, 'nourishing', 'ESTIMATE - verify', 0, 0, 2.8, 1, 15, 1, 250, 25, 1.8, 20, 0.2, 0.3, 8, 0, 'sajji'),
  ('chicken_corn_soup', 'Chicken corn soup', 'چکن کارن سوپ', '1 bowl', 250, 55, 3, 7, 1.5, 400, 'balanced', 'ESTIMATE - verify', 1, 0.4, 0.4, 0.3, 10, 1, 80, 8, 0.3, 10, 0, 0.1, 8, 0, 'soup'),
  ('paratha_roll', 'Chicken paratha roll', 'پراٹھا رول', '1 roll', 220, 250, 11, 25, 12, 500, 'treat', 'ESTIMATE - verify', 2, 1.5, 4, 1.5, 40, 3, 200, 20, 1, 30, 0.1, 0.3, 30, 0, 'roll, chicken roll'),
  ('anda_shami_burger', 'Anda shami burger', 'انڈا شامی برگر', '1 burger', 180, 250, 11, 28, 10, 500, 'treat', 'ESTIMATE - verify', 4, 1.5, 3, 2, 60, 1, 150, 20, 1, 40, 0.5, 0.4, 40, 0, 'shami burger, anday wala burger'),
  ('bun_kabab', 'Bun kabab', 'بن کباب', '1 bun kabab', 150, 260, 9, 32, 11, 480, 'treat', 'ESTIMATE - verify', 5, 2, 3, 2, 50, 2, 150, 20, 0.8, 20, 0.2, 0.3, 40, 0, 'bun kebab'),
  ('gol_gappay', 'Gol gappay', 'گول گپے', '6 pieces', 150, 190, 4, 30, 6, 450, 'treat', 'ESTIMATE - verify', 4, 3, 1, 1.8, 30, 5, 250, 25, 0.6, 10, 0, 0, 30, 0, 'pani puri, golgappay'),
  ('samosa_chaat', 'Samosa chaat', 'سموسہ چاٹ', '1 plate', 250, 200, 6, 25, 9, 450, 'treat', 'ESTIMATE - verify', 5, 4.5, 2, 2, 60, 5, 300, 35, 0.8, 20, 0, 0.1, 60, 0, 'chaat'),
  ('kheer', 'Kheer', 'کھیر', '1 bowl', 150, 150, 4, 22, 5, 60, 'treat', 'ESTIMATE - verify', 15, 0.3, 3, 0.2, 120, 1, 170, 15, 0.5, 40, 0.1, 0.3, 5, 0, 'rice pudding'),
  ('falooda', 'Falooda', 'فالودہ', '1 glass', 300, 140, 3, 24, 4, 50, 'treat', 'ESTIMATE - verify', 18, 0.5, 2.5, 0.3, 100, 1, 140, 12, 0.4, 30, 0.1, 0.3, 5, 0, 'faluda'),
  ('kashmiri_chai', 'Kashmiri chai (pink tea)', 'کشمیری چائے', '1 cup', 200, 90, 2.5, 10, 4.5, 150, 'treat', 'ESTIMATE - verify', 9, 0, 2.8, 0.1, 90, 0, 120, 10, 0.3, 30, 0.1, 0.3, 5, 5, 'pink tea, noon chai, gulabi chai'),
  ('chai_no_sugar', 'Chai without sugar', 'بغیر چینی چائے', '1 cup', 150, 35, 1.8, 3, 1.8, 25, 'nourishing', 'ESTIMATE - verify', 3, 0, 1.2, 0.05, 60, 0, 80, 6, 0.2, 15, 0.05, 0.2, 3, 13, 'tea no sugar, phiki chai, pheeki chai'),
  ('chicken_patty', 'Chicken patty (bakery)', 'چکن پیٹیز', '1 patty', 90, 330, 8, 30, 20, 450, 'treat', 'ESTIMATE - verify', 3, 1, 9, 1.5, 25, 0, 100, 15, 0.6, 40, 0, 0.1, 30, 0, 'patties, pattice'),
  ('cream_roll', 'Cream roll', 'کریم رول', '1 roll', 50, 400, 5, 45, 22, 200, 'treat', 'ESTIMATE - verify', 20, 1, 12, 1.2, 30, 0, 60, 10, 0.4, 60, 0.1, 0.1, 25, 0, 'cream rolls'),
  ('bakery_rusk', 'Rusk (bakery, plain)', 'رس', '2 rusks', 30, 410, 10, 72, 9, 400, 'balanced', 'ESTIMATE - verify', 12, 3, 3, 2.5, 40, 0, 150, 25, 0.8, 0, 0, 0, 40, 0, 'rusk, russ, papay, rusks'),
  ('cake_rusk', 'Cake rusk', 'کیک رس', '1 piece', 25, 430, 7, 65, 16, 250, 'treat', 'ESTIMATE - verify', 25, 1.5, 5, 1.5, 40, 0, 100, 15, 0.5, 50, 0.2, 0.2, 30, 0, 'cake rusks'),
  ('marie_biscuit', 'Marie-type plain biscuit', 'میری بسکٹ', '4 biscuits', 24, 440, 7, 75, 12, 350, 'balanced', 'ESTIMATE - verify', 20, 2.5, 6, 2, 60, 0, 130, 20, 0.6, 0, 0, 0, 30, 0, 'marie, tea biscuit, plain biscuit'),
  ('cream_biscuit', 'Cream sandwich biscuit', 'کریم بسکٹ', '2 biscuits', 24, 480, 5, 70, 20, 300, 'treat', 'ESTIMATE - verify', 35, 1.5, 10, 2, 30, 0, 150, 25, 0.6, 0, 0, 0, 10, 0, 'sandwich biscuit, cream biscuits'),
  ('nankhatai', 'Nankhatai', 'نان خطائی', '1 piece', 20, 520, 6, 60, 28, 150, 'treat', 'ESTIMATE - verify', 25, 1.5, 15, 1, 25, 0, 80, 15, 0.4, 100, 0, 0, 15, 0, 'nan khatai'),
  ('bakarkhani', 'Bakarkhani', 'باقرخانی', '1 piece', 60, 420, 8, 55, 18, 350, 'treat', 'ESTIMATE - verify', 6, 2, 9, 1.5, 30, 0, 100, 20, 0.5, 80, 0, 0, 30, 0, 'bakar khani'),
  ('sponge_cake', 'Plain cake (sponge / tea cake)', 'کیک', '1 slice', 50, 300, 6, 50, 9, 250, 'treat', 'ESTIMATE - verify', 30, 0.8, 3, 1.2, 50, 0, 100, 10, 0.5, 80, 0.5, 0.3, 30, 0, 'cake, tea cake'),
  ('pastry', 'Cream pastry', 'پیسٹری', '1 slice', 80, 360, 4.5, 45, 18, 200, 'treat', 'ESTIMATE - verify', 32, 0.6, 10, 1, 60, 0, 120, 10, 0.4, 150, 0.3, 0.3, 15, 0, 'pastry, chocolate pastry'),
  ('guava', 'Guava (amrood)', 'امرود', '1 medium', 100, 68, 2.6, 14, 1, 2, 'nourishing', 'ESTIMATE - verify', 9, 5.4, 0.3, 0.26, 18, 228, 417, 22, 0.23, 31, 0, 0, 49, 0, 'amrood, amrud'),
  ('kinnow', 'Kinnow / orange', 'کینو', '1 medium', 130, 47, 0.9, 12, 0.1, 0, 'nourishing', 'ESTIMATE - verify', 9.4, 2.4, 0, 0.1, 40, 53, 181, 10, 0.07, 11, 0, 0, 30, 0, 'kinu, orange, malta')
on conflict (id) do nothing;

-- 4. Search words for the foods that were already there
update public.foods f set aliases = v.aliases from (values
  ('roti', 'chapati, phulka, chapatti, rotti'),
  ('naan', 'nan, tandoori naan'),
  ('paratha', 'parontha, prantha'),
  ('egg_boiled', 'anda, anday, egg'),
  ('omelette', 'anda, anday, egg omelette, omlette'),
  ('milk_whole', 'doodh, dudh, milk'),
  ('rice_white_cooked', 'chawal, rice, boiled rice'),
  ('chicken_breast_cooked', 'murgh, chicken breast'),
  ('masoor_dal_cooked', 'daal, dal, masoor'),
  ('daal_tarka', 'daal, dal, tarka daal'),
  ('daal_mash', 'mash ki daal, urad'),
  ('chana_curry', 'chanay, chole, cholay'),
  ('chickpeas_boiled', 'chanay, kabuli chana'),
  ('banana', 'kela'),
  ('apple', 'saib, seb'),
  ('mango', 'aam'),
  ('dahi', 'yogurt, curd, dahi'),
  ('raita', 'raita'),
  ('lassi_sweet', 'lassi, meethi lassi'),
  ('lassi_salty', 'lassi, namkeen lassi'),
  ('chai', 'tea, doodh patti, chaye, chaey'),
  ('oats_milk', 'daliya, oats'),
  ('chicken_biryani', 'biryani, biriyani'),
  ('chicken_pulao', 'pulao, pilau'),
  ('chicken_karahi', 'karahi, kadai'),
  ('chicken_tikka', 'tikka, bbq'),
  ('seekh_kebab', 'seekh kabab, kabab'),
  ('shami_kebab', 'shami kabab, kabab'),
  ('samosa', 'samosay, samose'),
  ('pakora', 'pakoray, pakode'),
  ('dates', 'khajoor, khajur'),
  ('jalebi', 'jalaibi'),
  ('gulab_jamun', 'gulab jaman, mithai'),
  ('suji_halwa', 'halwa'),
  ('haleem', 'daleem'),
  ('nihari', 'nalli nihari'),
  ('mixed_sabzi', 'sabzi, vegetables'),
  ('bhindi', 'okra, bhindi'),
  ('fruit_chaat', 'chaat, fruit chat'),
  ('chana_chaat', 'chaat, chana chat'),
  ('dahi_bhalla', 'dahi baray, dahi bhallay'),
  ('aloo_paratha', 'aloo wala paratha'),
  ('bread_white', 'double roti, bread'),
  ('peanuts', 'moongphali, mungphali'),
  ('rooh_afza', 'sharbat'),
  ('zinger_burger', 'zinger, burger'),
  ('shawarma', 'shwarma'),
  ('pizza_slice', 'pizza'),
  ('fries', 'chips, french fries'),
  ('cola', 'coke, pepsi, cold drink, soft drink'),
  ('aloo_gosht', 'gosht, salan')
) as v(id, aliases)
where f.id = v.id and f.aliases is null;

-- 5. "My focus" (skin, hair, energy, muscle, bones) on the nutrients screen
alter table public.profiles add column if not exists focus_areas jsonb not null default '[]'::jsonb;
