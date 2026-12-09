import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class RecipeDoneScreen extends StatefulWidget {
  const RecipeDoneScreen({super.key, required this.mealId});
  final String mealId;
  @override
  State<RecipeDoneScreen> createState() => _RecipeDoneScreenState();
}

class _RecipeDoneScreenState extends State<RecipeDoneScreen> with TickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
  final Set<String> _tags = {'Just right'};

  @override
  void dispose() {
    _confetti.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final m = meals[widget.mealId]!;
    final c = s.consumed;
    final t = s.targets;
    final rating = s.ratings[m.id] ?? 0;
    final slotKey = s.nextSlotKey;

    return Scaffold(
      backgroundColor: KColors.white,
      body: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(animation: _confetti, builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_confetti.value))))),
        SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(22, 30, 22, 24), children: [
            Center(
              child: ScaleTransition(
                scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                child: Stack(clipBehavior: Clip.none, children: [
                  PlateArt(palette: m.palette, size: 190, label: 'Finished ${m.name}'),
                  Positioned(
                    right: 4,
                    bottom: 12,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: KColors.green, shape: BoxShape.circle, border: Border.all(color: KColors.white, width: 4)),
                      child: const Icon(Icons.check_rounded, color: KColors.white),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 24),
            const Center(child: AccentTitle('Meal done,', 'nicely.', size: 34)),
            const SizedBox(height: 8),
            Center(child: Text('${m.name} is logged to today.', textAlign: TextAlign.center, style: KText.body(15, color: KColors.ink2))),
            const SizedBox(height: 22),
            Row(children: [
              _stat(fmt(s.remaining), 'kcal left', KColors.peach),
              _stat('${c.protein}/${t.protein}g', 'protein', KColors.greenSoft),
              _stat('13', 'day streak', KColors.lavender),
            ]),
            const SizedBox(height: 20),
            KCard(
              child: Column(children: [
                Text('How was it?', style: KText.body(15, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (i) {
                  final n = i + 1;
                  return IconButton(
                    tooltip: '$n star${n > 1 ? 's' : ''}',
                    iconSize: 32,
                    onPressed: () => s.rate(m.id, n),
                    icon: Icon(Icons.star_rounded, color: n <= rating ? const Color(0xFFE8B13A) : const Color(0xFFE3E8E3)),
                  );
                })),
                Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: ['Just right', 'Make it again', 'Too long', 'Too bland']
                    .map((k) => SelectChip(label: k, selected: _tags.contains(k), onTap: () => setState(() => _tags.contains(k) ? _tags.remove(k) : _tags.add(k))))
                    .toList()),
              ]),
            ),
            const SizedBox(height: 24),
            PrimaryButton('Back to today', onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false)),
            const SizedBox(height: 10),
            if (slotKey != null)
              SecondaryButton(
                'Up next: ${meals[s.plan[slotKey]]!.name} at ${slotFor(slotKey).time}',
                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false, arguments: 1),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _stat(String v, String label, Color bg) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            FittedBox(child: Text(v, style: KText.display(20))),
            Text(label, style: KText.body(12, color: KColors.ink2)),
          ]),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  static const _cols = [KColors.green, KColors.fat, Color(0xFFF2D98A), Color(0xFFC9BEF7), Color(0xFF9FD3A9)];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = .6 + rnd.nextDouble() * .8;
      final phase = rnd.nextDouble();
      final p = (t * speed + phase) % 1;
      final y = -20 + p * size.height * .55;
      final paint = Paint()..color = _cols[i % _cols.length].withAlpha(((1 - p) * 255).round());
      canvas.save();
      canvas.translate(x + math.sin(p * 6 + i) * 12, y);
      canvas.rotate(p * 8 + i);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -6, 8, 12), const Radius.circular(2)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
