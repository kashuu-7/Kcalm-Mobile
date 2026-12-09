import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/profile_sync.dart';
import '../../core/api_client.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});

  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Screen khulte hi backend se asli targets mangwao
    WidgetsBinding.instance.addPostFrameCallback((_) => _preview());
  }

  Future<void> _preview() async {
    final state = context.read<AppState>();
    final profileSync = context.read<ProfileSync>();
    try {
      final t = await profileSync.previewTargets(state.profile);
      if (mounted) state.setRemoteTargets(t);
    } on ApiException {
      // Backend na mile to phone ka hisaab dikhta rahega
    }
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final profileSync = context.read<ProfileSync>();
    final wasOnboarded = state.onboarded;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await profileSync.save(state); // profile backend par
      state.setRemoteTargets(await profileSync.savedTargets());
      state.completeOnboarding();
      state.loadMealPlanForDate(DateTime.now(), force: true); // naya plan banao
      if (!mounted) return;
      if (wasOnboarded) {
        showToast(context, 'Targets updated: ${fmt(state.targets.kcal)} kcal a day.');
        Navigator.of(context).maybePop();
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = state.profile;
    final t = state.targets;
    final kP = t.protein * 4, kC = t.carbs * 4, kF = t.fat * 9;
    final total = (kP + kC + kF).clamp(1, 100000);
    int pct(int k) => (k / total * 100).round();
    final weeks = ((p.targetWeightKg - p.weightKg).abs() / 0.25).round().clamp(4, 104);
    final adj = t.kcal - t.tdee; // goal ka farq (backend ke numbers se)

    Widget line(String a, String b, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(a, style: KText.body(14, color: strong ? KColors.action : KColors.ink2, weight: strong ? FontWeight.w600 : FontWeight.w400))),
            Text(b, style: KText.body(14, color: strong ? KColors.action : KColors.ink, weight: strong ? FontWeight.w600 : FontWeight.w500)),
          ]),
        );

    Widget macro(String name, int g, int kcal, Color tint, Color ink) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: KText.body(12, color: ink)),
              Text.rich(TextSpan(children: [TextSpan(text: '$g', style: KText.display(26)), TextSpan(text: ' g', style: KText.body(12, color: KColors.ink2))])),
              Text('${pct(kcal)}%', style: KText.mono(11, color: KColors.ink2, spacing: 0)),
            ]),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
          const OnboardingHeader(step: 3),
          const SizedBox(height: 22),
          const AccentTitle('Your daily', 'targets.'),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: KColors.greenSoft2),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [KColors.greenSoft, KColors.white]),
            ),
            child: Column(children: [
              const MonoLabel('Eat each day', color: KColors.action),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: t.kcal.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Text.rich(TextSpan(children: [TextSpan(text: fmt(v), style: KText.display(58)), TextSpan(text: ' kcal', style: KText.body(16, color: KColors.ink2))])),
              ),
              const SizedBox(height: 6),
              Text(
                p.goal == Goal.maintain ? 'Holds you steady at ${p.weightKg.toStringAsFixed(0)} kg.' : 'Reaches ${p.targetWeightKg.toStringAsFixed(0)} kg in about $weeks weeks.',
                textAlign: TextAlign.center,
                style: KText.body(13, color: KColors.ink2),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          KCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('How we got there', style: KText.body(14, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              line('Resting burn (BMR)', fmt(t.bmr)),
              line('Daily activity · ${p.activity.label.toLowerCase()}', '+ ${fmt(t.activeBurn)}'),
              line('Digesting food', '+ ${fmt(t.tef)}'),
              const Divider(color: KColors.line),
              line('Total burn', fmt(t.tdee), strong: true),
              line('Goal · ${p.goal.label.toLowerCase()}', adj == 0 ? '±0' : (adj > 0 ? '+ $adj' : '− ${-adj}')),
            ]),
          ),
          const SizedBox(height: 14),
          KCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('Macros', style: KText.body(14, weight: FontWeight.w600))), const Pill('Editable')]),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 10,
                  child: Row(children: [
                    Expanded(flex: kP, child: Container(color: KColors.protein)),
                    const SizedBox(width: 2),
                    Expanded(flex: kC < 1 ? 1 : kC, child: Container(color: KColors.carbs)),
                    const SizedBox(width: 2),
                    Expanded(flex: kF, child: Container(color: KColors.fat)),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                macro('Protein', t.protein, kP, KColors.greenSoft, KColors.action),
                const SizedBox(width: 8),
                macro('Carbs', t.carbs, kC, KColors.sky, KColors.skyInk),
                const SizedBox(width: 8),
                macro('Fat', t.fat, kF, KColors.peach, KColors.peachInk),
              ]),
              const SizedBox(height: 12),
              if (state.targetsFromServer)
                // Backend ke macros asli plan me lagte hain, is liye slider nahi
                Row(children: [
                  Text('Protein / kg', style: KText.body(13)),
                  const Spacer(),
                  Text('${(t.protein / p.weightKg).toStringAsFixed(1)} g', style: KText.mono(13, color: KColors.ink, spacing: 0)),
                ])
              else
                Row(children: [
                  Text('Protein / kg', style: KText.body(13)),
                  Expanded(
                    child: Slider(
                      value: p.proteinPerKg,
                      min: 1.2,
                      max: 2.6,
                      divisions: 14,
                      label: '${p.proteinPerKg.toStringAsFixed(1)} g',
                      onChanged: (v) => state.updateProfile((x) => x.proteinPerKg = double.parse(v.toStringAsFixed(1))),
                    ),
                  ),
                  Text('${p.proteinPerKg.toStringAsFixed(1)} g', style: KText.mono(13, color: KColors.ink, spacing: 0)),
                ]),
            ]),
          ),
          const SizedBox(height: 14),
          KCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Daily micronutrients', style: KText.body(14, weight: FontWeight.w600)),
              const SizedBox(height: 12),
              const MicroGrid(),
            ]),
          ),
          const SizedBox(height: 22),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, textAlign: TextAlign.center, style: KText.body(13, color: KColors.roseInk)),
            ),
          PrimaryButton(
            _busy ? 'Saving…' : (state.onboarded ? 'Save targets' : 'Build my meal plan'),
            icon: Icons.arrow_forward_rounded,
            onPressed: _busy ? null : _save,
          ),
        ]),
      ),
    );
  }
}

/// Four micronutrient tiles, shared by Targets and Home.
class MicroGrid extends StatelessWidget {
  const MicroGrid({super.key, this.progress});
  final List<double>? progress;

  @override
  Widget build(BuildContext context) {
    final male = context.select<AppState, bool>((s) => s.profile.sex == Sex.male);
    final tiles = [
      ('Vitamin D3', '2,000 IU', KColors.butter, const Color(0xFFD9A929), Icons.wb_sunny_outlined),
      ('Calcium', '1,000 mg', KColors.sky, KColors.carbs, Icons.water_drop_outlined),
      ('Iron', male ? '8 mg' : '18 mg', KColors.blush, KColors.rose, Icons.favorite_border_rounded),
      ('Fiber', male ? '38 g' : '25 g', KColors.greenSoft, KColors.green, Icons.eco_outlined),
    ];
    return GridView(
      shrinkWrap: true,
      padding: EdgeInsets.zero, // tab bar ki jagah yahan jama na ho
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: progress == null ? 68 : 80, // fixed unchai, text bahar na nikle
      ),
      children: [
        for (var i = 0; i < tiles.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: tiles[i].$3, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(tiles[i].$5, size: 18, color: tiles[i].$4),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(tiles[i].$1, style: KText.body(12, color: KColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(tiles[i].$2, style: KText.body(15, weight: FontWeight.w600)),
                  if (progress != null) ...[const SizedBox(height: 4), MacroBar(value: progress![i], color: tiles[i].$4, height: 4, track: const Color(0xCCFFFFFF))],
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}
