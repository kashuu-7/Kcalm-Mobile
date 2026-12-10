import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../core/plan_errors.dart';
import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/backend_meal_plan_view.dart';
import '../../models/meal_plan.dart';
import '../cook/backend_recipe_player.dart';
import '../onboarding/targets_screen.dart' show MicroGrid;
import '../plan/quick_log_sheet.dart';
import '../plan/backend_quick_log_sheet.dart';
import '../plan/swap_sheet.dart';
import '../plan/backend_swap_sheet.dart';
import '../shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning'
        : h < 17
            ? 'Good afternoon'
            : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.targets;
    final c = s.consumed;
    final next = s.nextSlotKey;
    final nextMeal = s.nextMeal;
    final nextMacros = s.scaled(nextMeal);
    final mealsLeft = slots.where((x) => !s.logged.contains(x.key)).length;

    return SafeArea(
      bottom: false,
      child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            Row(children: [
              Semantics(
                button: true,
                label: 'Profile',
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pushNamed('/profile'),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                            colors: [Color(0xFFF7C9B4), Color(0xFFCFE9C8)])),
                    child: Text(s.profile.initials, style: KText.display(16)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DateFormat('EEEE, d MMMM').format(DateTime.now()),
                          style: KText.body(13, color: KColors.ink3)),
                      Text('${_greeting()}, ${s.profile.firstName}',
                          style: KText.display(21),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ]),
              ),
              Stack(children: [
                RoundIconButton(Icons.notifications_none_rounded,
                    tooltip: 'Notifications',
                    onTap: () =>
                        Navigator.of(context).pushNamed('/notifications')),
                if (context.watch<ProgressState>().unreadCount > 0)
                  Positioned(
                      right: 11,
                      top: 10,
                      child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: KColors.fat,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: KColors.white, width: 2)))),
              ]),
            ]),
            const SizedBox(height: 18),
            if (s.mealPlansEnabled)
              _BackendDashboard(state: s)
            else ...[
              KCard(
                radius: 28,
                child: Column(children: [
                  Row(children: [
                    RingProgress(
                      value: c.kcal / t.kcal,
                      size: 150,
                      stroke: 12,
                      semanticLabel:
                          '${fmt(c.kcal)} of ${fmt(t.kcal)} kcal eaten',
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const MonoLabel('Left'),
                        Text(fmt(s.remaining), style: KText.display(34)),
                        Text('of ${fmt(t.kcal)} kcal',
                            style: KText.body(12, color: KColors.ink3)),
                      ]),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(children: [
                        _macroRow(
                            'Protein', c.protein, t.protein, KColors.protein),
                        const SizedBox(height: 12),
                        _macroRow('Carbs', c.carbs, t.carbs, KColors.carbs),
                        const SizedBox(height: 12),
                        _macroRow('Fat', c.fat, t.fat, KColors.fat),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    _stat(fmt(c.kcal), 'eaten'),
                    const SizedBox(width: 8),
                    _stat('320', 'burned'),
                    const SizedBox(width: 8),
                    _stat('$mealsLeft/4', 'meals left'),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              if (next != null)
                _UpNextCard(
                  slotLabel: slotFor(next).label,
                  time: slotFor(next).time,
                  mealName: nextMeal.name,
                  palette: nextMeal.palette,
                  minutes: nextMeal.minutes,
                  kcal: nextMacros.kcal,
                  protein: nextMacros.protein,
                  onCook: () => Navigator.of(context)
                      .pushNamed('/cook', arguments: nextMeal.id),
                  onSwap: () => showSwapSheet(context, next),
                  onDetails: () => Navigator.of(context)
                      .pushNamed('/meal', arguments: nextMeal.id),
                )
              else
                KCard(
                  color: KColors.greenSoft,
                  borderColor: KColors.greenSoft2,
                  child: Row(children: [
                    const Icon(Icons.check_circle_rounded,
                        color: KColors.green, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text('All meals logged today. Nicely done.',
                            style: KText.body(15, weight: FontWeight.w500))),
                  ]),
                ),
              const SizedBox(height: 22),
              SectionHeader("Today's meals",
                  action: 'Full plan',
                  onAction: () => MainShell.switchTab(context, 1)),
              const SizedBox(height: 6),
              for (final e in s.planFor())
                if (e.slot.key != next)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _MealRow(
                      time: e.slot.time,
                      label: e.slot.label,
                      name: e.meal.name,
                      palette: e.meal.palette,
                      logged: s.logged.contains(e.slot.key),
                      kcal: s.scaled(e.meal).kcal,
                      onTap: () => Navigator.of(context)
                          .pushNamed('/meal', arguments: e.meal.id),
                    ),
                  ),
              const SizedBox(height: 10),
            ],
            Row(children: [
              Expanded(
                child: KCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text('Water',
                                  style:
                                      KText.body(13, weight: FontWeight.w500))),
                          _miniBtn(Icons.remove_rounded, 'Remove a glass',
                              () {
                            s.setWater(s.water - 1);
                            context.read<ProgressState>().saveWater(s.water); // backend par bhi
                          }),
                          const SizedBox(width: 4),
                          _miniBtn(Icons.add_rounded, 'Add a glass of water',
                              () {
                            s.setWater(s.water + 1);
                            context.read<ProgressState>().saveWater(s.water); // backend par bhi
                            if (s.water == 8) {
                              showToast(context, 'Hydration goal reached.');
                            }
                          }),
                        ]),
                        const SizedBox(height: 4),
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: '${s.water}', style: KText.display(26)),
                          TextSpan(
                              text: ' / 8 glasses',
                              style: KText.body(13, color: KColors.ink3))
                        ])),
                        const SizedBox(height: 8),
                        Row(
                            children: List.generate(
                                8,
                                (i) => Expanded(
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 250),
                                        margin: EdgeInsets.only(
                                            right: i < 7 ? 3 : 0),
                                        height: 18,
                                        decoration: BoxDecoration(
                                            color: i < s.water
                                                ? KColors.carbs
                                                : KColors.sky,
                                            borderRadius:
                                                BorderRadius.circular(5)),
                                      ),
                                    ))),
                      ]),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _StepsCard(legacySteps: s.mealPlansEnabled ? null : s.steps)),
            ]),
            const SizedBox(height: 16),
            KCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader('Micronutrients',
                        action: 'Details',
                        onAction: () => MainShell.switchTab(context, 3)),
                    if (s.mealPlansEnabled)
                      const _TodayMicros()
                    else
                      const MicroGrid(progress: [.7, .62, .55, .8]),
                  ]),
            ),
            const SizedBox(height: 16),
            Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => s.mealPlansEnabled
                      ? showBackendQuickLog(context)
                      : showQuickLog(context),
                  child: Ink(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: const LinearGradient(
                            colors: [KColors.lavender, KColors.greenSoft])),
                    child: Row(children: [
                      Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                              color: KColors.white,
                              borderRadius: BorderRadius.circular(13)),
                          child: const Icon(Icons.add_rounded,
                              color: KColors.action)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Ate something else?',
                                  style:
                                      KText.body(15, weight: FontWeight.w600)),
                              Text(
                                  s.mealPlansEnabled
                                      ? "Log a snack so today's totals stay right."
                                      : "Log it and tomorrow's plan adjusts.",
                                  style: KText.body(12.5, color: KColors.ink2)),
                            ]),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
    );
  }

  Widget _macroRow(String name, int v, int target, Color color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(name, style: KText.body(12.5))),
          Text('$v/${target}g',
              style: KText.mono(11, color: KColors.ink2, spacing: 0)),
        ]),
        const SizedBox(height: 5),
        MacroBar(value: target == 0 ? 0 : v / target, color: color),
      ]);

  Widget _stat(String v, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: KColors.ground, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(v, style: KText.display(18)),
            Text(label, style: KText.body(11.5, color: KColors.ink2))
          ]),
        ),
      );

  Widget _miniBtn(IconData icon, String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                  color: KColors.sky, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: KColors.skyInk)),
        ),
      );
}

class _BackendDashboard extends StatelessWidget {
  const _BackendDashboard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final plan = state.backendMealPlan;
    if (state.mealPlanLoading) {
      return const KCard(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator())));
    }
    if (state.mealPlanError != null) {
      return KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("Today's plan could not load.",
            style: KText.body(15, weight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(friendlyPlanError(state.mealPlanError!),
            style: KText.body(13, color: KColors.ink2)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          SoftButton('Retry',
              icon: Icons.refresh_rounded,
              onPressed: () =>
                  state.loadMealPlanForDate(DateTime.now(), force: true)),
          if (isRecipeShortage(state.mealPlanError!))
            SoftButton('Edit preferences',
                icon: Icons.tune_rounded,
                bg: KColors.surface2,
                fg: KColors.ink,
                onPressed: () => Navigator.of(context).pushNamed('/preferences')),
        ]),
      ]));
    }
    final meals = plan?.meals ?? const <MealPlanMeal>[];
    final eaten =
        meals.where((m) => state.backendLoggedMealIds.contains(m.id)).toList();
    double val(MealPlanMeal m, List<String> keys) =>
        _nutritionValue(m.nutrition, keys);
    final actual = state.backendActualTotals;
    // Plan ka actual sirf plan ke meals; snacks alag se jodte hain
    final snack = context.watch<ProgressState>().snackTotals;
    final kcal = _nutritionValue(actual, const ['calories', 'energy_kcal']) +
        snack['calories']!;
    final protein = _nutritionValue(actual, const ['protein_g', 'protein']) +
        snack['protein_g']!;
    final carbs = _nutritionValue(
            actual, const ['carbohydrates_g', 'carbohydrates', 'carbs']) +
        snack['carbohydrates_g']!;
    final fat = _nutritionValue(actual, const ['fat_g', 'fat']) + snack['fat_g']!;
    final t = state.targets;
    final next = state.backendNextMeal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (plan == null) ...[
        KCard(
            color: KColors.greenSoft,
            borderColor: KColors.greenSoft2,
            child: Row(children: [
              const Icon(Icons.event_busy_rounded,
                  color: KColors.green, size: 30),
              const SizedBox(width: 12),
              const Expanded(child: Text('No plan for today yet.')),
              TextButton(
                  onPressed: () => MainShell.switchTab(context, 1),
                  child: const Text('Create')),
            ])),
        const SizedBox(height: 12),
      ],
      KCard(
          radius: 28,
          child: Column(children: [
            Row(children: [
              RingProgress(
                  value: t.kcal == 0 ? 0 : kcal / t.kcal,
                  size: 136,
                  stroke: 12,
                  semanticLabel: '${kcal.round()} of ${t.kcal} kcal logged',
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const MonoLabel('Left'),
                    Text(
                        fmt((t.kcal - kcal)
                            .clamp(0, t.kcal.toDouble())
                            .round()),
                        style: KText.display(31)),
                    Text('of ${fmt(t.kcal)} kcal',
                        style: KText.body(11, color: KColors.ink3))
                  ])),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(children: [
                _dashboardMacroRow(
                    'Protein', protein.round(), t.protein, KColors.protein),
                const SizedBox(height: 10),
                _dashboardMacroRow(
                    'Carbs', carbs.round(), t.carbs, KColors.carbs),
                const SizedBox(height: 10),
                _dashboardMacroRow('Fat', fat.round(), t.fat, KColors.fat),
              ])),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              _dashboardStat('${kcal.round()}', 'eaten'),
              const SizedBox(width: 8),
              _dashboardStat('—', 'burned'),
              const SizedBox(width: 8),
              _dashboardStat('${meals.length - eaten.length}/${meals.length}',
                  'meals left')
            ]),
          ])),
      const SizedBox(height: 16),
      if (next != null)
        _UpNextCard(
          slotLabel: _slotLabel(next.mealType),
          time: _hhmm(next.scheduledTime) ?? 'Today',
          mealName: next.recipeName,
          palette: _palette(next.mealType),
          imageUrl: next.imageUrl,
          minutes: null,
          kcal: val(next, const ['calories', 'energy_kcal']).round(),
          protein: val(next, const ['protein_g', 'protein']).round(),
          onCook: () => _cook(context, state, next),
          onSwap: () => showBackendSwapSheet(context, state, next),
          onDetails: () => showBackendRecipeDetails(context, state, next),
        )
      else if (plan != null)
        KCard(
            color: KColors.greenSoft,
            borderColor: KColors.greenSoft2,
            child: Row(children: [
              const Icon(Icons.check_circle_rounded, color: KColors.green),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('All meals logged today. Nicely done.',
                      style: KText.body(14, weight: FontWeight.w500)))
            ]))
      else
        const SizedBox.shrink(),
      const SizedBox(height: 20),
      SectionHeader("Today's meals",
          action: 'Full plan', onAction: () => MainShell.switchTab(context, 1)),
      const SizedBox(height: 6),
      for (final meal in meals.where((m) => m.id != next?.id).take(3))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _MealRow(
              time: _hhmm(meal.scheduledTime) ?? '',
              label: _slotLabel(meal.mealType),
              name: meal.recipeName,
              palette: _palette(meal.mealType),
              imageUrl: meal.imageUrl,
              logged: state.backendLoggedMealIds.contains(meal.id),
              kcal: val(meal, const ['calories', 'energy_kcal']).round(),
              onTap: () => showBackendRecipeDetails(context, state, meal)),
        ),
    ]);
  }
}

Widget _dashboardMacroRow(String name, int value, int target, Color color) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(name, style: KText.body(12.5))),
        Text('$value/${target}g',
            style: KText.mono(11, color: KColors.ink2, spacing: 0)),
      ]),
      const SizedBox(height: 5),
      MacroBar(value: target == 0 ? 0 : value / target, color: color),
    ]);

Widget _dashboardStat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
            color: KColors.ground, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text(value, style: KText.display(18)),
          Text(label, style: KText.body(11.5, color: KColors.ink2))
        ]),
      ),
    );

String _slotLabel(String type) => type
    .replaceAll('_', ' ')
    .split(' ')
    .map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}')
    .join(' ');
List<Color> _palette(String type) => type.toLowerCase().contains('breakfast')
    ? const [Color(0xFFF7C9B4), Color(0xFFFFE8C9)]
    : type.toLowerCase().contains('snack')
        ? const [Color(0xFFCFE9C8), Color(0xFFE7F4D9)]
        : const [Color(0xFFD7D0F2), Color(0xFFF0EDFD)];
double _nutritionValue(Map<String, double> values, List<String> keys) {
  for (final key in keys) {
    if (values[key] != null) return values[key]!;
  }
  return 0;
}

Future<void> _cook(
    BuildContext context, AppState state, MealPlanMeal meal) async {
  try {
    final snapshot = await state.startBackendRecipe(meal);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            BackendRecipePlayerScreen(state: state, meal: meal, snapshot: snapshot)));
  } catch (error) {
    if (context.mounted) showToast(context, 'Could not open recipe: $error');
  }
}

class _UpNextCard extends StatelessWidget {
  const _UpNextCard(
      {required this.slotLabel,
      required this.time,
      required this.mealName,
      required this.palette,
      this.imageUrl,
      required this.minutes,
      required this.kcal,
      required this.protein,
      required this.onCook,
      required this.onSwap,
      required this.onDetails});
  final String slotLabel;
  final String time;
  final String mealName;
  final List<Color> palette;
  final String? imageUrl;
  final int? minutes;
  final int kcal;
  final int protein;
  final VoidCallback onCook;
  final VoidCallback onSwap;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: KColors.green, width: 1.5),
        gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KColors.greenSoft, KColors.white]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill('Up next · $time', bg: KColors.fat, fg: KColors.white),
          const Spacer(),
          if (minutes != null) ...[
            const Icon(Icons.schedule_rounded, size: 15, color: KColors.ink2),
            const SizedBox(width: 4),
            Text('$minutes min', style: KText.body(12, color: KColors.ink2)),
          ],
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Hero(
              tag: 'plate-$mealName',
              child: imageUrl == null
                  ? PlateArt(palette: palette, size: 100, label: mealName)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.network(imageUrl!,
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => PlateArt(
                              palette: palette, size: 100, label: mealName)))),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MonoLabel(slotLabel),
              const SizedBox(height: 4),
              Text(mealName, style: KText.display(21)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                Pill('$kcal kcal',
                    bg: KColors.peach, fg: KColors.peachInk, mono: true),
                Pill('${protein}g P',
                    bg: KColors.white, fg: KColors.action, mono: true),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
              child: PrimaryButton('Cook now',
                  icon: Icons.play_arrow_rounded,
                  height: 50,
                  onPressed: onCook)),
          const SizedBox(width: 8),
          RoundIconButton(Icons.swap_horiz_rounded,
              tooltip: 'Swap meal', size: 50, onTap: onSwap),
          const SizedBox(width: 8),
          RoundIconButton(Icons.info_outline_rounded,
              tooltip: 'Meal details', size: 50, onTap: onDetails),
        ]),
      ]),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow(
      {required this.time,
      required this.label,
      required this.name,
      required this.palette,
      this.imageUrl,
      required this.logged,
      required this.kcal,
      required this.onTap});
  final String time;
  final String label;
  final String name;
  final List<Color> palette;
  final String? imageUrl;
  final bool logged;
  final int kcal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KColors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: KColors.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            imageUrl == null
                ? PlateArt(palette: palette, size: 54, shadow: false)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(imageUrl!,
                        width: 54,
                        height: 54,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => PlateArt(
                            palette: palette, size: 54, shadow: false))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$time · $label',
                        style: KText.body(11.5, color: KColors.ink3)),
                    Text(name,
                        style: KText.body(15, weight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ]),
            ),
            logged
                ? const Pill('Logged',
                    bg: KColors.greenSoft,
                    fg: KColors.action,
                    icon: Icons.check_rounded)
                : Text('$kcal kcal',
                    style: KText.mono(11.5, color: KColors.ink2, spacing: 0)),
          ]),
        ),
      ),
    );
  }
}

// "08:00:00" -> "08:00" (Plan tab jaisa)
String? _hhmm(String? value) {
  if (value == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value);
  return m == null ? value : '${m[1]!.padLeft(2, '0')}:${m[2]}';
}

/// Aaj ke steps backend se (/steps). Health app abhi juda nahi, is liye tap karke haath se.
class _StepsCard extends StatelessWidget {
  const _StepsCard({this.legacySteps});
  final int? legacySteps; // sirf purane (backend ke baghair) mode mein

  Future<void> _edit(BuildContext context, int? current) async {
    final p = context.read<ProgressState>();
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("Today's steps", style: KText.display(20)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 8000'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.action),
            onPressed: () {
              final v = int.tryParse(ctrl.text.replaceAll(',', '').trim());
              if (v == null || v < 0 || v > 200000) return;
              Navigator.of(ctx).pop(v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value == null) return;
    final err = await p.logSteps(value);
    if (context.mounted) showToast(context, err ?? 'Steps saved.');
  }

  @override
  Widget build(BuildContext context) {
    final legacy = legacySteps;
    final steps = legacy ?? context.watch<ProgressState>().todaySteps;
    final card = KCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Steps', style: KText.body(13, weight: FontWeight.w500))),
          if (legacy == null) const Icon(Icons.edit_outlined, size: 15, color: KColors.ink3),
        ]),
        const SizedBox(height: 4),
        Text(steps == null ? '—' : fmt(steps), style: KText.display(26)),
        Text(steps == null ? 'Tap to add today\'s steps' : 'of 10,000',
            style: KText.body(12, color: KColors.ink3)),
        const SizedBox(height: 8),
        MacroBar(
            value: ((steps ?? 0) / 10000).clamp(0.0, 1.0).toDouble(),
            color: KColors.fat,
            track: KColors.peach),
      ]),
    );
    if (legacy != null) return card;
    return Semantics(
      button: true,
      label: 'Edit today\'s steps',
      child: GestureDetector(onTap: () => _edit(context, steps), child: card),
    );
  }
}

/// Aaj ke vitamins/minerals backend se (/nutrition/micronutrients/actual), khaye hue meals ke hisaab se
class _TodayMicros extends StatelessWidget {
  const _TodayMicros();

  static const _tiles = [
    _MicroTile('vitamin_d', 'Vitamin D', KColors.butter, Color(0xFFD9A929), Icons.wb_sunny_outlined),
    _MicroTile('calcium', 'Calcium', KColors.sky, KColors.carbs, Icons.water_drop_outlined),
    _MicroTile('iron', 'Iron', KColors.blush, KColors.rose, Icons.favorite_border_rounded),
    _MicroTile('fiber', 'Fiber', KColors.greenSoft, KColors.green, Icons.eco_outlined),
  ];

  static String _amount(num v) => v >= 100 ? fmt(v.round()) : (v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1));

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProgressState>();
    if (!p.todayLoaded) {
      return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
    }
    if (p.todayMicros.isEmpty) {
      return Text('Log meals from your plan to see today\'s vitamins and minerals.',
          style: KText.body(12, color: KColors.ink2));
    }
    Map<String, dynamic>? find(String code) {
      for (final m in p.todayMicros) {
        if (m['code'] == code) return m;
      }
      return null;
    }

    return GridView(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 80),
      children: [
        for (final t in _tiles)
          Builder(builder: (_) {
            final m = find(t.code);
            final actual = (m?['actual'] as num?) ?? 0;
            final target = (m?['target'] as num?) ?? 0;
            final unit = (m?['unit'] ?? '').toString();
            final pct = ((m?['percentage'] as num?) ?? 0) / 100;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(t.icon, size: 18, color: t.fg),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(t.label, style: KText.body(12, color: KColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(m == null ? '—' : '${_amount(actual)} / ${_amount(target)} $unit',
                        style: KText.body(14, weight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    MacroBar(value: pct.clamp(0.0, 1.0).toDouble(), color: t.fg, height: 4, track: const Color(0xCCFFFFFF)),
                  ]),
                ),
              ]),
            );
          }),
      ],
    );
  }
}

class _MicroTile {
  const _MicroTile(this.code, this.label, this.bg, this.fg, this.icon);
  final String code;
  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;
}
