import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'auth_service.dart';

/// Profile ko backend par save karna aur backend se targets lena.
class ProfileSync {
  ProfileSync(this.api);

  final ApiClient api;

  // App ke chips -> backend ke codes. Backend sirf yahi diet tags samajhta hai;
  // 'Balanced', 'High-protein', 'Keto' abhi sirf is phone par rehte hain.
  static const _dietKeys = {
    'Vegetarian': 'vegetarian',
    'Vegan': 'vegan',
    'Halal': 'halal',
    'Dairy free': 'dairy_free',
    'Gluten free': 'gluten_free',
  };

  static const _allergenKeys = {
    'Nuts': ['peanut', 'tree_nut'],
    'Seafood': ['fish'],
    'Shellfish': ['shellfish'],
    'Eggs': ['egg'],
    'Soy': ['soy'],
    'Sesame': ['sesame'],
  };

  static String _toKey(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');

  static String _activity(Activity a) => switch (a) {
        Activity.sedentary => 'sedentary',
        Activity.light => 'light',
        Activity.moderate => 'moderate',
        Activity.active => 'very_active',
      };

  static String _goal(Goal g) => switch (g) {
        Goal.lose => 'fat_loss',
        Goal.maintain => 'maintenance',
        Goal.build => 'muscle_gain',
      };

  /// App ka profile -> backend ka JSON. Wake/sleep/meals/timezone yahan nahi bhejte,
  /// taake web par badli hui schedule settings overwrite na hon.
  Map<String, dynamic> payload(AppState state) {
    final p = state.profile;
    final extras = state.backendExtras;

    final diets = <String>{...extras['diets']!};
    for (final d in p.diets) {
      final k = _dietKeys[d];
      if (k != null) diets.add(k);
    }
    final allergies = <String>{...extras['allergies']!};
    for (final a in p.allergies) {
      allergies.addAll(_allergenKeys[a] ?? const <String>[]);
    }
    final equipment = <String>{...extras['equipment']!, ...p.equipment.map(_toKey)};

    return {
      'age': p.age,
      'sex': p.sex == Sex.female ? 'female' : 'male',
      'height_cm': p.heightCm,
      'weight_kg': p.weightKg,
      'target_weight_kg': p.targetWeightKg,
      'activity_level': _activity(p.activity),
      'goal': _goal(p.goal),
      'max_cooking_minutes': p.cookMinutes >= 30 ? 45 : p.cookMinutes, // "30+ min" = 45
      'dietary_restrictions': diets.toList(),
      'allergies': allergies.toList(),
      'equipment': equipment.toList(),
    };
  }

  // Sirf pehli baar profile banate waqt (backend ko ye cheezein chahiye)
  Map<String, dynamic> _createDefaults() => {
        'meals_per_day': 4,
        'usual_wake_time': '07:00',
        'usual_sleep_time': '23:00',
        'timezone': _timezone(),
        'preferred_foods': <String>[],
        'disliked_foods': <String>[],
      };

  // Phone ke UTC offset se timezone ka andaza (abhi sirf mashhoor zones).
  // Baad me flutter_timezone package se asli IANA naam lena behtar hai.
  static String _timezone() {
    final minutes = DateTime.now().timeZoneOffset.inMinutes;
    const zones = {
      300: 'Asia/Karachi',
      330: 'Asia/Kolkata',
      360: 'Asia/Dhaka',
      240: 'Asia/Dubai',
      180: 'Asia/Riyadh',
      60: 'Europe/Paris',
      -300: 'America/New_York',
      -480: 'America/Los_Angeles',
    };
    return zones[minutes] ?? 'UTC';
  }

  /// Profile backend par save karo: pehle se hai to update, warna naya banao.
  Future<void> save(AppState state) async {
    final body = payload(state);
    try {
      await api.patch('/users/profile', body: body);
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      await api.post('/users/profile', body: {..._createDefaults(), ...body});
    }
  }

  /// Profile save hone se pehle ke numbers se targets (onboarding ke Targets screen ke liye).
  Future<Targets> previewTargets(UserProfile p) async {
    final j = await api.post('/nutrition/calculate', body: {
      'age': p.age,
      'sex': p.sex == Sex.female ? 'female' : 'male',
      'height_cm': p.heightCm,
      'weight_kg': p.weightKg,
      'activity_level': _activity(p.activity),
      'goal': _goal(p.goal),
    }) as Map<String, dynamic>;
    return Targets.fromBackend(j);
  }

  /// Backend me saved profile ke hisaab se targets (target_rate bhi ginta hai).
  Future<Targets> savedTargets() async {
    final p = await api.get('/users/profile') as Map<String, dynamic>;
    final j = await api.post('/nutrition/calculate', body: {
      'age': p['age'],
      'sex': p['sex'],
      'height_cm': p['height_cm'],
      'weight_kg': p['weight_kg'],
      'activity_level': p['activity_level'],
      'goal': p['goal'],
      if (p['target_rate'] != null) 'target_rate': p['target_rate'],
    }) as Map<String, dynamic>;
    return Targets.fromBackend(j);
  }

  /// Best effort: na mile to app local hisaab dikhati rahe.
  Future<void> refreshTargets(AppState state) async {
    try {
      state.setRemoteTargets(await savedTargets());
    } on ApiException {
      // backend band ya profile nahi: local targets chalte rahenge
    }
  }
}

/// Edit screens (Lifestyle, Preferences, Profile) ke "Save" ke liye:
/// profile backend par save karo aur targets dobara lo. Kamyab ho to true.
Future<bool> saveProfileEdits(BuildContext context, {String? newName}) async {
  final profileSync = context.read<ProfileSync>();
  final auth = context.read<AuthService>();
  final state = context.read<AppState>();
  try {
    if (newName != null && newName.isNotEmpty && newName != auth.user?.fullName) {
      await auth.updateName(newName);
    }
    await profileSync.save(state);
    // Email account ki pehchan hai, yahan se badal nahi sakti
    final email = auth.user?.email;
    if (email != null) state.updateProfile((p) => p.email = email);
    state.setRemoteTargets(await profileSync.savedTargets());
    state.loadMealPlanForDate(DateTime.now(), force: true); // profile badla, plan dobara
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message);
    return false;
  }
}
