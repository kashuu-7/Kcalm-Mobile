import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  double _y(double phase) => math.sin((_bob.value + phase) * math.pi * 2) * 7;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.white,
      body: Stack(children: [
        Positioned(top: -90, left: -130, child: _glow(const Color(0x73B0E2BC), 380)),
        Positioned(top: 210, right: -150, child: _glow(const Color(0x73FFCDB9), 340)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const _LogoDot(),
                const SizedBox(width: 10),
                Text('Kcalm', style: KText.display(22, weight: FontWeight.w700)),
              ]),
              Expanded(
                child: AnimatedBuilder(
                  animation: _bob,
                  builder: (context, _) => SizedBox.expand(child: Stack(children: [
                    const Center(child: PlateArt(palette: [Color(0xFFF2C27B), Color(0xFFCDEBC9), Color(0xFFFFE7A3)], size: 220, label: 'A balanced plate')),
                    Positioned(left: 0, top: 40 + _y(0), child: _floatCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const MonoLabel('Daily target'),
                      Text.rich(TextSpan(children: [TextSpan(text: '2,280 ', style: KText.display(24)), TextSpan(text: 'kcal', style: KText.body(12, color: KColors.ink3))])),
                    ]))),
                    Positioned(right: 0, top: 150 + _y(.33), child: _floatCard(Row(mainAxisSize: MainAxisSize.min, children: [
                      const RingProgress(value: .72, size: 40, stroke: 6, color: KColors.protein),
                      const SizedBox(width: 10),
                      Text.rich(TextSpan(children: [TextSpan(text: 'Protein\n', style: KText.body(12, color: KColors.ink2)), TextSpan(text: '101 / 140 g', style: KText.body(15, weight: FontWeight.w600))])),
                    ]))),
                    Positioned(left: 24, bottom: 20 + _y(.66), child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: KColors.action, borderRadius: BorderRadius.circular(16)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.schedule_rounded, size: 16, color: KColors.white),
                        const SizedBox(width: 8),
                        Text('Lunch ready in 15 min', style: KText.body(13, color: KColors.white)),
                      ]),
                    )),
                  ])),
                ),
              ),
              const AccentTitle('A healthier you, without the', 'guesswork.', size: 42),
              const SizedBox(height: 12),
              Text('Your daily plan, built to your numbers, with recipes that walk you through every step.', style: KText.body(16, color: KColors.ink2)),
              const SizedBox(height: 28),
              PrimaryButton('Get started free', icon: Icons.arrow_forward_rounded, onPressed: () => Navigator.of(context).pushNamed('/sign-up')),
              const SizedBox(height: 12),
              SecondaryButton('I already have an account', onPressed: () => Navigator.of(context).pushNamed('/login')),
              const SizedBox(height: 10),
              Center(child: Text('Free 14-day calibration · No card needed', style: KText.body(12, color: KColors.ink3))),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _glow(Color c, double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c, c.withAlpha(0)])),
        ),
      );

  Widget _floatCard(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xEBFFFFFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: KColors.line),
          boxShadow: const [BoxShadow(color: Color(0x401D2A22), blurRadius: 34, offset: Offset(0, 16), spreadRadius: -18)],
        ),
        child: child,
      );
}

class _LogoDot extends StatefulWidget {
  const _LogoDot();
  @override
  State<_LogoDot> createState() => _LogoDotState();
}

class _LogoDotState extends State<_LogoDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _c,
      child: Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(colors: [KColors.green, Color(0xFFF2D98A), KColors.fat, KColors.green]),
        ),
      ),
    );
  }
}
