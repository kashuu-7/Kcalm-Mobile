import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/profile_options.dart';
import '../models/models.dart';
import '../models/meal_plan.dart';
import '../services/meal_plan_service.dart';

/// Single source of truth for the app. Everything lives on the device.
class AppState extends ChangeNotifier {
  AppState({MealPlanService? mealPlanService})
      : _mealPlanService = mealPlanService;

  final MealPlanService? _mealPlanService;
  MealPlanDetails? backendMealPlan;
  String? mealPlanDate;
  bool mealPlanLoading = false;
  bool get mealPlanCreating =>
      mealPlanDate != null && _mealPlanCreateInFlight.contains(mealPlanDate);
  Object? mealPlanError;
  Object? mealActionError;
  final Set<String> backendLoggedMealIds = {};
  Map<String, double> backendActualTotals = {};
  final Set<String> mealActionsInFlight = {};
  bool get mealPlansEnabled => _mealPlanService != null;
  int _mealPlanLoadGeneration = 0;
  final Set<String> _mealPlanCreateInFlight = {};

  Future<void> loadMealPlanForDate(DateTime date, {bool force = false}) async {
    final service = _mealPlanService;
    if (service == null) {
      return;
    }
    final normalized = DateTime(date.year, date.month, date.day);
    final key =
        '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
    // Empty results can be fetched again, while concurrent loads are suppressed.
    if (!force &&
        mealPlanDate == key &&
        (mealPlanLoading ||
            (mealPlanError == null && backendMealPlan != null))) {
      return;
    }
    final generation = ++_mealPlanLoadGeneration;
    mealPlanDate = key;
    backendMealPlan = null;
    mealPlanError = null;
    mealPlanLoading = true;
    notifyListeners();
    try {
      final plan = await service.loadForDate(normalized);
      if (generation != _mealPlanLoadGeneration) return;
      backendMealPlan = plan;
      backendLoggedMealIds.clear();
      backendActualTotals = {};
      if (plan != null) {
        try {
          backendLoggedMealIds
              .addAll(await service.loadLoggedItemIds(plan.mealPlanId));
        } catch (_) {
          // The plan remains usable if the optional log-state request fails.
        }
        try {
          backendActualTotals = await service.loadActualTotals(plan.mealPlanId);
        } catch (_) {
          // Keep actuals unavailable when the summary endpoint is unavailable.
        }
      }
      if (generation != _mealPlanLoadGeneration) return;
      mealPlanLoading = false;
      notifyListeners();
    } catch (error) {
      if (generation != _mealPlanLoadGeneration) return;
      mealPlanError = error;
      mealPlanLoading = false;
      notifyListeners();
    }
  }

  Future<void> createMealPlanForDate(DateTime date) async {
    final service = _mealPlanService;
    if (service == null) return;
    final normalized = DateTime(date.year, date.month, date.day);
    final key = _dateKey(normalized);
    if (!_mealPlanCreateInFlight.add(key)) return;

    final generation = ++_mealPlanLoadGeneration;
    mealPlanDate = key;
    backendMealPlan = null;
    mealPlanError = null;
    mealPlanLoading = true;
    notifyListeners();
    try {
      final plan = await service.createForDate(normalized);
      if (generation != _mealPlanLoadGeneration) return;
      backendMealPlan = plan;
      backendLoggedMealIds.clear();
      backendActualTotals = {};
      mealPlanLoading = false;
      notifyListeners();
    } catch (error) {
      if (generation != _mealPlanLoadGeneration) return;
      mealPlanError = error;
      mealPlanLoading = false;
      notifyListeners();
    } finally {
      _mealPlanCreateInFlight.remove(key);
      notifyListeners();
    }
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> toggleBackendMealLogged(MealPlanMeal meal) async {
    final service = _mealPlanService;
    final plan = backendMealPlan;
    final actionKey = plan == null ? meal.id : '${plan.mealPlanId}/${meal.id}';
    if (service == null ||
        plan == null ||
        !mealActionsInFlight.add(actionKey)) {
      return;
    }
    final dateKey = mealPlanDate;
    final wasLogged = backendLoggedMealIds.contains(meal.id);
    mealActionError = null;
    notifyListeners();
    try {
      await service.setMealLogged(plan.mealPlanId, meal.id, !wasLogged);
      if (backendMealPlan?.mealPlanId != plan.mealPlanId ||
          mealPlanDate != dateKey) {
        return;
      }
      if (wasLogged) {
        backendLoggedMealIds.remove(meal.id);
      } else {
        backendLoggedMealIds.add(meal.id);
      }
      try {
        backendActualTotals = await service.loadActualTotals(plan.mealPlanId);
      } catch (_) {
        // Logging succeeds independently of optional nutrient summary refresh.
      }
    } catch (error) {
      mealActionError = error;
    } finally {
      mealActionsInFlight.remove(actionKey);
      notifyListeners();
    }
  }

  Future<RecipeCandidatePreview> loadBackendSwapCandidates(
      MealPlanMeal meal) async {
    final service = _mealPlanService;
    final plan = backendMealPlan;
    if (service == null || plan == null) {
      throw StateError('No backend meal plan is loaded.');
    }
    if (backendLoggedMealIds.contains(meal.id)) {
      throw StateError('Logged meals cannot be swapped.');
    }
    return service.loadSwapCandidates(plan, meal);
  }

  Future<bool> swapBackendMeal(
      MealPlanMeal meal, RecipeSwapCandidate candidate) async {
    final service = _mealPlanService;
    final plan = backendMealPlan;
    final actionKey = plan == null ? meal.id : '${plan.mealPlanId}/${meal.id}';
    if (service == null ||
        plan == null ||
        backendLoggedMealIds.contains(meal.id) ||
        !mealActionsInFlight.add(actionKey)) {
      return false;
    }
    final dateKey = mealPlanDate;
    mealActionError = null;
    notifyListeners();
    try {
      final swapped =
          await service.swapMeal(plan.mealPlanId, meal.id, candidate.recipeId);
      if (backendMealPlan?.mealPlanId != plan.mealPlanId ||
          mealPlanDate != dateKey) {
        return false;
      }
      backendMealPlan = swapped;
      try {
        backendLoggedMealIds
          ..clear()
          ..addAll(await service.loadLoggedItemIds(swapped.mealPlanId));
      } catch (_) {
        // Keep the swapped plan visible if refreshing optional log state fails.
      }
      try {
        backendActualTotals =
            await service.loadActualTotals(swapped.mealPlanId);
      } catch (_) {
        // Keep the swapped plan visible if refreshing optional totals fails.
      }
      return true;
    } catch (error) {
      mealActionError = error;
      return false;
    } finally {
      mealActionsInFlight.remove(actionKey);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> startBackendRecipe(MealPlanMeal meal) async {
    final service = _mealPlanService;
    final plan = backendMealPlan;
    if (service == null || plan == null) {
      throw StateError('No backend meal plan is loaded.');
    }
    return service.startExecution(plan.mealPlanId, meal.id);
  }

  Future<Map<String, dynamic>> loadBackendRecipeDetails(MealPlanMeal meal) {
    final service = _mealPlanService;
    if (service == null) {
      throw StateError('Meal plan service is unavailable.');
    }
    return service.loadRecipeDetails(meal.recipeId);
  }

  Future<Map<String, dynamic>> updateBackendRecipeProgress(
          String sessionId, int stepIndex) =>
      _mealPlanService!.updateExecutionProgress(sessionId, stepIndex);
  Future<Map<String, dynamic>> completeBackendRecipeStep(
          String sessionId, int stepIndex) =>
      _mealPlanService!.completeExecutionStep(sessionId, stepIndex);
  Future<Map<String, dynamic>> completeBackendRecipe(String sessionId) =>
      _mealPlanService!.completeExecution(sessionId);

  MealPlanMeal? get backendNextMeal {
    final meals = backendMealPlan?.meals ?? const <MealPlanMeal>[];
    return meals
        .where((meal) => !backendLoggedMealIds.contains(meal.id))
        .firstOrNull;
  }

  static const _key = 'kcalm.state.v1';

  bool loaded = false;
  bool onboarded = false;
  UserProfile profile = UserProfile.sample();

  /// Aaj ke paani ke glass (backend ProgressState se bhi set hote hain)
  int water = 0;

  final Map<String, bool> reminders = {
    'meal': true,
    'grocery': true,
    'water': false,
    'weekly': true,
    'streak': true
  };
  final Map<String, bool> devices = {
    'Apple Health': true,
    'Google Fit': false,
    'Wearable': false
  };

  // ---------- derived ----------
  // Backend ke targets (agar mil chuke hon), warna phone par hisaab
  Targets? _remoteTargets;
  bool get targetsFromServer => _remoteTargets != null;
  Targets get targets => _remoteTargets ?? Targets.compute(profile);

  void setRemoteTargets(Targets? t) {
    _remoteTargets = t;
    _changed();
  }

  /// Backend ki wo values jo app ke chips me nahi (jaise pescatarian, milk, wheat).
  /// Save par wapas bhejte hain, taake web par chuni hui cheezein na mitein.
  final Map<String, Set<String>> backendExtras = {
    'diets': <String>{},
    'allergies': <String>{},
    'equipment': <String>{},
  };

  // ---------- actions ----------
  void setWater(int v) {
    water = v.clamp(0, 12).toInt();
    _changed();
  }

  void updateProfile(void Function(UserProfile p) edit) {
    _remoteTargets =
        null; // profile badla: purane server targets ab galat ho sakte hain
    edit(profile);
    _changed();
  }

  void completeOnboarding() {
    onboarded = true;
    _changed();
  }

  void toggleReminder(String key) {
    reminders[key] = !(reminders[key] ?? false);
    _changed();
  }

  void toggleDevice(String key) {
    devices[key] = !(devices[key] ?? false);
    _changed();
  }

  void logOut() {
    onboarded = false;
    _remoteTargets = null;
    _changed();
  }

  /// Naya ya doosra account: pichle account ka local data na dikhe.
  void resetLocal() {
    onboarded = false;
    profile = UserProfile.sample();
    // Pichle account ka plan na dikhe
    _mealPlanLoadGeneration++;
    backendMealPlan = null;
    backendActualTotals = {};
    mealPlanDate = null;
    mealPlanError = null;
    mealPlanLoading = false;
    _mealPlanCreateInFlight.clear();
    _remoteTargets = null;
    for (final s in backendExtras.values) {
      s.clear();
    }
    water = 0;
    _changed();
  }

  /// Backend ka profile (GET /users/profile) app ke profile me daalo.
  /// Abhi sirf profile aata hai; targets aur meal plan agle stage me backend se aayenge.
  void applyBackendProfile(Map<String, dynamic> j,
      {String? name, String? email}) {
    final p = profile;
    if (name != null && name.trim().isNotEmpty) p.name = name.trim();
    if (email != null && email.isNotEmpty) p.email = email;
    p.age = (j['age'] as num?)?.toInt() ?? p.age;
    p.sex = j['sex'] == 'female' ? Sex.female : Sex.male;
    p.heightCm = (j['height_cm'] as num?)?.round() ?? p.heightCm;
    p.weightKg = (j['weight_kg'] as num?)?.toDouble() ?? p.weightKg;
    p.targetWeightKg =
        (j['target_weight_kg'] as num?)?.toDouble() ?? p.weightKg;

    final activity = j['activity_level']?.toString();
    if (activity == 'sedentary') {
      p.activity = Activity.sedentary;
    } else if (activity == 'light') {
      p.activity = Activity.light;
    } else if (activity == 'moderate') {
      p.activity = Activity.moderate;
    } else if (activity == 'very_active' || activity == 'extra_active') {
      p.activity = Activity.active;
    }

    final goal = j['goal']?.toString();
    if (goal == 'fat_loss') {
      p.goal = Goal.lose;
    } else if (goal == 'muscle_gain') {
      p.goal = Goal.build;
    } else if (goal == 'maintenance' || goal == 'recomposition') {
      p.goal = Goal.maintain;
    }

    final mins = (j['max_cooking_minutes'] as num?)?.toInt() ?? p.cookMinutes;
    p.cookMinutes = mins <= 10 ? 10 : (mins <= 20 ? 20 : 30);

    p.diets = _matchOptions(dietOptions, j['dietary_restrictions']);
    p.equipment = _matchOptions(equipmentOptions, j['equipment']);
    backendExtras['diets']!
      ..clear()
      ..addAll(_unmatched(dietOptions, j['dietary_restrictions']));
    backendExtras['equipment']!
      ..clear()
      ..addAll(_unmatched(equipmentOptions, j['equipment']));

    // Backend ke allergen codes -> app ke chip naam
    const allergenLabels = {
      'peanut': 'Nuts',
      'tree_nut': 'Nuts',
      'fish': 'Seafood',
      'shellfish': 'Shellfish',
      'egg': 'Eggs',
      'soy': 'Soy',
      'sesame': 'Sesame',
    };
    final allergies = <String>{};
    final otherAllergies = <String>{};
    for (final a in (j['allergies'] as List? ?? const [])) {
      final label = allergenLabels[a.toString()];
      if (label != null) {
        allergies.add(label);
      } else {
        otherAllergies.add(a.toString()); // jaise milk, wheat
      }
    }
    p.allergies = allergies;
    backendExtras['allergies']!
      ..clear()
      ..addAll(otherAllergies);

    onboarded = true;
    _changed();
  }

  // Backend ki wo values jinka app me koi chip nahi
  Set<String> _unmatched(Iterable<String> options, dynamic raw) {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final known = options.map(norm).toSet();
    return ((raw as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => !known.contains(norm(e)))
        .toSet();
  }

  // "Gluten free" aur "gluten_free" ko ek jaisa samajh kar options se match karo
  Set<String> _matchOptions(Iterable<String> options, dynamic raw) {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final wanted =
        ((raw as List?) ?? const []).map((e) => norm(e.toString())).toSet();
    return options.where((o) => wanted.contains(norm(o))).toSet();
  }

  // ---------- persistence ----------
  void _changed() {
    notifyListeners();
    _save();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        onboarded = j['onboarded'] as bool? ?? false;
        profile =
            UserProfile.fromJson((j['profile'] as Map).cast<String, dynamic>());
        water = (j['water'] as num?)?.toInt() ?? water;
        final r = (j['reminders'] as Map?)?.cast<String, dynamic>();
        r?.forEach((k, v) => reminders[k] = v == true);
        final d = (j['devices'] as Map?)?.cast<String, dynamic>();
        d?.forEach((k, v) => devices[k] = v == true);
      }
    } catch (e) {
      debugPrint('Kcalm: could not load saved state ($e). Starting fresh.');
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'onboarded': onboarded,
          'profile': profile.toJson(),
          'water': water,
          'reminders': reminders,
          'devices': devices,
        }),
      );
    } catch (e) {
      debugPrint('Kcalm: could not save state ($e).');
    }
  }
}
