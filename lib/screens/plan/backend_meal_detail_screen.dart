import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/backend_nutrition.dart';
import '../../models/meal_plan.dart';
import '../../state/app_state.dart';
import '../../state/kitchen_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../cook/backend_recipe_shared.dart';
import 'backend_swap_sheet.dart';

/// Boss ka Meal detail design, plan ke asli meal ke saath.
/// Recipe: /recipes/{id}. Macros: plan item ki nutrition (portion ke hisaab se).
class BackendMealDetailScreen extends StatefulWidget {
  const BackendMealDetailScreen({super.key, required this.meal});
  final MealPlanMeal meal;

  @override
  State<BackendMealDetailScreen> createState() =>
      _BackendMealDetailScreenState();
}

class _BackendMealDetailScreenState extends State<BackendMealDetailScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin =
      AnimationController(vsync: this, duration: const Duration(seconds: 60))
        ..repeat();
  late Future<Map<String, dynamic>> _recipe;
  bool _adding = false;
  bool _opening = false;

  MealPlanMeal get m => widget.meal;

  @override
  void initState() {
    super.initState();
    _recipe = context.read<AppState>().loadBackendRecipeDetails(m);
    // "Have / missing" dots ke liye kitchen aur shopping list
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<KitchenState>().ensureLoaded();
    });
  }

  @override
  void dispose() {
    _spin.dispose();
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

  bool _isToday(AppState s) {
    final plan = s.backendMealPlan;
    if (plan == null) return false;
    final d = DateTime.tryParse(plan.planDate);
    final n = DateTime.now();
    return d != null && d.year == n.year && d.month == n.month && d.day == n.day;
  }

  bool _isPast(AppState s) {
    final d = DateTime.tryParse(s.backendMealPlan?.planDate ?? '');
    if (d == null) return false;
    final n = DateTime.now();
    return DateTime(d.year, d.month, d.day)
        .isBefore(DateTime(n.year, n.month, n.day));
  }

  Future<void> _swap(AppState s) async {
    await showBackendSwapSheet(context, s, m);
    if (!mounted) return;
    // Swap hua to plan mein ye recipe badal gayi: purana detail band karo
    final same = s.backendMealPlan?.meals
            .any((x) => x.id == m.id && x.recipeId == m.recipeId) ??
        false;
    if (!same) Navigator.of(context).maybePop();
  }

  Future<void> _cook(AppState s) async {
    if (_opening) return;
    setState(() => _opening = true);
    await openBackendCooking(context, s, m);
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.watch<ProgressState>();
    final k = context.watch<KitchenState>();
    final t = s.targets;
    final logged = s.backendLoggedMealIds.contains(m.id);
    final today = _isToday(s);
    final past = _isPast(s);
    final kcal = mealKcal(m);

    // How it fits: aaj ho to asli khaya, warna us din ka baqi plan
    double others;
    if (today) {
      final eaten = EatenToday.of(s, p).kcal;
      others = logged ? (eaten - kcal).clamp(0.0, double.infinity).toDouble() : eaten;
    } else {
      others = (s.backendMealPlan?.meals ?? const <MealPlanMeal>[])
          .where((x) => x.id != m.id)
          .fold<double>(0, (a, x) => a + mealKcal(x));
    }
    final target = t.kcal <= 0 ? 1 : t.kcal;
    final eatenFrac = (others / target).clamp(0.0, 1.0);
    final mealFrac = (kcal / target).clamp(0.0, 1.0 - eatenFrac);
    final over = others + kcal > target * 1.05;

    return Scaffold(
      backgroundColor: KColors.white,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _recipe,
        builder: (context, snap) {
          final r = snap.data ?? const <String, dynamic>{};
          final ingredients = RecipeIngredientView.listFrom(r['ingredients']);
          final description = (r['description'] as String?)?.trim();
          final minutes = (r['total_time_minutes'] as num?)?.toInt();
          final difficulty = (r['difficulty'] as String?)?.trim();
          final image = m.imageUrl ?? r['image_url'] as String?;

          return Stack(children: [
            CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Container(
                  height: 330,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [KColors.peach, KColors.ground, KColors.greenSoft]),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Stack(children: [
                      Center(child: _hero(image)),
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(children: [BackCircle()]),
                      ),
                    ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -26),
                  child: Container(
                    decoration: const BoxDecoration(
                        color: KColors.white,
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(28))),
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: MonoLabel([
                                slotLabelOf(m.mealType),
                                if (hhmmOf(m.scheduledTime) != null)
                                  hhmmOf(m.scheduledTime)!,
                              ].join(' · ')),
                            ),
                            if (logged)
                              const Pill('Logged',
                                  icon: Icons.check_rounded),
                          ]),
                          const SizedBox(height: 6),
                          Text(r['name']?.toString() ?? m.recipeName,
                              style: KText.display(28)),
                          if (description != null &&
                              description.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(description,
                                style: KText.body(14.5, color: KColors.ink2)),
                          ],
                          const SizedBox(height: 16),
                          Row(children: [
                            _chip(Icons.schedule_rounded,
                                minutes == null ? '— min' : '$minutes min'),
                            const SizedBox(width: 8),
                            _chip(Icons.restaurant_menu_rounded,
                                _cap(difficulty) ?? '—'),
                            const SizedBox(width: 8),
                            _chip(Icons.tune_rounded,
                                '${_num(m.servings)} serving${m.servings == 1 ? '' : 's'}'),
                          ]),
                          const SizedBox(height: 16),
                          Row(children: [
                            _macro(fmt(kcal), 'kcal', KColors.peach),
                            _macro('${mealProtein(m).round()}g', 'protein',
                                KColors.greenSoft),
                            _macro('${mealCarbs(m).round()}g', 'carbs',
                                KColors.sky),
                            _macro('${mealFat(m).round()}g', 'fat',
                                KColors.butter),
                          ]),
                          const SizedBox(height: 16),
                          KCard(
                            padding: const EdgeInsets.all(16),
                            radius: 20,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Expanded(
                                        child: Text('How it fits your day',
                                            style: KText.body(14,
                                                weight: FontWeight.w600))),
                                    Text(over ? 'Over target' : 'On track',
                                        style: KText.body(13,
                                            color: over
                                                ? KColors.peachInk
                                                : KColors.action)),
                                  ]),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      height: 10,
                                      child: Row(children: [
                                        Expanded(
                                            flex: (eatenFrac * 1000).round() + 1,
                                            child: Container(
                                                color: const Color(0xFFA9D7B2))),
                                        Expanded(
                                            flex: (mealFrac * 1000).round() + 1,
                                            child:
                                                Container(color: KColors.green)),
                                        Expanded(
                                            flex: ((1 - eatenFrac - mealFrac) *
                                                        1000)
                                                    .round() +
                                                1,
                                            child: Container(
                                                color: KColors.surface2)),
                                      ]),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(spacing: 14, children: [
                                    Text(
                                        '${today ? 'Eaten' : 'Rest of plan'} ${(eatenFrac * 100).round()}%',
                                        style: KText.body(12,
                                            color: KColors.ink2)),
                                    Text(
                                        'This meal ${(mealFrac * 100).round()}%',
                                        style: KText.body(12,
                                            color: KColors.action,
                                            weight: FontWeight.w500)),
                                  ]),
                                ]),
                          ),
                          const SizedBox(height: 20),
                          Row(children: [
                            Expanded(
                                child: Text('Ingredients',
                                    style: KText.display(19))),
                            TextButton(
                              onPressed: ingredients.isEmpty || _adding
                                  ? null
                                  : () async {
                                      setState(() => _adding = true);
                                      await addMissingToShoppingList(
                                          context, ingredients);
                                      if (mounted) {
                                        setState(() => _adding = false);
                                      }
                                    },
                              child: Text(
                                  _adding ? 'Adding…' : 'Add missing to list',
                                  style: KText.body(13,
                                      color: KColors.action,
                                      weight: FontWeight.w500)),
                            ),
                          ]),
                          if (snap.hasError)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(children: [
                                Expanded(
                                    child: Text(
                                        'Recipe details could not be loaded.',
                                        style: KText.body(13.5,
                                            color: KColors.ink2))),
                                TextButton(
                                    onPressed: () => setState(() {
                                          _recipe =
                                              s.loadBackendRecipeDetails(m);
                                        }),
                                    child: const Text('Retry')),
                              ]),
                            )
                          else if (!snap.hasData)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                  child: CircularProgressIndicator()),
                            )
                          else
                            ...ingredients.map((g) {
                              final have = g.haveIn(k);
                              return Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                decoration: const BoxDecoration(
                                    border: Border(
                                        bottom:
                                            BorderSide(color: KColors.line))),
                                child: Row(children: [
                                  Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: have
                                              ? KColors.green
                                              : KColors.fat)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Text(
                                          g.note == null
                                              ? g.name
                                              : '${g.name}, ${g.note}',
                                          style: KText.body(14.5))),
                                  Text(g.amount(),
                                      style: KText.mono(12.5,
                                          color: KColors.ink2, spacing: 0)),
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
                padding: EdgeInsets.fromLTRB(
                    20, 14, 20, 14 + MediaQuery.of(context).padding.bottom),
                decoration: const BoxDecoration(
                    color: Color(0xF2FFFFFF),
                    border: Border(top: BorderSide(color: KColors.line))),
                child: Row(children: [
                  if (!past && !logged) ...[
                    SecondaryButton('Swap',
                        icon: Icons.swap_horiz_rounded,
                        expand: false,
                        height: 56,
                        onPressed: () => _swap(s)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                      child: PrimaryButton(
                          _opening ? 'Opening…' : 'Start cooking',
                          icon: Icons.play_arrow_rounded,
                          onPressed: _opening ? null : () => _cook(s))),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _hero(String? image) {
    final plate = RotationTransition(
        turns: _spin,
        child: PlateArt(
            palette: _palette(m.mealType), size: 230, label: m.recipeName));
    if (image == null || image.isEmpty) return plate;
    return Container(
      width: 230,
      height: 230,
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [
        BoxShadow(color: Color(0x22000000), blurRadius: 24, offset: Offset(0, 10))
      ]),
      child: ClipOval(
        child: Image.network(image,
            fit: BoxFit.cover,
            semanticLabel: m.recipeName,
            errorBuilder: (_, __, ___) => plate),
      ),
    );
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  static String? _cap(String? v) => v == null || v.isEmpty
      ? null
      : '${v[0].toUpperCase()}${v.substring(1)}';

  Widget _chip(IconData icon, String text) => Expanded(
        child: Container(
          height: 40,
          decoration: BoxDecoration(
              color: KColors.ground, borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 15, color: KColors.ink2),
            const SizedBox(width: 6),
            Flexible(
                child: Text(text,
                    style: KText.body(12.5), overflow: TextOverflow.ellipsis)),
          ]),
        ),
      );

  Widget _macro(String v, String label, Color bg) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: bg, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            FittedBox(child: Text(v, style: KText.display(20))),
            Text(label, style: KText.body(11.5, color: KColors.ink2))
          ]),
        ),
      );
}
