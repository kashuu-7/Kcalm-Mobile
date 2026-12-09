import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../auth/profile_sync.dart';
import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

// Progress tab: sab numbers backend se (nutrition intake, insights, weight logs,
// daily metrics, steps, achievements). Jahan data nahi, wahan "—" ya khali bar.

class _Bar {
  const _Bar(this.label, this.value, this.today, this.future);
  final String label;
  final int value;
  final bool today;
  final bool future;
}

// Web ke Achievements jaise 4 badge; unlock aur progress backend se
class _HabitRow {
  const _HabitRow(this.key, this.label, this.unit);
  final String key;
  final String label;
  final String unit;
}

class _BadgeDef {
  const _BadgeDef(this.code, this.label, this.icon, this.bg, this.fg);
  final String code;
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
}

const _badges = <_BadgeDef>[
  _BadgeDef('nutrition_days_7', '7-day streak', Icons.eco_outlined, KColors.greenSoft, KColors.action),
  _BadgeDef('first_recipe_completed', 'First recipe', Icons.star_outline_rounded, KColors.butter, KColors.butterInk),
  _BadgeDef('habit_completions_7', '7 habits', Icons.track_changes_rounded, KColors.sky, KColors.skyInk),
  _BadgeDef('steps_10000', '10k steps', Icons.directions_walk_rounded, KColors.lavender, KColors.ink2),
];

String _n(num? v) => fmt((v ?? 0).round());

/// Backend ke insight ko seedhi zabaan mein (backend ka message fallback)
String _describe(InsightItem item) {
  final v = item.values;
  switch (item.code) {
    case 'recorded_nutrition':
      return 'On ${_n(v['logged_days'])} logged days you averaged ${_n(v['average_calories'])} kcal and ${_n(v['average_protein_g'])} g protein.';
    case 'nutrition_data_missing':
      return 'No meals or snacks were logged in the last 30 days. Log your meals to see your patterns here.';
    case 'recorded_steps':
      return 'You averaged ${_n(v['average_steps'])} steps a day across ${_n(v['logged_days'])} logged days.';
    case 'recorded_weight_change':
      final c = (v['change_kg'] ?? 0).toDouble();
      final sign = c > 0 ? '+' : (c < 0 ? '−' : '');
      return 'Weight change of $sign${c.abs().toStringAsFixed(1)} kg across ${_n(v['entries'])} weigh-ins.';
    case 'recorded_habit_completions':
      return '${_n(v['completions'])} habit completions recorded.';
  }
  return item.message;
}

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  bool _week = true;
  int? _selected;

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  List<_Bar> _data(Map<String, int> intake) {
    final today = _today;
    if (_week) {
      final monday = today.subtract(Duration(days: today.weekday - 1));
      return List.generate(7, (i) {
        final d = monday.add(Duration(days: i));
        final future = d.isAfter(today);
        final v = future ? 0 : (intake[ProgressState.day(d)] ?? 0);
        return _Bar(DateFormat('E').format(d).substring(0, 1), v, d == today, future);
      });
    }
    return List.generate(30, (i) {
      final d = today.subtract(Duration(days: 29 - i));
      return _Bar(i % 7 == 0 ? '${d.day}' : '', intake[ProgressState.day(d)] ?? 0, i == 29, false);
    });
  }

  Future<void> _logWeight(BuildContext context, double current) async {
    final p = context.read<ProgressState>();
    final ctrl = TextEditingController(text: current.toStringAsFixed(1));
    final kg = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("Today's weight", style: KText.display(20)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: 'kg'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.action),
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.').trim());
              if (v == null || v < 35 || v > 250) return;
              Navigator.of(ctx).pop(v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (kg == null) return;
    final err = await p.logWeight(kg);
    if (!context.mounted) return;
    if (err != null) {
      showToast(context, err);
      return;
    }

    // Log sirf history hai. Targets profile ke weight se bante hain: user se poochh ke update karo.
    final app = context.read<AppState>();
    if ((app.profile.weightKg - kg).abs() < 0.05) {
      showToast(context, 'Weight saved.');
      return;
    }
    final update = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Update your profile too?', style: KText.display(20)),
        content: Text(
          'Weight saved. Your profile still says ${app.profile.weightKg.toStringAsFixed(1)} kg. '
          'Update it to ${kg.toStringAsFixed(1)} kg so your daily targets are recalculated?',
          style: KText.body(14, color: KColors.ink2),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not now')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.action),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (update != true || !context.mounted) return;
    final previous = app.profile.weightKg;
    final before = app.targets.kcal;
    app.updateProfile((x) => x.weightKg = kg);
    final ok = await saveProfileEdits(context);
    if (!context.mounted) return;
    if (!ok) {
      app.updateProfile((x) => x.weightKg = previous); // backend ne nahi liya: wapas
      return;
    }
    final after = app.targets.kcal;
    showToast(context, after != before ? 'Profile updated. Daily target is now ${fmt(after)} kcal.' : 'Profile updated.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.watch<ProgressState>();
    final t = s.targets;
    final data = _data(p.intake);
    final past = data.where((d) => d.value > 0 && !d.today).toList();
    final avg = past.isEmpty ? 0 : past.fold<int>(0, (a, d) => a + d.value) ~/ past.length;
    final onTarget = past.where((d) => (d.value - t.kcal).abs() / t.kcal <= 0.05).length;
    final sel = _selected != null && _selected! < data.length ? data[_selected!] : null;
    final summary = p.summary;
    final todayBar = data.where((d) => d.today).firstOrNull;
    final anyData = data.any((d) => d.value > 0);
    // Pichle din ka data na ho lekin aaj ka ho: average ki jagah aaj dikhao
    final showToday = sel == null && past.isEmpty && (todayBar?.value ?? 0) > 0;
    final headline = sel != null
        ? fmt(sel.value)
        : showToday
            ? fmt(todayBar!.value)
            : (past.isEmpty ? '0' : fmt(avg));
    final headLabel = sel != null
        ? (sel.today ? 'Today so far' : 'Selected day')
        : (showToday ? 'Today so far' : 'Average intake');

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: KColors.action,
        onRefresh: () => p.loadProgress(force: true),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 130), children: [
          Row(children: [
            Expanded(child: Text('Progress', style: KText.display(30))),
            SegmentedButton<bool>(
              segments: const [ButtonSegment(value: true, label: Text('Week')), ButtonSegment(value: false, label: Text('Month'))],
              selected: {_week},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                _week = v.first;
                _selected = null;
              }),
              style: SegmentedButton.styleFrom(backgroundColor: KColors.surface2, selectedBackgroundColor: KColors.white, side: const BorderSide(color: KColors.line)),
            ),
          ]),
          const SizedBox(height: 16),
          KCard(
            radius: 26,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(headLabel, style: KText.body(12.5, color: KColors.ink2)),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(headline, style: KText.display(32)),
                Padding(padding: const EdgeInsets.only(bottom: 5, left: 6), child: Text('kcal / day', style: KText.body(13, color: KColors.ink2))),
                const Spacer(),
                if (past.isNotEmpty) Pill('$onTarget of ${past.length} days on target', bg: KColors.greenSoft, fg: KColors.action),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                height: 190,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    onTapDown: (d) {
                      final i = (d.localPosition.dx / box.maxWidth * data.length).floor().clamp(0, data.length - 1).toInt();
                      setState(() => _selected = _selected == i ? null : i);
                    },
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey('$_week-${p.loaded}'),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, a, __) => CustomPaint(
                        size: Size(box.maxWidth, 190),
                        painter: _BarsPainter(values: data.map((d) => d.value).toList(), labels: data.map((d) => d.label).toList(), todayIndex: data.indexWhere((d) => d.today), target: t.kcal, progress: a, selected: _selected),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 14, children: [
                _legend(const Color(0xFFBFE3C7), 'Within target'),
                _legend(const Color(0xFFF4C3AA), 'Over by 5%+'),
                _legend(KColors.green, 'Today'),
                _legend(KColors.fat, 'Target ${fmt(t.kcal)}', line: true),
              ]),
              if (p.intakeError) ...[
                const SizedBox(height: 8),
                Text("Couldn't load your meal logs. Pull down to try again.", style: KText.body(12, color: KColors.peachInk)),
              ] else if (p.loaded && !anyData) ...[
                const SizedBox(height: 8),
                Text('Log meals from your plan to fill this chart.', style: KText.body(12, color: KColors.ink3)),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          // Teeno card barabar height ke (lamba label do lines mein jaye tab bhi)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _kpi(summary?.daysLoggedPercent, 'Days logged', KColors.green, KColors.greenSoft),
              const SizedBox(width: 8),
              _kpi(summary?.calorieScore, 'On calories', KColors.fat, KColors.peach),
              const SizedBox(width: 8),
              _kpi(summary?.macroScore, 'Macro balance', KColors.carbs, KColors.sky),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text('Last 7 days', style: KText.body(11.5, color: KColors.ink3)),
          ),
          const SizedBox(height: 10),
          _weightCard(context, s, p),
          const SizedBox(height: 14),
          KCard(
            radius: 26,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Habits this week', style: KText.body(15, weight: FontWeight.w600)),
              const SizedBox(height: 12),
              if (p.habitError)
                Text("Couldn't load your habits. Pull down to try again.", style: KText.body(12.5, color: KColors.peachInk))
              else
                _habitGrid(p.habitValues),
            ]),
          ),
          const SizedBox(height: 14),
          KCard(
            radius: 26,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Achievements', style: KText.body(15, weight: FontWeight.w600)),
              const SizedBox(height: 12),
              Row(children: [
                for (final b in _badges) _badge(b, p.achievements.where((a) => a.code == b.code).firstOrNull),
              ]),
              if (p.statsError) ...[
                const SizedBox(height: 8),
                Text("Couldn't load achievements. Pull down to try again.", style: KText.body(12, color: KColors.peachInk)),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), gradient: const LinearGradient(colors: [KColors.greenSoft, KColors.lavender])),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const MonoLabel('Insight', color: KColors.action),
              const SizedBox(height: 6),
              Text(
                p.insights.isNotEmpty
                    ? _describe(p.insights.first)
                    : (p.loading ? 'Looking at your last 30 days…' : 'Log a few meals and Kcalm will spot your patterns here.'),
                style: KText.body(15),
              ),
              for (final extra in p.insights.skip(1).take(2)) ...[
                const SizedBox(height: 8),
                Text(_describe(extra), style: KText.body(13, color: KColors.ink2)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _weightCard(BuildContext context, AppState s, ProgressState p) {
    final pts = p.weights;
    final latest = pts.isNotEmpty ? pts.last.kg : s.profile.weightKg;
    String? trend;
    if (pts.length >= 2) {
      final c = pts.last.kg - pts.first.kg;
      trend = c.abs() < 0.3
          ? 'steady · ±${c.abs().toStringAsFixed(1)} kg'
          : '${c > 0 ? '+' : '−'}${c.abs().toStringAsFixed(1)} kg';
    }
    return KCard(
      radius: 26,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Weight', style: KText.body(15, weight: FontWeight.w600))),
          TextButton.icon(
            onPressed: () => _logWeight(context, latest),
            icon: const Icon(Icons.add_rounded, size: 16, color: KColors.action),
            label: Text('Log', style: KText.body(13, color: KColors.action)),
          ),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${latest.toStringAsFixed(1)} kg', style: KText.display(30)),
          const SizedBox(width: 8),
          if (trend != null)
            Padding(padding: const EdgeInsets.only(bottom: 5), child: Pill(trend, bg: KColors.greenSoft, fg: KColors.action)),
        ]),
        Text(pts.isEmpty ? 'From your profile' : 'Last 8 weeks · ${pts.length} weigh-in${pts.length == 1 ? '' : 's'}',
            style: KText.body(12, color: KColors.ink3)),
        const SizedBox(height: 10),
        if (p.weightError)
          Text("Couldn't load your weight history. Pull down to try again.", style: KText.body(12.5, color: KColors.peachInk))
        else if (pts.length < 2)
          Container(
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: KColors.ground, borderRadius: BorderRadius.circular(16)),
            child: Text('Log your weight a few times to see your trend.', style: KText.body(13, color: KColors.ink3)),
          )
        else
          SizedBox(
            height: 130,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(pts.length),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (_, a, __) => CustomPaint(
                size: Size.infinite,
                painter: _LinePainter(values: pts.map((w) => w.kg).toList(), progress: a),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _legend(Color c, String label, {bool line = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: line ? 14 : 10, height: line ? 2 : 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: KText.body(11.5, color: KColors.ink2)),
      ]);

  /// score 0–100 ya null (backend nikal nahi saka)
  Widget _kpi(double? score, String label, Color c, Color track) => Expanded(
        child: KCard(
          padding: const EdgeInsets.all(12),
          radius: 20,
          child: Column(children: [
            RingProgress(
              value: ((score ?? 0) / 100).clamp(0.0, 1.0).toDouble(),
              size: 58,
              stroke: 7,
              color: c,
              track: track,
              child: Text(score == null ? '—' : '${score.round()}%', style: KText.mono(11, color: KColors.ink, spacing: 0)),
            ),
            const SizedBox(height: 8),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: KText.body(11.5, color: KColors.ink2), textAlign: TextAlign.center),
          ]),
        ),
      );

  Widget _badge(_BadgeDef b, Achievement? a) {
    final unlocked = a?.unlocked ?? false;
    return Expanded(
      child: Tooltip(
        message: a == null ? b.label : '${a.name}: ${a.current} of ${a.target}',
        child: Column(children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: unlocked ? b.bg : KColors.surface2,
              shape: BoxShape.circle,
              border: unlocked ? null : Border.all(color: KColors.line2, width: 1.5),
            ),
            child: Icon(unlocked ? b.icon : Icons.lock_outline_rounded, color: unlocked ? b.fg : KColors.ink3, size: 22),
          ),
          const SizedBox(height: 6),
          Text(b.label, style: KText.body(11.5, color: unlocked ? KColors.ink : KColors.ink3), textAlign: TextAlign.center),
          if (a != null && !unlocked)
            Text('${fmt(a.current)}/${fmt(a.target)}', style: KText.mono(10, color: KColors.ink3, spacing: 0)),
        ]),
      ),
    );
  }

  Widget _habitGrid(Map<String, Map<String, double>> values) {
    const levels = [Color(0xFFEEF2EE), Color(0xFFA9D7B2), KColors.green];
    const rows = [
      _HabitRow('water', 'Water', 'glasses'),
      _HabitRow('steps', 'Steps', 'steps'),
      _HabitRow('sleep', 'Sleep', 'h'),
      _HabitRow('veg', 'Veggies', 'servings'),
    ];
    final today = _today;
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final todayIdx = today.weekday - 1;
    return Column(children: [
      Row(children: [
        const SizedBox(width: 74),
        ...'MTWTFSS'.split('').asMap().entries.map((e) => Expanded(child: Text(e.value, textAlign: TextAlign.center, style: KText.mono(10, color: e.key == todayIdx ? KColors.ink : KColors.ink3, spacing: 0)))),
      ]),
      const SizedBox(height: 6),
      ...rows.map((r) {
        final goal = habitGoals[r.key] ?? 1;
        final byDay = values[r.key] ?? const <String, double>{};
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(children: [
            SizedBox(width: 74, child: Text(r.label, style: KText.body(12))),
            ...List.generate(7, (i) {
              final date = ProgressState.day(monday.add(Duration(days: i)));
              final v = byDay[date];
              final level = v == null || v <= 0 ? 0 : (v >= goal ? 2 : 1);
              final upcoming = i > todayIdx;
              final tip = upcoming
                  ? '${r.label}: upcoming'
                  : (v == null ? '${r.label}: not logged' : '${r.label}: ${fmt(v.round())} of ${fmt(goal.round())} ${r.unit}');
              return Expanded(
                child: Tooltip(
                  message: tip,
                  child: Container(
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(color: upcoming ? const Color(0xFFF6F8F6) : levels[level], borderRadius: BorderRadius.circular(7)),
                  ),
                ),
              );
            }),
          ]),
        );
      }),
      const SizedBox(height: 4),
      Row(children: [
        _legend(levels[1], 'Partly'),
        const SizedBox(width: 14),
        _legend(levels[2], 'Goal met'),
      ]),
    ]);
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.values, required this.labels, required this.todayIndex, required this.target, required this.progress, required this.selected});
  final List<int> values;
  final List<String> labels;
  final int todayIndex;
  final int target;
  final double progress;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 18.0;
    final chartH = size.height - labelH;
    final maxV = math.max(target * 1.18, values.fold<int>(0, math.max).toDouble());
    final n = values.length;
    final slot = size.width / n;
    final gap = math.min(10.0, slot * 0.28);
    double y(num v) => chartH - (v / maxV) * chartH;

    canvas.drawLine(Offset(0, chartH), Offset(size.width, chartH), Paint()..color = KColors.line);
    for (var i = 0; i < n; i++) {
      final v = values[i];
      final x = i * slot + gap / 2;
      final w = slot - gap;
      final h = v == 0 ? 4.0 : (chartH - y(v)) * progress;
      final Color c;
      if (v == 0) {
        c = const Color(0xFFEEF2EE);
      } else if (i == todayIndex) {
        c = KColors.green;
      } else if (v > target * 1.05) {
        c = const Color(0xFFF4C3AA);
      } else {
        c = const Color(0xFFBFE3C7);
      }
      final paint = Paint()..color = (selected != null && selected != i) ? c.withAlpha(140) : c;
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, chartH - h, w, h), topLeft: Radius.circular(math.min(6, w / 2)), topRight: Radius.circular(math.min(6, w / 2))), paint);
      if (labels[i].isNotEmpty) {
        _text(canvas, labels[i], Offset(x + w / 2, chartH + 4), KText.mono(10, color: i == todayIndex ? KColors.ink : KColors.ink3, spacing: 0), center: true);
      }
    }
    // Dashed target line with label.
    final ty = y(target);
    final dash = Paint()
      ..color = KColors.fat
      ..strokeWidth = 1.5;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, ty), Offset(math.min(x + 4, size.width), ty), dash);
    }
    _text(canvas, fmt(target), Offset(size.width - 2, ty - 14), KText.mono(10, color: KColors.peachInk, spacing: 0), right: true);

    if (selected != null && selected! < n) {
      final i = selected!;
      final v = values[i];
      final label = v == 0 ? 'No data yet' : '${fmt(v)} kcal';
      final tp = TextPainter(text: TextSpan(text: label, style: KText.body(12, color: Colors.white, weight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
      final cx = (i + .5) * slot;
      final top = math.max(0.0, y(v) - tp.height - 18);
      final left = (cx - tp.width / 2 - 8).clamp(0.0, size.width - tp.width - 16).toDouble();
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, top, tp.width + 16, tp.height + 10), const Radius.circular(8)), Paint()..color = KColors.ink);
      tp.paint(canvas, Offset(left + 8, top + 5));
    }
  }

  void _text(Canvas canvas, String s, Offset at, TextStyle style, {bool center = false, bool right = false}) {
    final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout();
    var dx = at.dx;
    if (center) dx -= tp.width / 2;
    if (right) dx -= tp.width;
    tp.paint(canvas, Offset(dx, at.dy));
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.progress != progress || old.selected != selected || old.values != values;
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.progress});
  final List<double> values;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final mn = values.reduce(math.min) - .5, mx = values.reduce(math.max) + .5;
    const left = 34.0;
    double x(int i) => left + (size.width - left - 8) * i / (values.length - 1);
    double y(double v) => 8 + (size.height - 16) * (1 - (v - mn) / (mx - mn));

    final grid = Paint()..color = KColors.line;
    for (final v in [mn + .5, (mn + mx) / 2, mx - .5]) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), grid);
      final tp = TextPainter(text: TextSpan(text: v.toStringAsFixed(1), style: KText.mono(9, spacing: 0)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y(v) - tp.height / 2));
    }

    final path = Path()..moveTo(x(0), y(values[0]));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(x(i), y(values[i]));
    }
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress);

    final area = Path.from(path)
      ..lineTo(x(values.length - 1), size.height)
      ..lineTo(x(0), size.height)
      ..close();
    canvas.drawPath(area, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [KColors.green.withAlpha((56 * progress).round()), KColors.green.withAlpha(0)]).createShader(Offset.zero & size));
    canvas.drawPath(drawn, Paint()
      ..color = KColors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round);
    if (progress > .98) {
      final end = Offset(x(values.length - 1), y(values.last));
      canvas.drawCircle(end, 6, Paint()..color = Colors.white);
      canvas.drawCircle(end, 4.5, Paint()..color = KColors.green);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.progress != progress;
}
