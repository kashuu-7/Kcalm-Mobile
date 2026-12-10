import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../models/meal_plan.dart';
import '../screens/plan/backend_quick_log_sheet.dart';
import '../screens/plan/backend_swap_sheet.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../screens/cook/backend_recipe_player.dart';
import 'backend_meal_plan_view.dart';
import 'common.dart';

/// Daily plan screen ka design: upar totals ka card, neeche dots wali timeline.
/// Loading, error aur "plan nahi hai" ki halat purana BackendMealPlanView hi sambhalta hai.
class BackendPlanTimeline extends StatelessWidget {
  const BackendPlanTimeline({super.key, required this.state});

  final AppState state;

  // Recipe ke ingredients ka chhota text (design ki doosri line), ek baar mangwa kar yaad rakhte hain
  static final Map<String, Future<String>> _subtitleCache = {};

  @override
  Widget build(BuildContext context) {
    final plan = state.backendMealPlan;
    if (!state.mealPlansEnabled ||
        state.mealPlanLoading ||
        state.mealPlanError != null ||
        plan == null) {
      return BackendMealPlanView(state: state);
    }

    final date = DateTime.parse(plan.planDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final isToday = day == today;
    final past = day.isBefore(today);
    final nextId = isToday ? state.backendNextMeal?.id : null;

    final calories = _first(plan.dailyTotals, const ['calories']);
    final protein = _first(plan.dailyTotals, const ['protein_g', 'protein']);
    final carbs = _first(
        plan.dailyTotals, const ['carbohydrates_g', 'carbohydrates', 'carbs']);
    final fat = _first(plan.dailyTotals, const ['fat_g', 'fat']);
    final within = plan.withinPreferredTolerance;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      KCard(
          child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(
                  isToday
                      ? 'Today, ${DateFormat('EEE d MMM').format(date)}'
                      : DateFormat('EEEE d MMM').format(date),
                  style: KText.body(15, weight: FontWeight.w600))),
          Pill(within ? 'Within ±5% of target' : 'Adjusting',
              bg: within ? KColors.greenSoft : KColors.peach,
              fg: within ? KColors.action : KColors.peachInk),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _total(
              'Calories',
              calories == null
                  ? '—'
                  : NumberFormat.decimalPattern().format(calories.round()),
              calories,
              plan.targets.calories,
              KColors.fat),
          _total('Protein', _grams(protein), protein, plan.targets.proteinG,
              KColors.protein),
          _total('Carbs', _grams(carbs), carbs, plan.targets.carbohydratesG,
              KColors.carbs),
          _total('Fat', _grams(fat), fat, plan.targets.fatG, KColors.fat),
        ]),
      ])),
      const SizedBox(height: 16),
      for (final meal in plan.meals)
        _mealRow(context, meal,
            isNext: meal.id == nextId, past: past),
      if (state.mealActionError != null)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
                'Meal action failed: ${_errorMessage(state.mealActionError!)}',
                style: KText.body(12, color: KColors.peachInk))),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
            child: SoftButton('Add a snack',
                icon: Icons.add_rounded,
                bg: KColors.white,
                fg: KColors.ink,
                // Snack aaj ki date par judta hai, is liye sirf aaj
                onPressed:
                    isToday ? () => showBackendQuickLog(context) : null)),
        const SizedBox(width: 10),
        Expanded(
            child: SoftButton('Regenerate day',
                icon: Icons.refresh_rounded,
                bg: KColors.lavender,
                fg: KColors.lavenderInk,
                onPressed: () => showToast(
                    context, 'Regenerating a day is coming soon.'))),
      ]),
    ]);
  }

  Widget _mealRow(BuildContext context, MealPlanMeal meal,
      {required bool isNext, required bool past}) {
    final done = state.backendLoggedMealIds.contains(meal.id);
    final busy =
        state.mealActionsInFlight.any((key) => key.endsWith('/${meal.id}'));
    final kcal = _first(meal.nutrition, const ['calories']);
    final protein = _first(meal.nutrition, const ['protein_g', 'protein']);
    final time = _hhmm(meal.scheduledTime);
    final label = _mealLabel(meal.mealType);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 30,
            child: Column(children: [
              const SizedBox(height: 20),
              Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? KColors.green : KColors.white,
                      border: Border.all(color: KColors.green, width: 3))),
              Expanded(child: Container(width: 2, color: KColors.greenSoft2)),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: KCard(
              padding: const EdgeInsets.all(12),
              radius: 22,
              borderColor: isNext ? KColors.green : KColors.line,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(time == null ? label : '$time · $label',
                              style: KText.mono(11, spacing: 0))),
                      Pill(
                          done
                              ? 'Eaten'
                              : isNext
                                  ? 'Up next'
                                  : 'Planned',
                          bg: done
                              ? KColors.greenSoft
                              : isNext
                                  ? KColors.fat
                                  : KColors.surface2,
                          fg: done
                              ? KColors.action
                              : isNext
                                  ? KColors.white
                                  : KColors.ink2),
                    ]),
                    const SizedBox(height: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          showBackendRecipeDetails(context, state, meal),
                      child: Row(children: [
                        _thumbnail(meal),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(meal.recipeName,
                                    style: KText.display(17),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 2),
                                FutureBuilder<String>(
                                  future: _subtitleFor(meal),
                                  builder: (context, snapshot) {
                                    final text = (snapshot.data ?? '').isEmpty
                                        ? '${_format(meal.servings)} servings'
                                        : snapshot.data!;
                                    return Text(text,
                                        style: KText.body(12.5,
                                            color: KColors.ink2),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis);
                                  },
                                ),
                              ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: Wrap(spacing: 6, runSpacing: 4, children: [
                          Pill(kcal == null ? '— kcal' : '${kcal.round()} kcal',
                              bg: KColors.peach,
                              fg: KColors.peachInk,
                              mono: true),
                          Pill(protein == null ? '—g P' : '${protein.round()}g P',
                              bg: KColors.greenSoft,
                              fg: KColors.action,
                              mono: true),
                        ]),
                      ),
                      const SizedBox(width: 6),
                      if (!past) ...[
                        RoundIconButton(Icons.swap_horiz_rounded,
                            tooltip: 'Swap ${meal.recipeName}',
                            size: 38,
                            onTap: busy || done
                                ? null
                                : () =>
                                    showBackendSwapSheet(context, state, meal)),
                        const SizedBox(width: 6),
                      ],
                      RoundIconButton(Icons.check_rounded,
                          tooltip: done ? 'Mark as not eaten' : 'Log meal',
                          size: 38,
                          bg: done ? KColors.green : KColors.white,
                          fg: done ? KColors.white : KColors.ink,
                          border: !done,
                          onTap: busy
                              ? null
                              : () => _runAction(
                                  context,
                                  () => state.toggleBackendMealLogged(meal),
                                  done ? 'Meal unlogged.' : 'Meal logged.')),
                      const SizedBox(width: 6),
                      RoundIconButton(Icons.play_arrow_rounded,
                          tooltip: 'Cook ${meal.recipeName}',
                          size: 38,
                          onTap: () => _cook(context, meal)),
                    ]),
                  ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _thumbnail(MealPlanMeal meal) {
    Widget placeholder() => Container(
        width: 62,
        height: 62,
        color: KColors.surface2,
        child: const Icon(Icons.restaurant_rounded, color: KColors.ink3));
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: meal.imageUrl == null
          ? placeholder()
          : Image.network(meal.imageUrl!,
              width: 62,
              height: 62,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => placeholder()),
    );
  }

  Widget _total(String label, String text, double? value, double target,
          Color color) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: KText.body(11, color: KColors.ink2)),
            Text(text, style: KText.display(18)),
            const SizedBox(height: 4),
            MacroBar(
                value: target <= 0
                    ? 0
                    : ((value ?? 0) / target).clamp(0.0, 1.0).toDouble(),
                color: color,
                height: 4),
          ]),
        ),
      );

  Future<String> _subtitleFor(MealPlanMeal meal) =>
      _subtitleCache.putIfAbsent(meal.recipeId, () async {
        try {
          final recipe = await state.loadBackendRecipeDetails(meal);
          return _ingredientSummary(recipe);
        } catch (_) {
          _subtitleCache.remove(meal.recipeId); // agli baar dobara koshish
          return '';
        }
      });

  static String _ingredientSummary(Map<String, dynamic> recipe) {
    final list = recipe['ingredients'];
    final names = <String>[];
    if (list is List) {
      for (final item in list) {
        final name = item is Map ? item['food_name']?.toString().trim() : null;
        if (name != null && name.isNotEmpty && !names.contains(name)) {
          names.add(name);
        }
        if (names.length == 3) break;
      }
    }
    return names.join(', ');
  }

  Future<void> _runAction(BuildContext context, Future<void> Function() action,
      String success) async {
    await action();
    if (!context.mounted) return;
    if (state.mealActionError == null) showToast(context, success);
  }

  Future<void> _cook(BuildContext context, MealPlanMeal meal) async {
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

  static double? _first(Map<String, double> values, List<String> keys) {
    for (final key in keys) {
      final value = values[key];
      if (value != null) return value;
    }
    return null;
  }

  static String _format(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  static String _grams(double? value) =>
      value == null ? '—' : '${value.round()}g';

  // "08:00:00" -> "08:00"
  static String? _hhmm(String? value) {
    if (value == null) return null;
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value);
    return m == null ? value : '${m[1]!.padLeft(2, '0')}:${m[2]}';
  }

  // "pre_workout" -> "Pre-workout", "breakfast" -> "Breakfast"
  static String _mealLabel(String type) {
    final text = type
        .replaceFirstMapped(RegExp(r'^(pre|post)_'), (m) => '${m[1]}-')
        .replaceAll('_', ' ');
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  static String _errorMessage(Object error) =>
      error is ApiException ? error.message : error.toString();
}