import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'swap_sheet.dart';

class MealDetailScreen extends StatefulWidget {
  const MealDetailScreen({super.key, required this.mealId});
  final String mealId;
  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
  bool _fav = false;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final m = meals[widget.mealId]!;
    final mac = s.scaled(m);
    final t = s.targets;
    final slotKey = s.slotOfMeal(m.id);
    final slot = slotKey == null ? null : slotFor(slotKey);
    final eatenFrac = (s.consumed.kcal / t.kcal).clamp(0.0, 1.0);
    final mealFrac = (mac.kcal / t.kcal).clamp(0.0, 1.0 - eatenFrac);
    final have = s.groceryItems.map((i) => i.name.toLowerCase()).toSet();

    return Scaffold(
      backgroundColor: KColors.white,
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Container(
              height: 330,
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [KColors.peach, KColors.ground, KColors.greenSoft]),
              ),
              child: SafeArea(
                bottom: false,
                child: Stack(children: [
                  Center(child: RotationTransition(turns: _spin, child: PlateArt(palette: m.palette, size: 230, label: m.name))),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      const BackCircle(),
                      const Spacer(),
                      RoundIconButton(_fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, tooltip: _fav ? 'Remove from favorites' : 'Save to favorites', fg: KColors.rose, onTap: () => setState(() => _fav = !_fav)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -26),
              child: Container(
                decoration: const BoxDecoration(color: KColors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (slot != null) MonoLabel('${slot.label} · ${slot.time}'),
                  const SizedBox(height: 6),
                  Text(m.name, style: KText.display(28)),
                  const SizedBox(height: 8),
                  Text(m.description, style: KText.body(14.5, color: KColors.ink2)),
                  const SizedBox(height: 16),
                  Row(children: [
                    _chip(Icons.schedule_rounded, '${m.minutes} min'),
                    const SizedBox(width: 8),
                    _chip(Icons.restaurant_menu_rounded, m.difficulty),
                    const SizedBox(width: 8),
                    _chip(Icons.tune_rounded, '${s.portion().toStringAsFixed(2)}× portion'),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    _macro('${mac.kcal}', 'kcal', KColors.peach),
                    _macro('${mac.protein}g', 'protein', KColors.greenSoft),
                    _macro('${mac.carbs}g', 'carbs', KColors.sky),
                    _macro('${mac.fat}g', 'fat', KColors.butter),
                  ]),
                  const SizedBox(height: 16),
                  KCard(
                    padding: const EdgeInsets.all(16),
                    radius: 20,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text('How it fits your day', style: KText.body(14, weight: FontWeight.w600))), Text('On track', style: KText.body(13, color: KColors.action))]),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 10,
                          child: Row(children: [
                            Expanded(flex: (eatenFrac * 1000).round() + 1, child: Container(color: const Color(0xFFA9D7B2))),
                            Expanded(flex: (mealFrac * 1000).round() + 1, child: Container(color: KColors.green)),
                            Expanded(flex: ((1 - eatenFrac - mealFrac) * 1000).round() + 1, child: Container(color: KColors.surface2)),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 14, children: [
                        Text('Eaten ${(eatenFrac * 100).round()}%', style: KText.body(12, color: KColors.ink2)),
                        Text('This meal ${(mealFrac * 100).round()}%', style: KText.body(12, color: KColors.action, weight: FontWeight.w500)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: Text('Ingredients', style: KText.display(19))),
                    TextButton(
                      onPressed: () {
                        final n = s.addMissingIngredients(m);
                        showToast(context, n == 0 ? 'Everything is already on your list.' : '$n ingredient${n == 1 ? '' : 's'} added to your grocery list.');
                      },
                      child: Text('Add missing to list', style: KText.body(13, color: KColors.action, weight: FontWeight.w500)),
                    ),
                  ]),
                  ...m.ingredients.map((g) {
                    final inList = have.contains(g.name.toLowerCase());
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                      child: Row(children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: inList ? KColors.green : KColors.fat)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(g.name, style: KText.body(14.5))),
                        Text(g.amountFor(1), style: KText.mono(12.5, color: KColors.ink2, spacing: 0)),
                      ]),
                    );
                  }),
                ]),
              ),
            ),
          ),
        ]),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.of(context).padding.bottom),
            decoration: const BoxDecoration(color: Color(0xF2FFFFFF), border: Border(top: BorderSide(color: KColors.line))),
            child: Row(children: [
              if (slotKey != null) ...[
                SecondaryButton('Swap', icon: Icons.swap_horiz_rounded, expand: false, height: 56, onPressed: () => showSwapSheet(context, slotKey)),
                const SizedBox(width: 10),
              ],
              Expanded(child: PrimaryButton('Start cooking', icon: Icons.play_arrow_rounded, onPressed: () => Navigator.of(context).pushNamed('/cook', arguments: m.id))),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _chip(IconData icon, String text) => Expanded(
        child: Container(
          height: 40,
          decoration: BoxDecoration(color: KColors.ground, borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 15, color: KColors.ink2),
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: KText.body(12.5), overflow: TextOverflow.ellipsis)),
          ]),
        ),
      );

  Widget _macro(String v, String label, Color bg) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [Text(v, style: KText.display(20)), Text(label, style: KText.body(11.5, color: KColors.ink2))]),
        ),
      );
}
