import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/backend_nutrition.dart';
import '../../models/meal_plan.dart';
import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Boss ka "Meal done" design, asli data ke saath.
/// kcal left / protein: plan ke log kiye meals + snacks. "days logged": pichle 30 din
/// (backend mein streak nahi, is liye ye). Up next: plan ka agla bina log kiya meal.
class BackendRecipeDoneScreen extends StatefulWidget {
  const BackendRecipeDoneScreen(
      {super.key, required this.meal, required this.logged});
  final MealPlanMeal meal;
  final bool logged; // false = pakaya to, par log nahi ho saka

  @override
  State<BackendRecipeDoneScreen> createState() =>
      _BackendRecipeDoneScreenState();
}

class _BackendRecipeDoneScreenState extends State<BackendRecipeDoneScreen>
    with TickerProviderStateMixin {
  late final AnimationController _confetti =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..repeat();
  late final AnimationController _pop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700))
    ..forward();

  @override
  void initState() {
    super.initState();
    // "days logged" aaj ke log ke baad taaza
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ProgressState>().loadProgress(force: true);
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    _pop.dispose();
    super.dispose();
  }

  static List<Color> _palette(String type) {
    final t = type.toLowerCase();
    if (t.contains('breakfast')) {
      return const [Color(0xFFF7C9B4), Color(0xFFFFE8C9)];
    }
    if (t.contains('snack')) {
      return const [Color(0xFFCFE9C8), Color(0xFFE7F4D9)];
    }
    return const [Color(0xFFD7D0F2), Color(0xFFF0EDFD)];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.watch<ProgressState>();
    final m = widget.meal;
    final t = s.targets;
    final eaten = EatenToday.of(s, p);
    final next = s.backendNextMeal;
    final days = p.loggedDays30;

    return Scaffold(
      backgroundColor: KColors.white,
      body: Stack(children: [
        Positioned.fill(
            child: IgnorePointer(
                child: AnimatedBuilder(
                    animation: _confetti,
                    builder: (_, __) => CustomPaint(
                        painter: _ConfettiPainter(_confetti.value))))),
        SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
              children: [
                Center(
                  child: ScaleTransition(
                    scale:
                        CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                    child: Stack(clipBehavior: Clip.none, children: [
                      _plate(m),
                      Positioned(
                        right: 4,
                        bottom: 12,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                              color: KColors.green,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: KColors.white, width: 4)),
                          child: const Icon(Icons.check_rounded,
                              color: KColors.white),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 24),
                const Center(
                    child: AccentTitle('Meal done,', 'nicely.', size: 34)),
                const SizedBox(height: 8),
                Center(
                    child: Text(
                        widget.logged
                            ? '${m.recipeName} is logged to today.'
                            : 'Cooking finished. Tap the tick on your plan to log ${m.recipeName}.',
                        textAlign: TextAlign.center,
                        style: KText.body(15, color: KColors.ink2))),
                const SizedBox(height: 22),
                Row(children: [
                  _stat(fmt(eaten.kcalLeft(t.kcal)), 'kcal left', KColors.peach),
                  _stat('${eaten.protein.round()}/${t.protein}g', 'protein',
                      KColors.greenSoft),
                  _stat(days == null ? '—' : '$days',
                      days == 1 ? 'day logged' : 'days logged', KColors.lavender),
                ]),
                const SizedBox(height: 24),
                PrimaryButton('Back to today',
                    onPressed: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil('/app', (_) => false)),
                const SizedBox(height: 10),
                if (next != null)
                  SecondaryButton(
                    'Up next: ${next.recipeName}${hhmmOf(next.scheduledTime) == null ? '' : ' at ${hhmmOf(next.scheduledTime)}'}',
                    onPressed: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil('/app', (_) => false,
                            arguments: 1),
                  ),
              ]),
        ),
      ]),
    );
  }

  Widget _plate(MealPlanMeal m) {
    final art =
        PlateArt(palette: _palette(m.mealType), size: 190, label: 'Finished ${m.recipeName}');
    final url = m.imageUrl;
    if (url == null || url.isEmpty) return art;
    return SizedBox(
      width: 190,
      height: 190,
      child: ClipOval(
          child: Image.network(url,
              fit: BoxFit.cover,
              semanticLabel: 'Finished ${m.recipeName}',
              errorBuilder: (_, __, ___) => art)),
    );
  }

  Widget _stat(String v, String label, Color bg) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
              color: bg, borderRadius: BorderRadius.circular(16)),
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
  static const _cols = [
    KColors.green,
    KColors.fat,
    Color(0xFFF2D98A),
    Color(0xFFC9BEF7),
    Color(0xFF9FD3A9)
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = .6 + rnd.nextDouble() * .8;
      final phase = rnd.nextDouble();
      final p = (t * speed + phase) % 1;
      final y = -20 + p * size.height * .55;
      final paint = Paint()
        ..color = _cols[i % _cols.length].withAlpha(((1 - p) * 255).round());
      canvas.save();
      canvas.translate(x + math.sin(p * 6 + i) * 12, y);
      canvas.rotate(p * 8 + i);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-4, -6, 8, 12), const Radius.circular(2)),
          paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
