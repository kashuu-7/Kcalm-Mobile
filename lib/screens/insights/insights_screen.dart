import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  bool _week = true;
  int? _selected;

  List<({String label, int value, bool today})> _data(int target, int todayKcal) {
    final now = DateTime.now();
    if (_week) {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      return List.generate(7, (i) {
        final d = monday.add(Duration(days: i));
        final isToday = d.day == now.day && d.month == now.month;
        final future = d.isAfter(now) && !isToday;
        final v = isToday ? todayKcal : future ? 0 : (target * (0.88 + ((math.sin(i * 12.9) + 1) / 2) * 0.18)).round();
        return (label: DateFormat('E').format(d).substring(0, 1), value: v, today: isToday);
      });
    }
    return List.generate(30, (i) {
      final d = now.subtract(Duration(days: 29 - i));
      final isToday = i == 29;
      final v = isToday ? todayKcal : (target * (0.86 + ((math.sin(i * 7.3) + 1) / 2) * 0.22)).round();
      return (label: i % 7 == 0 ? '${d.day}' : '', value: v, today: isToday);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.targets;
    final data = _data(t.kcal, s.consumed.kcal);
    final past = data.where((d) => d.value > 0 && !d.today).toList();
    final avg = past.isEmpty ? 0 : past.fold<int>(0, (a, d) => a + d.value) ~/ past.length;
    final onTarget = past.where((d) => (d.value - t.kcal).abs() / t.kcal <= 0.05).length;
    final sel = _selected != null && _selected! < data.length ? data[_selected!] : null;

    return SafeArea(
      bottom: false,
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
            Text(sel == null ? 'Average intake' : (sel.today ? 'Today so far' : 'Selected day'), style: KText.body(12.5, color: KColors.ink2)),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmt(sel?.value ?? avg), style: KText.display(32)),
              Padding(padding: const EdgeInsets.only(bottom: 5, left: 6), child: Text('kcal / day', style: KText.body(13, color: KColors.ink2))),
              const Spacer(),
              Pill('$onTarget of ${past.length} days on target', bg: KColors.greenSoft, fg: KColors.action),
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
                    key: ValueKey(_week),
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
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _kpi(.78, 'Weekly goal', KColors.green, KColors.greenSoft),
          const SizedBox(width: 8),
          _kpi(.92, 'On calories', KColors.fat, KColors.peach),
          const SizedBox(width: 8),
          _kpi(.85, 'Macro balance', KColors.carbs, KColors.sky),
        ]),
        const SizedBox(height: 14),
        KCard(
          radius: 26,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('Weight', style: KText.body(15, weight: FontWeight.w600))), Text('Last 8 weeks', style: KText.body(12, color: KColors.ink3))]),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${s.profile.weightKg.toStringAsFixed(1)} kg', style: KText.display(30)),
              const SizedBox(width: 8),
              const Padding(padding: EdgeInsets.only(bottom: 5), child: Pill('steady · ±0.4 kg', bg: KColors.greenSoft, fg: KColors.action)),
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: 130,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutCubic,
                builder: (_, a, __) => CustomPaint(
                  size: Size.infinite,
                  painter: _LinePainter(
                    values: [-.2, -.35, .25, 0, .4, -.25, .05, 0].map((d) => s.profile.weightKg + d).toList(),
                    progress: a,
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        KCard(
          radius: 26,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Habits this week', style: KText.body(15, weight: FontWeight.w600)),
            const SizedBox(height: 12),
            _habitGrid(),
          ]),
        ),
        const SizedBox(height: 14),
        KCard(
          radius: 26,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Achievements', style: KText.body(15, weight: FontWeight.w600)),
            const SizedBox(height: 12),
            Row(children: [
              _badge('13', 'Day streak', KColors.greenSoft, KColors.action),
              _badge('42', 'Meals cooked', KColors.butter, KColors.butterInk),
              _badge('6', 'Protein days', KColors.sky, KColors.skyInk),
              _badge('30', 'Next badge', KColors.white, KColors.ink3, locked: true),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), gradient: const LinearGradient(colors: [KColors.greenSoft, KColors.lavender])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const MonoLabel('Insight', color: KColors.action),
            const SizedBox(height: 6),
            Text('You hit protein on the days you cooked lunch. Keep lunch on the plan for Thursday and Friday.', style: KText.body(15)),
          ]),
        ),
      ]),
    );
  }

  Widget _legend(Color c, String label, {bool line = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: line ? 14 : 10, height: line ? 2 : 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: KText.body(11.5, color: KColors.ink2)),
      ]);

  Widget _kpi(double v, String label, Color c, Color track) => Expanded(
        child: KCard(
          padding: const EdgeInsets.all(12),
          radius: 20,
          child: Column(children: [
            RingProgress(value: v, size: 58, stroke: 7, color: c, track: track, child: Text('${(v * 100).round()}%', style: KText.mono(11, color: KColors.ink, spacing: 0))),
            const SizedBox(height: 8),
            Text(label, style: KText.body(11.5, color: KColors.ink2), textAlign: TextAlign.center),
          ]),
        ),
      );

  Widget _badge(String n, String label, Color bg, Color fg, {bool locked = false}) => Expanded(
        child: Column(children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: locked ? Border.all(color: KColors.line2, width: 1.5) : null),
            child: Text(n, style: KText.display(17, color: fg)),
          ),
          const SizedBox(height: 6),
          Text(label, style: KText.body(11.5, color: locked ? KColors.ink3 : KColors.ink), textAlign: TextAlign.center),
        ]),
      );

  Widget _habitGrid() {
    const levels = [Color(0xFFEEF2EE), Color(0xFFA9D7B2), KColors.green];
    final todayIdx = DateTime.now().weekday - 1;
    final rows = {
      'Water': [2, 2, 1, 2, 1, 2, 2],
      'Steps': [1, 2, 1, 1, 2, 2, 1],
      'Sleep': [2, 1, 2, 2, 2, 1, 2],
      'Veggies': [2, 2, 1, 2, 2, 1, 1],
    };
    return Column(children: [
      Row(children: [
        const SizedBox(width: 74),
        ...'MTWTFSS'.split('').asMap().entries.map((e) => Expanded(child: Text(e.value, textAlign: TextAlign.center, style: KText.mono(10, color: e.key == todayIdx ? KColors.ink : KColors.ink3, spacing: 0)))),
      ]),
      const SizedBox(height: 6),
      ...rows.entries.map((r) => Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(children: [
              SizedBox(width: 74, child: Text(r.key, style: KText.body(12))),
              ...List.generate(7, (i) => Expanded(
                    child: Tooltip(
                      message: '${r.key}: ${i > todayIdx ? 'upcoming' : ['missed', 'partly', 'done'][r.value[i]]}',
                      child: Container(
                        height: 26,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(color: i > todayIdx ? const Color(0xFFF6F8F6) : levels[r.value[i]], borderRadius: BorderRadius.circular(7)),
                      ),
                    ),
                  )),
            ]),
          )),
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
