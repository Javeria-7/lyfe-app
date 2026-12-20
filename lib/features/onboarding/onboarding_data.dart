import 'package:flutter/material.dart';

/// Everything the user picks during onboarding, kept in one place
/// until the "Your plan" screen saves it to Supabase.
class OnboardingData {
  // The basics
  String sex = 'female'; // only for the nutrition maths
  int? age;
  double? heightCm;
  double? weightKg;
  String activity = 'light'; // sedentary | light | moderate | very_active
  String goal = 'maintain'; // lose | maintain | gain (what the engine uses)
  String goalDetail = 'eat_better'; // what the user actually picked
  int? calorieTarget; // chosen on the maintenance screen; null = use the formula
  final Set<String> goals = {}; // several goals at once, e.g. lose_fat + build_muscle
  String macroStyle = 'auto'; // auto | balanced | high_protein | lower_carb | performance

  /// Goals used by the plan (old profiles only have goalDetail).
  Set<String> get allGoals => goals.isNotEmpty ? goals : {goalDetail};

  // Your day
  String? role;
  String? eatPlace;
  String? budget;
  TimeOfDay wake = const TimeOfDay(hour: 7, minute: 30);
  TimeOfDay sleep = const TimeOfDay(hour: 23, minute: 30);

  // Health (optional)
  final Set<String> conditions = {};
  final List<String> supplements = [];
  final Set<String> avoidFoods = {};
  bool cycleSync = false;

  // Privacy
  bool aiOptIn = false;

  /// true when the user opened onboarding from Settings to edit their profile
  bool editing = false;

  static TimeOfDay? _parseTime(Object? v) {
    final parts = (v as String?)?.split(':');
    if (parts == null || parts.length != 2) return null;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
  }

  /// Fill THIS object from a saved profile row (used by "edit profile").
  void loadFrom(Map<String, dynamic> row) {
    final d = OnboardingData.fromProfileRow(row);
    sex = d.sex;
    age = d.age;
    heightCm = d.heightCm;
    weightKg = d.weightKg;
    activity = d.activity;
    goal = d.goal;
    goalDetail = d.goalDetail;
    cycleSync = d.cycleSync;
    calorieTarget = d.calorieTarget;
    macroStyle = d.macroStyle;
    goals
      ..clear()
      ..addAll(d.goals);
    conditions
      ..clear()
      ..addAll(d.conditions);
    role = row['role'] as String?;
    eatPlace = row['eat_place'] as String?;
    budget = row['food_budget'] as String?;
    wake = _parseTime(row['wake_time']) ?? wake;
    sleep = _parseTime(row['sleep_time']) ?? sleep;
    supplements
      ..clear()
      ..addAll(((row['supplements'] as List?) ?? const []).cast<String>());
    avoidFoods
      ..clear()
      ..addAll(((row['avoid_foods'] as List?) ?? const []).cast<String>());
    aiOptIn = row['ai_improve_opt_in'] as bool? ?? false;
  }

  /// Rebuilds the data from a saved `profiles` row (used by Today).
  static OnboardingData fromProfileRow(Map<String, dynamic> row) {
    final d = OnboardingData()
      ..sex = row['sex'] as String? ?? 'female'
      ..age = (row['age'] as num?)?.toInt()
      ..heightCm = (row['height_cm'] as num?)?.toDouble()
      ..weightKg = (row['weight_kg'] as num?)?.toDouble()
      ..activity = row['activity'] as String? ?? 'light'
      ..goal = row['goal'] as String? ?? 'maintain'
      ..goalDetail = row['goal_detail'] as String? ?? 'eat_better'
      ..cycleSync = row['cycle_sync'] as bool? ?? false
      ..calorieTarget = (row['calorie_target'] as num?)?.toInt()
      ..macroStyle = row['macro_style'] as String? ?? 'auto';
    d.goals.addAll(((row['goals'] as List?) ?? const []).cast<String>());
    d.conditions.addAll(((row['conditions'] as List?) ?? const []).cast<String>());
    return d;
  }

  static String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// One row for the `profiles` table.
  Map<String, dynamic> toProfileRow(String userId) => {
        'id': userId,
        'age': age,
        'sex': sex,
        'weight_kg': weightKg,
        'height_cm': heightCm,
        'activity': activity,
        'goal': goal,
        'goal_detail': goalDetail,
        'goals': allGoals.toList(),
        'macro_style': macroStyle,
        'life_stage': 'none',
        'conditions': conditions.toList(),
        'timezone': 'Asia/Karachi',
        'role': role,
        'eat_place': eatPlace,
        'food_budget': budget,
        'wake_time': _hhmm(wake),
        'sleep_time': _hhmm(sleep),
        'avoid_foods': avoidFoods.toList(),
        'supplements': supplements,
        'cycle_sync': sex == 'female' && cycleSync,
        'ai_improve_opt_in': aiOptIn,
        'onboarded_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

/// Shared by all onboarding screens (simple for now; we'll move to proper
/// state management when the app grows).
final onboarding = OnboardingData();
