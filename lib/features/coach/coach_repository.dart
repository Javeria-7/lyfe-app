import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../rhythm/checkin.dart';
import '../today/today_repository.dart';

class ChatMessage {
  const ChatMessage({required this.fromCoach, required this.text});

  final bool fromCoach;
  final String text;

  Map<String, String> toJson() => {'role': fromCoach ? 'coach' : 'user', 'text': text};
}

/// Talks to the "coach" Edge Function (which talks to Gemini).
class CoachRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// Today's numbers, so the coach knows what's left. Never blocks the chat.
  Future<Map<String, Object?>> todayContext() async {
    try {
      final t = await TodayRepository().load();
      return {
        'calories_target': t.plan.calories,
        'calories_left': t.kcalLeft,
        'protein_left_g': (t.plan.proteinG - t.proteinG).round(),
        'sodium_so_far_mg': t.sodiumMg.round(),
        'sodium_limit_mg': t.plan.sodiumLimitMg,
        'water_glasses': t.waterMl ~/ 250,
        'meals_logged': t.foodCount,
        ...await _checkinContext(),
      };
    } catch (_) {
      return {};
    }
  }

  /// Steps, sleep, mood, energy and stress (helps with cravings and portions).
  Future<Map<String, Object?>> _checkinContext() async {
    try {
      final c = (await CheckinRepository().load()).today;
      return {
        if (c.steps != null) 'steps_today': c.steps,
        if (c.sleepHours != null) 'sleep_last_night_h': c.sleepHours,
        if (c.mood != null) 'mood': c.mood,
        if (c.energy != null) 'energy_1_to_5': c.energy,
        if (c.stress != null) 'stress_1_to_5': c.stress,
      };
    } catch (_) {
      return {};
    }
  }

  Future<String> ask({
    required List<ChatMessage> history,
    required Map<String, Object?> today,
    required Map<String, Object?> now,
  }) async {
    try {
      final res = await _db.functions.invoke('coach', body: {
        'messages': history.map((m) => m.toJson()).toList(),
        'today': today,
        'now': now,
      }).timeout(const Duration(seconds: 40));
      final data = res.data;
      if (data is Map && data['reply'] is String) return data['reply'] as String;
      throw const CoachException('No answer this time. Try again.');
    } on TimeoutException {
      throw const CoachException('The coach took too long. Check your internet and try again.');
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] is String) {
        throw CoachException(details['error'] as String);
      }
      throw const CoachException('The coach is unavailable right now. Try again soon.');
    }
  }
}

class CoachException implements Exception {
  const CoachException(this.message);
  final String message;
  @override
  String toString() => message;
}
