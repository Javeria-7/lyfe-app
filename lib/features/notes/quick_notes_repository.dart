import 'package:supabase_flutter/supabase_flutter.dart';

class QuickNote {
  const QuickNote({required this.id, required this.text, required this.createdAt});

  final int id;
  final String text;
  final DateTime createdAt;

  factory QuickNote.fromRow(Map<String, dynamic> r) => QuickNote(
        id: (r['id'] as num).toInt(),
        text: r['text'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
}

/// One food item the AI found in a note (all numbers are estimates).
class ParsedItem {
  ParsedItem({
    required this.name,
    required this.amount,
    required this.kcal,
    this.grams,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.sodiumMg,
    this.tag,
    this.extras = const {},
  });

  final String name;
  final String amount;
  double kcal; // the user can correct this
  final double? grams, proteinG, carbsG, fatG, sodiumMg;
  final String? tag;
  final Map<String, double> extras; // sugar_g, fiber_g, sat_fat_g, caffeine_mg
  bool selected = true;

  static double? _n(Object? v) => (v as num?)?.toDouble();

  factory ParsedItem.fromJson(Map<String, dynamic> j) => ParsedItem(
        name: j['name'] as String? ?? 'food',
        amount: j['amount'] as String? ?? '',
        kcal: _n(j['kcal']) ?? 0,
        grams: _n(j['grams']),
        proteinG: _n(j['protein_g']),
        carbsG: _n(j['carbs_g']),
        fatG: _n(j['fat_g']),
        sodiumMg: _n(j['sodium_mg']),
        tag: j['tag'] as String?,
        extras: {
          for (final k in const ['sugar_g', 'fiber_g', 'sat_fat_g', 'caffeine_mg'])
            if (j[k] is num) k: (j[k] as num).toDouble(),
        },
      );

  Map<String, dynamic> toLogRow(String meal) => {
        'food_id': 'ai_note',
        'name': amount.isEmpty ? name : '$name ($amount)',
        'servings': 1,
        'grams': grams,
        'meal': meal,
        'kcal': kcal,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'sodium_mg': sodiumMg,
        'tag': tag,
        ...extras,
      };
}

class QuickNotesRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<List<QuickNote>> pending() async {
    final rows = await _db
        .from('quick_notes')
        .select('id, text, created_at')
        .isFilter('logged_at', null)
        .order('created_at', ascending: false);
    return rows.map(QuickNote.fromRow).toList();
  }

  Future<void> save(String text) => _db.from('quick_notes').insert({'text': text});

  Future<void> delete(int id) => _db.from('quick_notes').delete().eq('id', id);

  /// Ask the AI to turn the note (and/or a meal photo) into food items.
  Future<List<ParsedItem>> tidy(String text, {String? imageBase64, String? mime}) async {
    try {
      final res = await _db.functions.invoke('quick-log', body: {
        'text': text,
        if (imageBase64 != null) 'image_base64': imageBase64,
        if (mime != null) 'mime': mime,
      });
      final data = res.data;
      if (data is Map && data['items'] is List) {
        return (data['items'] as List)
            .cast<Map<String, dynamic>>()
            .map(ParsedItem.fromJson)
            .toList();
      }
      throw Exception('No items found.');
    } on FunctionException catch (e) {
      final d = e.details;
      throw Exception(d is Map && d['error'] is String ? d['error'] : 'AI is unavailable right now.');
    }
  }

  /// Log the chosen items, and mark the note as done (if it was saved).
  Future<void> logItems(List<ParsedItem> items, {required String meal, int? noteId}) async {
    final rows = items.where((i) => i.selected).map((i) => i.toLogRow(meal)).toList();
    if (rows.isNotEmpty) await _db.from('food_logs').insert(rows);
    if (noteId != null) {
      await _db
          .from('quick_notes')
          .update({'logged_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', noteId);
    }
  }
}
