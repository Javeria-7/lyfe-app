import '../nutrients/nutrients.dart';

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
    this.micros = const {},
    this.source = 'lyfe',
    this.piecesPerServing,
    this.servingsPerPack,
    this.isDaily = false,
  });

  final String id; // 'egg_boiled', 'my:12', 'usda:171287' or 'off:8961014...'
  final String name;
  final String servingName; // '1 bowl', '1 pack'
  final double? servingG; // grams in one serving (shared foods only)
  // nutrition for ONE serving
  final double kcal, proteinG, carbsG, fatG, sodiumMg;
  final String? tag; // nourishing | balanced | treat
  final bool isMine;
  // sugar, fiber, iron, calcium... for ONE serving (missing = unknown)
  final Map<String, double> micros;
  // where the numbers come from: lyfe (our list) | mine | usda | off (Open Food Facts)
  final String source;
  final double? piecesPerServing; // e.g. 4 biscuits in one serving
  final double? servingsPerPack; // e.g. 2.5 servings in the pack
  final bool isDaily; // "I eat this often" (shown in usuals)

  /// Short badge for the list.
  String? get sourceBadge => switch (source) {
        'usda' => 'USDA',
        'off' => 'Open Food Facts',
        _ => null,
      };

  /// Food found online: values come per 100 g like the shared list.
  factory Food.fromOnline(Map<String, dynamic> r) {
    final f = Food.fromSharedRow(r);
    return Food(
      id: f.id,
      name: f.name,
      servingName: f.servingName,
      servingG: f.servingG,
      kcal: f.kcal,
      proteinG: f.proteinG,
      carbsG: f.carbsG,
      fatG: f.fatG,
      sodiumMg: f.sodiumMg,
      micros: f.micros,
      source: r['source'] as String? ?? 'usda',
      servingsPerPack: (r['servings_per_pack'] as num?)?.toDouble(),
    );
  }

  static Map<String, double> _micros(Map<String, dynamic> r, double factor) => {
        for (final k in nutrientKeys)
          if (k != 'sodium_mg' && r[k] is num) k: (r[k] as num).toDouble() * factor,
      };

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
      micros: _micros(r, f),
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
        micros: _micros(r, 1),
        source: 'mine',
        piecesPerServing: (r['pieces_per_serving'] as num?)?.toDouble(),
        servingsPerPack: (r['servings_per_pack'] as num?)?.toDouble(),
        isDaily: r['is_daily'] as bool? ?? false,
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
        for (final e in micros.entries) e.key: e.value * servings,
      };
}

/// Breakfast before 11, lunch before 4 pm, snack before 7 pm, then dinner.
String mealForTime(DateTime t) {
  if (t.hour < 11) return 'breakfast';
  if (t.hour < 16) return 'lunch';
  if (t.hour < 19) return 'snack';
  return 'dinner';
}

/// Turns what a label says (pieces, packs, weights) into Lyfe's per-serving
/// numbers: pieces in one serving and servings in the whole pack.
({double? piecesPerServing, double? servingsPerPack}) packInfo({
  double? servingG,
  double? piecesPerServing,
  double? piecesPerPack,
  double? servingsPerPack,
  double? packWeightG,
}) {
  double? spp = servingsPerPack;
  if (spp == null && piecesPerPack != null && piecesPerServing != null && piecesPerServing > 0) {
    spp = piecesPerPack / piecesPerServing;
  }
  if (spp == null && packWeightG != null && servingG != null && servingG > 0) {
    spp = packWeightG / servingG;
  }
  double r(double v) => (v * 100).round() / 100;
  return (
    piecesPerServing: piecesPerServing == null || piecesPerServing <= 0 ? null : r(piecesPerServing),
    servingsPerPack: spp == null || spp <= 0 ? null : r(spp),
  );
}
