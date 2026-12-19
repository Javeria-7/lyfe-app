import 'package:supabase_flutter/supabase_flutter.dart';

/// Owner-only actions. The database itself blocks non-admins (RLS), so even if
/// someone opened this screen, they couldn't read or change anything.
class AdminRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<bool> isAdmin() async {
    try {
      return await _db.rpc('is_admin') == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> stats() async =>
      Map<String, dynamic>.from(await _db.rpc('admin_stats') as Map);

  // ---- foods ----
  Future<List<Map<String, dynamic>>> foods(String query) async {
    var q = _db.from('foods').select();
    if (query.trim().isNotEmpty) q = q.ilike('name', '%${query.trim()}%');
    return List<Map<String, dynamic>>.from(await q.order('name').limit(200));
  }

  Future<void> saveFood(Map<String, dynamic> row) => _db.from('foods').upsert(row);

  Future<void> deleteFood(String id) => _db.from('foods').delete().eq('id', id);

  // ---- feedback ----
  Future<List<Map<String, dynamic>>> feedback() async => List<Map<String, dynamic>>.from(
      await _db.from('feedback').select().order('created_at', ascending: false).limit(100));

  Future<void> setFeedbackStatus(int id, String status) =>
      _db.from('feedback').update({'status': status}).eq('id', id);

  Future<void> deleteFeedback(int id) => _db.from('feedback').delete().eq('id', id);

  // ---- app switches ----
  Future<String> announcement() async {
    final row = await _db.from('app_settings').select('value').eq('key', 'announcement').maybeSingle();
    return (row?['value'] as String?) ?? '';
  }

  Future<void> setAnnouncement(String text) =>
      _db.from('app_settings').upsert({'key': 'announcement', 'value': text.trim()});
}
