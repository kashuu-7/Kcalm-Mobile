import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/profile_sync.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class LifestyleScreen extends StatelessWidget {
  const LifestyleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = state.profile;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
          if (state.onboarded) const Align(alignment: Alignment.centerLeft, child: BackCircle()) else const OnboardingHeader(step: 2, partial: true),
          const SizedBox(height: 26),
          const AccentTitle('How do you', 'live & move?'),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: Text('Weekly activity', style: KText.body(15, weight: FontWeight.w600))),
            const Pill('Sets your burn', bg: KColors.greenSoft, fg: KColors.action),
          ]),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: Activity.values.map((a) {
              final on = p.activity == a;
              return _OptionCard(
                selected: on,
                onTap: () => state.updateProfile((x) => x.activity = a),
                badge: a == Activity.moderate ? 'Popular' : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text(a.label, style: KText.body(15, weight: FontWeight.w600))), _Radio(on)]),
                  const SizedBox(height: 2),
                  Text(a.description, style: KText.body(12.5, color: KColors.ink2)),
                  const Spacer(),
                  Text('${a.multiplier}× burn', style: KText.mono(11, color: KColors.ink2, spacing: 0)),
                ]),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          Text('Main goal', style: KText.body(15, weight: FontWeight.w600)),
          const SizedBox(height: 10),
          ...Goal.values.map((g) {
            final on = p.goal == g;
            final tint = {Goal.lose: KColors.peach, Goal.maintain: KColors.sky, Goal.build: KColors.greenSoft}[g]!;
            final adj = g.adjustment > 0 ? '+${g.adjustment}' : g.adjustment == 0 ? '±0' : '−${-g.adjustment}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionCard(
                selected: on,
                onTap: () => state.updateProfile((x) => x.goal = g),
                child: Row(children: [
                  Container(width: 40, height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)), child: Text(adj, style: KText.mono(11, color: KColors.ink, spacing: 0))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.label, style: KText.body(15, weight: FontWeight.w600)),
                    Text(g.description, style: KText.body(12.5, color: KColors.ink2)),
                  ])),
                  _Radio(on),
                ]),
              ),
            );
          }),
          const SizedBox(height: 20),
          PrimaryButton(state.onboarded ? 'Save' : 'Continue', onPressed: () async {
            if (state.onboarded) {
              if (!await saveProfileEdits(context)) return;
              if (!context.mounted) return;
              showToast(context, 'Saved. Your target is now ${fmt(state.targets.kcal)} kcal.');
              Navigator.of(context).maybePop();
            } else {
              Navigator.of(context).pushNamed('/preferences');
            }
          }),
        ]),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.selected, required this.onTap, required this.child, this.badge});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: selected ? KColors.greenSoft : KColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? KColors.green : KColors.line2, width: 1.5),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
        if (badge != null)
          Positioned(top: -9, right: 12, child: Pill(badge!, bg: KColors.green, fg: KColors.white)),
      ]),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio(this.on);
  final bool on;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: on ? KColors.green : KColors.line2, width: on ? 6 : 1.5),
          color: KColors.white,
        ),
      );
}
