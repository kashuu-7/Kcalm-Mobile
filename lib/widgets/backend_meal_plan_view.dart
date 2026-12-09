import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../models/meal_plan.dart';
import '../state/app_state.dart';
import '../screens/plan/backend_swap_sheet.dart';
import '../screens/cook/backend_recipe_player.dart';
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
            style: KText.body(12, color: KColors.ink2)),
        const SizedBox(height: 12),
        SoftButton('Retry', icon: Icons.refresh_rounded, onPressed: () {
          final date = DateTime.parse(state.mealPlanDate!);
          state.loadMealPlanForDate(date, force: true);
        }),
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

  static String _errorMessage(Object error) => error is ApiException
      ? [
          if (error.code != null) error.code,
          error.message,
          if (error.details != null && error.details!.isNotEmpty)
            const JsonEncoder.withIndent('  ').convert(error.details),
        ].join('\n')
      : error is FormatException
          ? error.message
          : 'Please try again.';
}

class BackendRecipeSessionScreen extends StatefulWidget {
  const BackendRecipeSessionScreen(
      {super.key, required this.state, required this.snapshot});
  final AppState state;
  final JsonMap snapshot;
  @override
  State<BackendRecipeSessionScreen> createState() =>
      _BackendRecipeSessionScreenState();
}

class _BackendRecipeSessionScreenState
    extends State<BackendRecipeSessionScreen> {
  bool _busy = false;
  String? _error;
  int _current = 0;
  String get _sessionId => widget.snapshot['session_id']?.toString() ?? '';
  List get _steps => widget.snapshot['steps'] is List
      ? widget.snapshot['steps'] as List
      : const [];
  List get _ingredients => widget.snapshot['ingredients'] is List
      ? widget.snapshot['ingredients'] as List
      : const [];

  Future<void> _run(Future<JsonMap> Function() operation,
      {bool close = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
      if (!mounted) return;
      if (close) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _busy = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.snapshot['recipe_name']?.toString() ?? 'Recipe'),
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Ingredients', style: KText.display(22)),
        for (final value in _ingredients)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              value is Map
                  ? (value['food_name']?.toString() ?? value.toString())
                  : value.toString(),
              style: KText.body(15),
            ),
          ),
        const SizedBox(height: 20),
        Text('Cooking steps', style: KText.display(22)),
        for (var i = 0; i < _steps.length; i++) _stepCard(i),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child:
                Text(_error!, style: KText.body(12, color: KColors.peachInk)),
          ),
        const SizedBox(height: 12),
        SoftButton(
          'Finish cooking session',
          icon: Icons.check_rounded,
          onPressed: _busy || _sessionId.isEmpty
              ? null
              : () => _run(
                    () => widget.state.completeBackendRecipe(_sessionId),
                    close: true,
                  ),
        ),
        const SizedBox(height: 10),
        Text(
          'Finishing the cooking session does not log the meal. Use the check button on the plan card to record it as eaten.',
          style: KText.body(12, color: KColors.ink2),
        ),
      ]),
    );
  }

  Widget _stepCard(int index) {
    final step = _steps[index];
    final text = step is Map
        ? (step['instruction'] ?? step['text'] ?? step).toString()
        : step.toString();
    return KCard(
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${index + 1}. ', style: KText.body(15, weight: FontWeight.w600)),
        Expanded(child: Text(text, style: KText.body(15))),
        if (index == _current)
          IconButton(
            tooltip: 'Complete step',
            onPressed: _busy || _sessionId.isEmpty
                ? null
                : () => _run(() async {
                      final result = await widget.state
                          .completeBackendRecipeStep(_sessionId, index);
                      if (index < _steps.length - 1) {
                        await widget.state
                            .updateBackendRecipeProgress(_sessionId, index + 1);
                      }
                      if (mounted) setState(() => _current = index + 1);
                      return result;
                    }),
            icon: const Icon(Icons.check_circle_outline_rounded),
          ),
      ]),
    );
  }
}

Future<void> showBackendRecipeDetails(
    BuildContext context, AppState state, MealPlanMeal meal) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: FutureBuilder<JsonMap>(
        future: state.loadBackendRecipeDetails(meal),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                  'Recipe details could not be loaded: ${snapshot.error}',
                  style: KText.body(14, color: KColors.ink2)),
            );
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final recipe = snapshot.data!;
          final ingredients = recipe['ingredients'] is List
              ? recipe['ingredients'] as List
              : const [];
          final steps =
              recipe['steps'] is List ? recipe['steps'] as List : const [];
          final equipment = recipe['equipment'] is List
              ? (recipe['equipment'] as List).join(', ')
              : '';
          return ListView(
              padding: const EdgeInsets.all(20),
              shrinkWrap: true,
              children: [
                Text(recipe['name']?.toString() ?? meal.recipeName,
                    style: KText.display(23)),
                if (recipe['description'] is String &&
                    (recipe['description'] as String).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(recipe['description'] as String,
                      style: KText.body(14, color: KColors.ink2)),
                ],
                const SizedBox(height: 12),
                Text(
                    '${recipe['total_time_minutes'] ?? '—'} min · ${meal.servings} servings',
                    style: KText.body(13, color: KColors.ink2)),
                if (equipment.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Equipment: $equipment', style: KText.body(13)),
                ],
                const SizedBox(height: 16),
                Text('Ingredients', style: KText.display(18)),
                for (final ingredient in ingredients)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      ingredient is Map
                          ? '${ingredient['food_name'] ?? ''} · ${ingredient['display_quantity'] ?? ingredient['quantity_grams'] ?? ''} ${ingredient['display_unit'] ?? 'g'}'
                          : ingredient.toString(),
                      style: KText.body(14),
                    ),
                  ),
                const SizedBox(height: 16),
                Text('Cooking steps', style: KText.display(18)),
                for (var index = 0; index < steps.length; index++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text(
                      '${index + 1}. ${steps[index] is Map ? steps[index]['instruction'] ?? '' : steps[index]}',
                      style: KText.body(14),
                    ),
                  ),
              ]);
        },
      ),
    ),
  );
}
