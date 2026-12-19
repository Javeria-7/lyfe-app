/// One food the user can log: either from the shared list or their own.
class Food {
  const Food({
    required this.id,
    required this.name,
    required this.servingName,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.sodiumMg,
    this.servingG,
    this.tag,
    this.isMine = false,
  });

  final String id; // 'egg_boiled' or 'my:12'
  final String name;
  final String servingName; // '1 bowl', '1 pack'
  final double? servingG; // grams in one serving (shared foods only)
  // nutrition for ONE serving
  final double kcal, proteinG, carbsG, fatG, sodiumMg;
  final String? tag; // nourishing | balanced | treat
  final bool isMine;

  static double _n(Object? v) => (v as num?)?.toDouble() ?? 0;

  /// Shared foods store values per 100 g, so we scale to one serving.
  factory Food.fromSharedRow(Map<String, dynamic> r) {
    final g = _n(r['serving_g']);
    final f = g / 100;
    return Food(
      id: r['id'] as String,
      name: r['name'] as String,
      servingName: r['serving_name'] as String,
      servingG: g,
      kcal: _n(r['kcal']) * f,
      proteinG: _n(r['protein_g']) * f,
      carbsG: _n(r['carbs_g']) * f,
      fatG: _n(r['fat_g']) * f,
      sodiumMg: _n(r['sodium_mg']) * f,
      tag: r['tag'] as String?,
    );
  }

  /// "My foods" already store values per serving.
  factory Food.fromMyRow(Map<String, dynamic> r) => Food(
        id: 'my:${r['id']}',
        name: r['name'] as String,
        servingName: r['serving_name'] as String,
        servingG: (r['serving_g'] as num?)?.toDouble(),
        kcal: _n(r['kcal']),
        proteinG: _n(r['protein_g']),
        carbsG: _n(r['carbs_g']),
        fatG: _n(r['fat_g']),
        sodiumMg: _n(r['sodium_mg']),
        tag: r['tag'] as String?,
        isMine: true,
      );

  /// The row saved in `food_logs` for [servings] servings of this food.
  Map<String, dynamic> toLogRow({required double servings, required String meal}) => {
        'food_id': id,
        'name': name,
        'servings': servings,
        'grams': servingG == null ? null : servingG! * servings,
        'meal': meal,
        'kcal': kcal * servings,
        'protein_g': proteinG * servings,
        'carbs_g': carbsG * servings,
        'fat_g': fatG * servings,
        'sodium_mg': sodiumMg * servings,
        'tag': tag,
      };
}

/// Breakfast before 11, lunch before 4 pm, snack before 7 pm, then dinner.
String mealForTime(DateTime t) {
  if (t.hour < 11) return 'breakfast';
  if (t.hour < 16) return 'lunch';
  if (t.hour < 19) return 'snack';
  return 'dinner';
}
