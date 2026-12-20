import 'package:supabase_flutter/supabase_flutter.dart';

import 'food.dart';

class LogRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// My foods first (people log their own snacks most), then shared foods.
  /// Searches English names, Urdu names and Roman Urdu words ("anda", "doodh", "chawal").
  Future<List<Food>> search(String query) async {
    // commas and brackets would break the "or" filter, so keep letters, numbers and spaces
    final q = query.trim().replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ').trim();
    var shared = _db.from('foods').select();
    var mine = _db.from('my_foods').select();
    if (q.isNotEmpty) {
      shared = shared.or('name.ilike.%$q%,name_urdu.ilike.%$q%,aliases.ilike.%$q%');
      mine = mine.ilike('name', '%$q%');
    }
    final results = await Future.wait<List<Map<String, dynamic>>>([
      mine.order('is_daily', ascending: false).order('created_at', ascending: false).limit(30),
      shared.order('name').limit(60),
    ]);
    return [
      ...results[0].map(Food.fromMyRow),
      ...results[1].map(Food.fromSharedRow),
    ];
  }

  /// Trusted databases (USDA) when our own list doesn't have it.
  Future<List<Food>> searchOnline(String query) async {
    final res = await _db.functions.invoke('food-search', body: {'query': query});
    final foods = (res.data is Map ? res.data['foods'] : null) as List? ?? const [];
    return [for (final f in foods) Food.fromOnline(Map<String, dynamic>.from(f as Map))];
  }

  /// A packet's barcode -> Open Food Facts (null if they don't have it).
  Future<Food?> lookupBarcode(String barcode) async {
    final res = await _db.functions.invoke('food-search', body: {'barcode': barcode});
    final foods = (res.data is Map ? res.data['foods'] : null) as List? ?? const [];
    return foods.isEmpty ? null : Food.fromOnline(Map<String, dynamic>.from(foods.first as Map));
  }

  /// "Your usuals": daily products you starred + what you logged most in 30 days.
  Future<List<Food>> usuals() async {
    final since = DateTime.now().subtract(const Duration(days: 30)).toUtc().toIso8601String();
    final r = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('my_foods').select().eq('is_daily', true).order('name').limit(12),
      _db
          .from('food_logs')
          .select('food_id')
          .gte('eaten_at', since)
          .order('eaten_at', ascending: false)
          .limit(400),
    ]);
    final daily = r[0].map(Food.fromMyRow).toList();

    final counts = <String, int>{};
    for (final row in r[1]) {
      final id = row['food_id'] as String?;
      if (id == null) continue;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final frequent = (counts.entries.where((e) => e.value >= 2).toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .map((e) => e.key)
        .take(10)
        .toList();
    final myIds = [
      for (final id in frequent)
        if (id.startsWith('my:')) int.tryParse(id.substring(3))
    ].whereType<int>().toList();
    final sharedIds = [for (final id in frequent) if (!id.contains(':') && id != 'guess') id];

    Future<List<Map<String, dynamic>>> rows(String table, List<Object> ids) async =>
        ids.isEmpty ? <Map<String, dynamic>>[] : await _db.from(table).select().inFilter('id', ids);
    final more = await Future.wait([rows('my_foods', myIds), rows('foods', sharedIds)]);
    final byId = {
      for (final row in more[0]) 'my:${row['id']}': Food.fromMyRow(row),
      for (final row in more[1]) row['id'] as String: Food.fromSharedRow(row),
    };
    final seen = {for (final f in daily) f.id};
    return [
      ...daily,
      for (final id in frequent)
        if (byId[id] != null && seen.add(id)) byId[id]!,
    ];
  }

  Future<void> log(Food food, {required double servings, required String meal}) =>
      _db.from('food_logs').insert(food.toLogRow(servings: servings, meal: meal));

  /// Saves a new "my food" (or updates one when [id] is given). Returns the saved row.
  Future<Map<String, dynamic>> saveMyFood({
    int? id,
    double? piecesPerServing,
    double? servingsPerPack,
    String? barcode,
    bool isDaily = false,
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
  }) async {
    final row = {
      'name': name,
      'serving_name': servingName,
      'serving_g': servingG,
      'kcal': kcal,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'sodium_mg': sodiumMg,
      'tag': tag,
      'pieces_per_serving': piecesPerServing,
      'servings_per_pack': servingsPerPack,
      if (barcode != null) 'barcode': barcode, // editing never wipes a saved barcode
      'is_daily': isDaily,
      ...extras, // null clears an old value when editing
    };
    if (id == null) {
      return await _db.from('my_foods').insert(row).select().single();
    }
    return await _db.from('my_foods').update(row).eq('id', id).select().single();
  }

  Future<void> deleteMyFood(int id) => _db.from('my_foods').delete().eq('id', id);
}
