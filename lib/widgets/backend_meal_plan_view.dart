import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/meal_plan.dart';
import '../state/app_state.dart';
import '../screens/plan/backend_meal_detail_screen.dart';
import '../screens/plan/backend_swap_sheet.dart';
import '../screens/cook/backend_recipe_player.dart';
import '../core/plan_errors.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class BackendMealPlanView extends StatelessWidget {
  const BackendMealPlanView(
      {super.key, required this.state, this.showMeals = true});

  final AppState state;
  final bool showMeals;

  @override
  Widget build(BuildContext context) {
    if (!state.mealPlansEnabled) return const SizedBox.shrink();
    if (state.mealPlanLoading) {
      return KCard(
          child: Center(
              child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text('Loading your meal plan…',
              style: KText.body(14, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('The first plan can take up to a minute.',
              textAlign: TextAlign.center,
              style: KText.body(12, color: KColors.ink2)),
        ]),
      )));
    }
    if (state.mealPlanError != null) {
      return KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Could not load this day’s meal plan.',
            style: KText.body(15, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(_errorMessage(state.mealPlanError!),
            style: KText.body(13, color: KColors.ink2)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          SoftButton('Retry', icon: Icons.refresh_rounded, onPressed: () {
            final date = DateTime.parse(state.mealPlanDate!);
            state.loadMealPlanForDate(date, force: true);
          }),
          if (isRecipeShortage(state.mealPlanError!))
            SoftButton('Edit preferences',
                icon: Icons.tune_rounded,
                bg: KColors.surface2,
                fg: KColors.ink,
                onPressed: () => Navigator.of(context).pushNamed('/preferences')),
        ]),
      ]));
    }
    final plan = state.backendMealPlan;
    if (plan == null) {
      // Aaj ya aane wale din ka plan na ho to banane ka button
      final date = state.mealPlanDate == null
          ? null
          : DateTime.tryParse(state.mealPlanDate!);
      final now = DateTime.now();
      final canCreate = date != null &&
          !date.isBefore(DateTime(now.year, now.month, now.day));
      return KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.event_busy_rounded, color: KColors.ink3),
          SizedBox(width: 10),
          Expanded(child: Text('No meal plan for this date yet.')),
        ]),
        if (canCreate) ...[
          const SizedBox(height: 12),
          SoftButton(
              state.mealPlanCreating ? 'Creating plan…' : 'Create my plan',
              icon: Icons.auto_awesome_rounded,
              onPressed: state.mealPlanCreating
                  ? null
                  : () => state.createMealPlanForDate(date)),
        ],
      ]));
    }

    final calories = _first(plan.dailyTotals, const ['calories']);
    final protein = _first(plan.dailyTotals, const ['protein_g', 'protein']);
    final carbs = _first(
        plan.dailyTotals, const ['carbohydrates_g', 'carbohydrates', 'carbs']);
    final fat = _first(plan.dailyTotals, const ['fat_g', 'fat']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(
                  DateFormat('EEEE, d MMM')
                      .format(DateTime.parse(plan.planDate)),
                  style: KText.body(15, weight: FontWeight.w600))),
          Pill(
              plan.withinPreferredTolerance
                  ? 'Within ±5% of target'
                  : 'Daily plan',
              bg: KColors.greenSoft,
              fg: KColors.action),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _total('Calories', calories, plan.targets.calories, KColors.fat),
          _total('Protein', protein, plan.targets.proteinG, KColors.protein),
          _total('Carbs', carbs, plan.targets.carbohydratesG, KColors.carbs),
          _total('Fat', fat, plan.targets.fatG, KColors.fat),
        ]),
        const SizedBox(height: 6),
        Text('Meal portions and nutrition from your saved plan.',
            style: KText.body(12, color: KColors.ink3)),
      ])),
      if (showMeals) ...[
        const SizedBox(height: 12),
        ...plan.meals.map((meal) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _mealCard(
                  context, meal, state.backendNextMeal?.id == meal.id),
            )),
      ],
    ]);
  }

  Widget _mealCard(BuildContext context, MealPlanMeal meal, bool isNext) {
    final done = state.backendLoggedMealIds.contains(meal.id);
    final busy =
        state.mealActionsInFlight.any((key) => key.endsWith('/${meal.id}'));
    final kcal = _first(meal.nutrition, const ['calories']);
    final protein = _first(meal.nutrition, const ['protein_g', 'protein']);
    final carbs = _first(
        meal.nutrition, const ['carbohydrates_g', 'carbohydrates', 'carbs']);
    final fat = _first(meal.nutrition, const ['fat_g', 'fat']);
    return KCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(
                    '${meal.scheduledTime ?? 'Today'} · ${meal.mealType.replaceAll('_', ' ')}',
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
                        : KColors.ink2)
          ]),
          const SizedBox(height: 10),
          InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showBackendRecipeDetails(context, state, meal),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: meal.imageUrl == null
                      ? Container(
                          width: 68,
                          height: 68,
                          color: KColors.surface2,
                          child: const Icon(Icons.restaurant_rounded,
                              color: KColors.ink3))
                      : Image.network(meal.imageUrl!,
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                              width: 68,
                              height: 68,
                              color: KColors.surface2,
                              child: const Icon(Icons.restaurant_rounded,
                                  color: KColors.ink3))),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(meal.mealType.replaceAll('_', ' ').toUpperCase(),
                          style: KText.mono(10,
                              color: KColors.ink3, spacing: 0.4)),
                      const SizedBox(height: 3),
                      Text(meal.recipeName,
                          style: KText.body(15, weight: FontWeight.w600),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(
                          '${_format(meal.servings)} servings · ${_amount(kcal, 'kcal')} · '
                          'P ${_amount(protein, 'g')}  C ${_amount(carbs, 'g')}  F ${_amount(fat, 'g')}',
                          style: KText.body(11.5, color: KColors.ink2)),
                    ])),
              ])),
          const SizedBox(height: 12),
          Row(children: [
            RoundIconButton(Icons.swap_horiz_rounded,
                tooltip: 'Swap ${meal.recipeName}',
                size: 40,
                onTap: busy || done
                    ? null
                    : () => showBackendSwapSheet(context, state, meal)),
            const SizedBox(width: 6),
            RoundIconButton(Icons.check_rounded,
                tooltip: done ? 'Mark as not eaten' : 'Log meal',
                size: 40,
                bg: done ? KColors.green : KColors.white,
                fg: done ? KColors.white : KColors.ink,
                border: !done,
                onTap: busy
                    ? null
                    : () => _runAction(
                        context,
                        () => state.toggleBackendMealLogged(meal),
                        done ? 'Meal unlogged.' : 'Meal logged.')),
            const Spacer(),
            SoftButton('Cook',
                icon: Icons.play_arrow_rounded,
                onPressed: () => _cook(context, state, meal)),
          ]),
          if (state.mealActionError != null)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'Meal action failed: ${_errorMessage(state.mealActionError!)}',
                    style: KText.body(12, color: KColors.peachInk))),
        ]));
  }

  Future<void> _runAction(BuildContext context, Future<void> Function() action,
      String success) async {
    await action();
    if (!context.mounted) return;
    if (state.mealActionError == null) showToast(context, success);
  }

  Future<void> _cook(
      BuildContext context, AppState state, MealPlanMeal meal) async {
    try {
      final snapshot = await state.startBackendRecipe(meal);
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => BackendRecipePlayerScreen(
              state: state, meal: meal, snapshot: snapshot)));
    } catch (error) {
      if (context.mounted) showToast(context, 'Could not open recipe: $error');
    }
  }

  Widget _total(String label, double? value, double target, Color color) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(right: 7),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: KText.body(11, color: KColors.ink2)),
            Text(_amount(value, label == 'Calories' ? ' kcal' : 'g'),
                style: KText.display(16)),
            const SizedBox(height: 4),
            MacroBar(
                value: target == 0 ? 0 : (value ?? 0) / target,
                color: color,
                height: 4),
          ]),
        ),
      );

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

  static String _amount(double? value, String unit) =>
      value == null ? '—' : '${_format(value)}$unit';

  // Code/JSON nahi, seedhi zabaan (lib/core/plan_errors.dart)
  static String _errorMessage(Object error) => friendlyPlanError(error);
}

/// Meal par tap: boss ka designed Meal detail page (asli recipe ke saath).
Future<void> showBackendRecipeDetails(
    BuildContext context, AppState state, MealPlanMeal meal) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BackendMealDetailScreen(meal: meal)));
}
