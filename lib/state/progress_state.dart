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
    achievements = const [];
    statsError = false;
    weights = const [];
    weightError = false;
    habitValues = const {};
    habitError = false;
    loaded = false;
    loading = false;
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
