/// "My focus": what someone wants to feel or look better in, and which
/// nutrients, habits and checks matter most for it. Food supports these;
/// it never promises cures, and never changes natural skin colour.
class FocusArea {
  const FocusArea(this.key, this.emoji, this.label, this.nutrients, this.protein, this.habits, this.check);

  final String key;
  final String emoji;
  final String label;
  final List<String> nutrients; // keys from nutrients.dart, most important first
  final bool protein; // protein target matters a lot for this
  final List<String> habits;
  final String check; // when to see a doctor / get tested
}

const focuses = <FocusArea>[
  FocusArea(
    'energy',
    '🩸',
    'energy & pale look',
    ['iron_mg', 'b12_mcg', 'folate_mcg', 'vit_c_mg'],
    false,
    [
      'Have iron foods (daal, chanay, eggs, meat, palak) with lemon or a vitamin C fruit in the same meal.',
      'Keep chai/coffee about 1 hour away from iron-rich meals.',
      'Drink your water: even mild dehydration makes you tired.',
      'Aim for 7–9 hours of sleep.',
    ],
    'Feeling tired or looking pale for weeks can mean low iron or B12 (anaemia), very common in Pakistan, '
        'especially for women with heavy periods. A simple CBC blood test tells for sure. '
        'Please don’t take iron tablets without a test and a doctor’s advice.',
  ),
  FocusArea(
    'skin',
    '✨',
    'clear, glowing skin',
    ['vit_c_mg', 'vit_a_mcg', 'zinc_mg', 'vit_d_mcg'],
    true,
    [
      'Fruit and colourful sabzi daily: vitamin C helps your skin make collagen.',
      'Fewer sugary drinks and sweets: high-sugar diets are linked with more breakouts for some people.',
      'Water through the day, and 7–9 hours of sleep.',
      'Sunscreen every day is the biggest single thing for healthy skin.',
    ],
    'Food supports healthy skin; it doesn’t change your natural skin colour, and every skin tone is beautiful. '
        'For acne that doesn’t settle, sudden dark patches or rashes, see a dermatologist.',
  ),
  FocusArea(
    'hair',
    '💇',
    'strong hair',
    ['iron_mg', 'zinc_mg', 'vit_d_mcg', 'b12_mcg'],
    true,
    [
      'Enough protein every day: hair is made of protein.',
      'Avoid crash diets: fast weight loss is a common cause of hair fall a few months later.',
      'Biotin and hair gummies only help if you are actually low, which is rare.',
    ],
    'Lots of hair fall can come from low iron, low vitamin D, thyroid problems or stress. '
        'A blood test (CBC, ferritin, vitamin D, TSH) finds the cause before you spend on supplements.',
  ),
  FocusArea(
    'muscle',
    '💪',
    'muscles & strength',
    ['magnesium_mg', 'potassium_mg', 'vit_d_mcg', 'calcium_mg'],
    true,
    [
      'Strength training 2–4 times a week (gym or home).',
      'Spread protein over your meals, about 20–40 g each.',
      'Sleep is when muscles recover: 7–9 hours.',
      'Water before and after workouts.',
    ],
    'If you get cramps, unusual weakness or pain that doesn’t go away, check with a doctor.',
  ),
  FocusArea(
    'bones',
    '🦴',
    'strong bones',
    ['calcium_mg', 'vit_d_mcg', 'magnesium_mg', 'potassium_mg'],
    false,
    [
      'Milk, dahi, lassi or paneer daily for calcium.',
      '10–20 minutes of sunlight on arms and face most days helps make vitamin D.',
      'Weight-bearing exercise: walking, stairs, strength training.',
    ],
    'Vitamin D is low in many people in Pakistan. Ask a doctor about a test before taking high-dose drops.',
  ),
];

FocusArea focusByKey(String key) => focuses.firstWhere((f) => f.key == key);

/// Nutrients to show first, in order, without repeats.
List<String> focusNutrients(Iterable<String> keys) {
  final out = <String>[];
  for (final k in keys) {
    for (final n in focusByKey(k).nutrients) {
      if (!out.contains(n)) out.add(n);
    }
  }
  return out;
}
