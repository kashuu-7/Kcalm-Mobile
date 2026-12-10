import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../services/notification_service.dart';
import '../services/tracking_service.dart';

// ---------------------------------------------------------------------------
// Progress tab aur Notifications ka data, sab backend se (koi nakli number nahi).
// Har hissa alag load hota hai: ek fail ho to baaki phir bhi dikhte hain.
// Account badle to sab saaf (_epoch), taake purane user ka data na dikhe.
// ---------------------------------------------------------------------------

class WeightPoint {
  const WeightPoint(this.date, this.kg);
  final String date;
  final double kg;
}

class Achievement {
  const Achievement({
    required this.code,
    required this.name,
    required this.current,
    required this.target,
    required this.unlocked,
  });
  final String code;
  final String name;
  final int current;
  final int target;
  final bool unlocked;
}

class InsightItem {
  const InsightItem(this.code, this.message, this.values);
  final String code;
  final String message;
  final Map<String, num?> values;
}

class NutritionSummary {
  const NutritionSummary({
    required this.daysLoggedPercent,
    required this.calorieScore,
    required this.macroScore,
  });
  final double daysLoggedPercent; // 0–100
  final double? calorieScore; // null = backend score nahi nikal saka
  final double? macroScore;
}

class AppInboxItem {
  const AppInboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.read,
    required this.createdAt,
  });
  final String id;
  final String kind;
  final String title;
  final String message;
  final bool read;
  final DateTime? createdAt;

  AppInboxItem markedRead() =>
      AppInboxItem(id: id, kind: kind, title: title, message: message, read: true, createdAt: createdAt);
}

/// Habit goals (web ke Habit tracking jaise)
const habitGoals = <String, double>{
  'water': 8, // glasses
  'steps': 10000,
  'sleep': 8, // hours
  'veg': 5, // servings
};

class ProgressState extends ChangeNotifier {
  ProgressState(ApiClient api)
      : _tracking = TrackingService(api),
        _notifications = NotificationService(api);

  final TrackingService _tracking;
  final NotificationService _notifications;

  int _epoch = 0;
  String? _owner;
  bool _disposed = false;

  void setAccount(String? userId) {
    if (userId == _owner) return;
    _owner = userId;
    _epoch++;
    _reset();
    _notify();
  }

  void _reset() {
    intake = const {};
    intakeError = false;
    summary = null;
    insights = const [];
    loggedDays30 = null;
    achievements = const [];
    statsError = false;
    weights = const [];
    weightError = false;
    habitValues = const {};
    habitError = false;
    loaded = false;
    loading = false;
    todayLoaded = false;
    todayLoading = false;
    todaySteps = null;
    todayWater = null;
    todayMicros = const [];
    todaySnacks = const [];
    _waterTimer?.cancel();
    _pendingWater = null;
    inbox = const [];
    unreadCount = 0;
    inboxLoading = false;
    inboxError = false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _waterTimer?.cancel();
    _disposed = true;
    super.dispose();
  }

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String day(DateTime d) => TrackingService.day(d);

  /* ======================= Progress ======================= */

  bool loaded = false;
  bool loading = false;

  /// "YYYY-MM-DD" -> kcal (pichle 35 din; week aur month dono isi se)
  Map<String, int> intake = const {};
  bool intakeError = false;

  NutritionSummary? summary; // pichle 7 din
  List<InsightItem> insights = const []; // pichle 30 din
  int? loggedDays30; // pichle 30 din mein kitne din khana log hua (Profile par)
  List<Achievement> achievements = const [];
  bool statsError = false;

  List<WeightPoint> weights = const []; // pichle 8 hafte, purane se naye
  bool weightError = false;

  /// habit -> {"YYYY-MM-DD": value} is hafte ke liye
  Map<String, Map<String, double>> habitValues = const {};
  bool habitError = false;

  /// Tab khulne par. force = pull-to-refresh.
  Future<void> loadProgress({bool force = false}) async {
    if (loading || (loaded && !force)) return;
    final e = _epoch;
    loading = true;
    _notify();
    await Future.wait([_loadIntake(e), _loadStats(e), _loadWeights(e), _loadHabits(e)]);
    if (e != _epoch) return;
    loading = false;
    loaded = true;
    _notify();
  }

  Future<void> _loadIntake(int e) async {
    try {
      final rows = await _tracking.intake(_today.subtract(const Duration(days: 34)), _today);
      if (e != _epoch) return;
      final out = <String, int>{};
      for (final r in rows) {
        final kcal = r['calories'];
        if (kcal is num) out[r['date'].toString()] = kcal.round();
      }
      intake = out;
      intakeError = false;
    } catch (_) {
      if (e == _epoch) intakeError = true;
    }
  }

  Future<void> _loadStats(int e) async {
    try {
      final results = await Future.wait<Object>([
        _tracking.insights(_today.subtract(const Duration(days: 6)), _today),
        _tracking.insights(_today.subtract(const Duration(days: 29)), _today),
        _tracking.achievements(),
      ]);
      if (e != _epoch) return;
      final week = results[0] as Map<String, dynamic>;
      final month = results[1] as Map<String, dynamic>;
      final ach = results[2] as Map<String, dynamic>;

      final s = week['nutrition_summary'];
      if (s is Map) {
        double? score(Object? m) {
          if (m is Map && m['score'] is num) return (m['score'] as num).toDouble();
          return null;
        }

        final completeness = s['data_completeness'];
        summary = NutritionSummary(
          daysLoggedPercent:
              completeness is Map && completeness['percentage'] is num ? (completeness['percentage'] as num).toDouble() : 0,
          calorieScore: score(s['calorie_adherence']),
          macroScore: score(s['macro_balance']),
        );
      }

      final logged = month['logged_nutrition_days'];
      loggedDays30 = logged is num ? logged.toInt() : null;

      insights = (month['items'] as List? ?? const []).whereType<Map>().map((i) {
        final values = <String, num?>{};
        final raw = i['values'];
        if (raw is Map) {
          raw.forEach((k, v) => values[k.toString()] = v is num ? v : null);
        }
        return InsightItem(i['code'].toString(), (i['message'] ?? '').toString(), values);
      }).toList();

      achievements = (ach['items'] as List? ?? const []).whereType<Map>().map((a) {
        return Achievement(
          code: a['code'].toString(),
          name: (a['name'] ?? '').toString(),
          current: (a['current'] as num?)?.toInt() ?? 0,
          target: (a['target'] as num?)?.toInt() ?? 0,
          unlocked: a['unlocked'] == true,
        );
      }).toList();
      statsError = false;
    } catch (_) {
      if (e == _epoch) statsError = true;
    }
  }

  Future<void> _loadWeights(int e) async {
    try {
      final r = await _tracking.weightHistory(_today.subtract(const Duration(days: 55)), _today);
      if (e != _epoch) return;
      final points = <WeightPoint>[];
      for (final i in (r['items'] as List? ?? const []).whereType<Map>()) {
        final kg = i['weight_kg'];
        if (kg is num) points.add(WeightPoint(i['log_date'].toString(), kg.toDouble()));
      }
      points.sort((a, b) => a.date.compareTo(b.date));
      weights = points;
      weightError = false;
    } catch (_) {
      if (e == _epoch) weightError = true;
    }
  }

  /// Is hafte (Monday se aaj tak) ke water / veg / sleep / steps
  Future<void> _loadHabits(int e) async {
    final monday = _today.subtract(Duration(days: _today.weekday - 1));
    try {
      final results = await Future.wait<Object>([
        _tracking.metricsRange(monday, _today),
        _tracking.stepsRange(monday, _today),
      ]);
      if (e != _epoch) return;
      final metrics = results[0] as List<Map<String, dynamic>>;
      final steps = results[1] as Map<String, int>;
      final water = <String, double>{};
      final veg = <String, double>{};
      final sleep = <String, double>{};
      for (final m in metrics) {
        final d = m['log_date'].toString();
        if (m['water_glasses'] is num) water[d] = (m['water_glasses'] as num).toDouble();
        if (m['fruit_veg_servings'] is num) veg[d] = (m['fruit_veg_servings'] as num).toDouble();
        if (m['sleep_hours'] is num) sleep[d] = (m['sleep_hours'] as num).toDouble();
      }
      habitValues = {
        'water': water,
        'steps': steps.map((k, v) => MapEntry(k, v.toDouble())),
        'sleep': sleep,
        'veg': veg,
      };
      habitError = false;
    } catch (_) {
      if (e == _epoch) habitError = true;
    }
  }

  /// Aaj ka wazan save karo, phir graph taaza. Wapas: error message ya null.
  Future<String?> logWeight(double kg) async {
    final e = _epoch;
    try {
      await _tracking.saveWeight(_today, kg);
      if (e != _epoch) return null;
      await _loadWeights(e);
      _notify();
      return null;
    } on ApiException catch (err) {
      return err.message;
    } catch (_) {
      return 'Could not save your weight.';
    }
  }

  /* ======================= Home: aaj ka data ======================= */

  bool todayLoaded = false;
  bool todayLoading = false;
  int? todaySteps; // null = aaj log nahi hue
  int? todayWater; // null = aaj ka record nahi
  double? _todayVeg;
  double? _todaySleep;
  List<Map<String, dynamic>> todayMicros = const []; // code, name, actual, target, unit, percentage

  /// Home ke Steps, Water aur Micronutrients. onWater: backend ka water app ko batao.
  Future<void> loadToday({bool force = false, void Function(int glasses)? onWater}) async {
    if (todayLoading || (todayLoaded && !force)) return;
    final e = _epoch;
    todayLoading = true;
    _notify();
    try {
      final results = await Future.wait<Object?>([
        _tracking.steps(_today).catchError((Object _) => null),
        // 404 = aaj ka record nahi ({}), error = pata nahi (null)
        _tracking.metrics(_today).then<Object?>((m) => m ?? const <String, dynamic>{}).catchError((Object _) => null),
        _tracking.micronutrientActuals(_today).catchError((Object _) => const <Map<String, dynamic>>[]),
        _tracking.snacks(date: _today).catchError((Object _) => const <Map<String, dynamic>>[]),
      ]);
      if (e != _epoch) return;
      final steps = results[0] as Map<String, dynamic>?;
      final metrics = results[1] as Map<String, dynamic>?; // null = load fail
      todaySteps = (steps?['steps'] as num?)?.toInt();
      todayWater = (metrics?['water_glasses'] as num?)?.toInt();
      _todayVeg = (metrics?['fruit_veg_servings'] as num?)?.toDouble();
      _todaySleep = (metrics?['sleep_hours'] as num?)?.toDouble();
      todayMicros = results[2] as List<Map<String, dynamic>>;
      todaySnacks = results[3] as List<Map<String, dynamic>>;
      // Backend hi sach hai: aaj ka record na ho to 0 (phone ka kal wala number nahi).
      if (metrics != null && _pendingWater == null) onWater?.call(todayWater ?? 0);
    } finally {
      if (e == _epoch) {
        todayLoading = false;
        todayLoaded = true;
        _notify();
      }
    }
  }

  /* ---------------- Snacks (plan ke bahar khaya) ---------------- */

  /// Aaj ke snacks: id, name, calories, protein_g, carbs_g, fat_g, quantity_grams
  List<Map<String, dynamic>> todaySnacks = const [];

  /// Snacks ka jor. Plan ka "actual" sirf plan ke meals ginta hai, isliye
  /// Home ka ring = plan actual + ye.
  Map<String, double> get snackTotals {
    double sum(String k) => todaySnacks.fold<double>(
        0, (a, x) => a + ((x[k] as num?)?.toDouble() ?? 0));
    return {
      'calories': sum('calories'),
      'protein_g': sum('protein_g'),
      'carbohydrates_g': sum('carbs_g'),
      'fat_g': sum('fat_g'),
    };
  }

  Future<List<Map<String, dynamic>>> searchFoods(String query) =>
      _tracking.searchFoods(query);

  Future<Map<String, dynamic>> foodDetail(String foodId) =>
      _tracking.foodDetail(foodId);

  /// Catalog foods (grams) aur apne custom items ek saath log karo.
  /// Wapas: error message ya null. Jo log ho gaye wo list mein rehte hain.
  Future<String?> logSnacks({
    List<SnackFood> foods = const [],
    List<CustomSnack> custom = const [],
  }) async {
    final e = _epoch;
    final added = <Map<String, dynamic>>[];
    String? error;
    for (final f in foods) {
      try {
        added.add(await _tracking.addFoodSnack(_today, f.foodId, f.grams));
      } catch (err) {
        error = _msg(err);
        break;
      }
    }
    if (error == null) {
      for (final c in custom) {
        try {
          added.add(await _tracking.addCustomSnack(_today,
              name: c.name,
              calories: c.calories,
              protein: c.protein,
              carbs: c.carbs,
              fat: c.fat));
        } catch (err) {
          error = _msg(err);
          break;
        }
      }
    }
    if (e != _epoch) return null;
    if (added.isNotEmpty) {
      todaySnacks = [...todaySnacks, ...added];
      loaded = false; // Progress/Insights agli baar taaza
      _notify();
    }
    return error;
  }

  static String _msg(Object err) =>
      err is ApiException ? err.message : 'Could not save. Check your connection.';

  Future<String?> deleteSnack(String id) async {
    final e = _epoch;
    try {
      await _tracking.deleteSnack(id);
    } catch (err) {
      return _msg(err);
    }
    if (e != _epoch) return null;
    todaySnacks = todaySnacks.where((x) => x['id']?.toString() != id).toList();
    loaded = false;
    _notify();
    return null;
  }

  /// Aaj ke steps (haath se). Wapas: error message ya null.
  Future<String?> logSteps(int value) async {
    final e = _epoch;
    try {
      await _tracking.saveSteps(_today, value);
      if (e != _epoch) return null;
      todaySteps = value;
      _notify();
      return null;
    } on ApiException catch (err) {
      return err.message;
    } catch (_) {
      return 'Could not save your steps.';
    }
  }

  Timer? _waterTimer;
  int? _pendingWater;

  /// Water +/-: jaldi jaldi tap ho to sirf aakhri number bhejo (0.7s ruk ke).
  void saveWater(int glasses) {
    _pendingWater = glasses;
    _waterTimer?.cancel();
    final e = _epoch;
    _waterTimer = Timer(const Duration(milliseconds: 700), () => _flushWater(e));
  }

  Future<void> _flushWater(int e) async {
    final value = _pendingWater;
    if (value == null || e != _epoch) return;
    try {
      if (todayWater == null) {
        // Aaj ka pehla record: backend teeno maangta hai. Veg/sleep abhi app mein log nahi
        // hote, is liye 0 (Progress grid mein "0 of …" dikhega).
        await _tracking.saveMetrics(_today, water: value, veg: _todayVeg ?? 0.0, sleep: _todaySleep ?? 0.0);
      } else {
        await _tracking.saveMetrics(_today, water: value);
      }
      if (e != _epoch) return;
      todayWater = value;
      if (_pendingWater == value) _pendingWater = null;
    } catch (_) {
      // Agli tap par dobara koshish hogi; app ka local number waisa hi rehta hai
      if (e == _epoch && _pendingWater == value) _pendingWater = null;
    }
  }

  /* ======================= Notifications ======================= */

  List<AppInboxItem> inbox = const [];
  int unreadCount = 0;
  bool inboxLoading = false;
  bool inboxError = false;

  Future<void> loadNotifications() async {
    if (inboxLoading) return;
    final e = _epoch;
    inboxLoading = true;
    _notify();
    try {
      final r = await _notifications.load();
      if (e != _epoch) return;
      inbox = (r['items'] as List? ?? const []).whereType<Map>().map((n) {
        return AppInboxItem(
          id: n['id'].toString(),
          kind: (n['kind'] ?? '').toString(),
          title: (n['title'] ?? '').toString(),
          message: (n['message'] ?? '').toString(),
          read: n['read_at'] != null || n['read'] == true,
          createdAt: DateTime.tryParse((n['created_at'] ?? '').toString())?.toLocal(),
        );
      }).toList();
      unreadCount = (r['unread_count'] as num?)?.toInt() ?? inbox.where((n) => !n.read).length;
      inboxError = false;
    } catch (_) {
      if (e == _epoch) inboxError = true;
    } finally {
      if (e == _epoch) {
        inboxLoading = false;
        _notify();
      }
    }
  }

  Future<void> markRead(String id) async {
    final e = _epoch;
    final before = inbox;
    final idx = inbox.indexWhere((n) => n.id == id);
    if (idx < 0 || inbox[idx].read) return;
    inbox = [for (final n in inbox) n.id == id ? n.markedRead() : n];
    unreadCount = (unreadCount - 1).clamp(0, 1 << 30).toInt();
    _notify();
    try {
      await _notifications.markRead(id);
    } catch (_) {
      if (e != _epoch) return;
      inbox = before; // wapas
      unreadCount = before.where((n) => !n.read).length;
      _notify();
    }
  }

  Future<void> markAllRead() async {
    for (final n in inbox.where((n) => !n.read).toList()) {
      await markRead(n.id);
    }
  }
}

/// Catalog food ka snack (backend grams se nutrition nikalta hai)
class SnackFood {
  const SnackFood(this.foodId, this.grams);
  final String foodId;
  final double grams;
}

/// Apna snack, jab catalog mein na mile
class CustomSnack {
  const CustomSnack(
      {required this.name,
      required this.calories,
      this.protein = 0,
      this.carbs = 0,
      this.fat = 0});
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
}
