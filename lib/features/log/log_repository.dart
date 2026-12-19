import 'package:supabase_flutter/supabase_flutter.dart';

import 'food.dart';

class LogRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// My foods first (people log their own snacks most), then shared foods.
  Future<List<Food>> search(String query) async {
    final q = query.trim();
    var shared = _db.from('foods').select();
    var mine = _db.from('my_foods').select();
    if (q.isNotEmpty) {
      shared = shared.ilike('name', '%$q%');
      mine = mine.ilike('name', '%$q%');
    }
    final results = await Future.wait<List<Map<String, dynamic>>>([
      mine.order('created_at', ascending: false).limit(30),
      shared.order('name').limit(50),
    ]);
    return [
      ...results[0].map(Food.fromMyRow),
      ...results[1].map(Food.fromSharedRow),
    ];
  }

  Future<void> log(Food food, {required double servings, required String meal}) =>
      _db.from('food_logs').insert(food.toLogRow(servings: servings, meal: meal));

  Future<void> saveMyFood({
    required String name,
    required String servingName,
    required double kcal,
    double? servingG,
    double? proteinG,
    double? carbsG,
    double? fatG,
    double? sodiumMg,
    String? tag,
    Map<String, double?> extras = const {}, // sugar_g, fiber_g, sat_fat_g, caffeine_mg...
  }) =>
      _db.from('my_foods').insert({
        'name': name,
        'serving_name': servingName,
        'serving_g': servingG,
        'kcal': kcal,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'sodium_mg': sodiumMg,
        'tag': tag,
        for (final e in extras.entries)
          if (e.value != null) e.key: e.value,
      });
}
