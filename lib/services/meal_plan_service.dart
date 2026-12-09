import '../core/api_client.dart';
import '../models/meal_plan.dart';

/// Reads and creates daily meal plans using the existing authenticated API client.
class MealPlanService {
  MealPlanService(this._api);

  final ApiClient _api;

  Future<Set<String>> loadLoggedItemIds(String planId) async {
    final value =
        await _api.get('/meal-plans/${Uri.encodeComponent(planId)}/logs');
    if (value is! List) {
      return <String>{};
    }
    return value
        .whereType<Map>()
        .map((row) => row['meal_plan_item_id']?.toString())
        .whereType<String>()
        .toSet();
  }

  Future<Map<String, double>> loadActualTotals(String planId) async {
    final value = await _api
        .get('/meal-plans/${Uri.encodeComponent(planId)}/actual-summary');
    if (value is! Map || value['actual_totals'] is! Map) {
      throw const FormatException('Meal plan actual summary is invalid.');
    }
    return (value['actual_totals'] as Map).map((key, amount) {
      if (amount is! num) {
        throw FormatException('actual_totals.$key must be numeric.');
      }
      return MapEntry(key.toString(), amount.toDouble());
    });
  }

  Future<void> setMealLogged(String planId, String itemId, bool logged) async {
    final path =
        '/meal-plans/${Uri.encodeComponent(planId)}/items/${Uri.encodeComponent(itemId)}/log';
    if (logged) {
      await _api.post(path, body: {'type': 'ate_as_planned'});
    } else {
      await _api.delete(path);
    }
  }

  Future<RecipeCandidatePreview> loadSwapCandidates(
      MealPlanDetails plan, MealPlanMeal meal) async {
    final requiredCodes = <String>{
      'calories',
      'protein',
      'carbohydrates',
      'fat',
      ...plan.targets.micronutrients.map((target) => target.code),
    }.toList();
    final excludedIds =
        plan.meals.map((item) => item.recipeId).toSet().toList();
    final value = await _api.post('/recipes/candidates/preview', body: {
      'meal_type': meal.mealType,
      'require_complete_nutrition': true,
      'required_nutrient_codes': requiredCodes,
      'excluded_recipe_ids': excludedIds,
    });
    if (value is! Map) {
      throw const FormatException(
          'Recipe candidate response is not an object.');
    }
    return RecipeCandidatePreview.fromJson(Map<String, dynamic>.from(value));
  }

  Future<MealPlanDetails> swapMeal(
      String planId, String itemId, String recipeId) async {
    final value = await _api.post(
      '/meal-plans/${Uri.encodeComponent(planId)}/items/${Uri.encodeComponent(itemId)}/swap',
      body: {'recipe_id': recipeId},
    );
    if (value is! Map) {
      throw const FormatException('Swap response is not an object.');
    }
    return MealPlanDetails.fromJson(Map<String, dynamic>.from(value));
  }

  Future<JsonMap> startExecution(String planId, String itemId) async {
    final value = await _api.post(
        '/meal-plans/${Uri.encodeComponent(planId)}/items/${Uri.encodeComponent(itemId)}/execution-session');
    if (value is! Map) {
      throw const FormatException('Recipe session response is not an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<JsonMap> loadRecipeDetails(String recipeId) async {
    final value = await _api.get('/recipes/${Uri.encodeComponent(recipeId)}');
    if (value is! Map) {
      throw const FormatException('Recipe details response is not an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<JsonMap> updateExecutionProgress(
      String sessionId, int stepIndex) async {
    final value = await _api.patch(
        '/recipe-execution-sessions/${Uri.encodeComponent(sessionId)}/progress',
        body: {'current_step_index': stepIndex});
    if (value is! Map) {
      throw const FormatException('Recipe progress response is not an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<JsonMap> completeExecutionStep(String sessionId, int stepIndex) async {
    final value = await _api.post(
        '/recipe-execution-sessions/${Uri.encodeComponent(sessionId)}/steps/$stepIndex/complete');
    if (value is! Map) {
      throw const FormatException('Recipe step response is not an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  Future<JsonMap> completeExecution(String sessionId) async {
    final value = await _api.post(
        '/recipe-execution-sessions/${Uri.encodeComponent(sessionId)}/complete');
    if (value is! Map) {
      throw const FormatException(
          'Recipe completion response is not an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  static const _busy = 'MEAL_PLAN_BUSY';
  static const _inputsChanged = 'MEAL_PLAN_INPUTS_CHANGED';
  static const _consumptionExists = 'MEAL_PLAN_CONSUMPTION_EXISTS';

  Future<MealPlanDetails?> loadForDate(DateTime date) async {
    final planDate = _dateOnly(date);
    final response =
        await _api.get('/meal-plans', query: {'plan_date': planDate});
    if (response is! Map) {
      throw const FormatException('Meal plan list response is not an object.');
    }
    final plans =
        MealPlanListResponse.fromJson(Map<String, dynamic>.from(response));
    final matchingPlan =
        plans.items.where((item) => item.planDate == planDate).firstOrNull;
    if (matchingPlan == null) return null;

    final detailsResponse = await _api
        .get('/meal-plans/${Uri.encodeComponent(matchingPlan.mealPlanId)}');
    if (detailsResponse is! Map) {
      throw const FormatException(
          'Meal plan details response is not an object.');
    }
    return MealPlanDetails.fromJson(Map<String, dynamic>.from(detailsResponse));
  }

  /// Explicitly create a plan, preferring a weekly plan as the backend contract
  /// requires. A weekly infeasibility is terminal and must reach the UI.
  Future<MealPlanDetails> createForDate(DateTime date) async {
    final planDate = _dateOnly(date);
    for (var attempt = 0;; attempt++) {
      try {
        try {
          final week = await _api
              .post('/weekly-meal-plans', body: {'start_date': planDate});
          final fromWeek = _fromWeek(week, planDate);
          if (fromWeek != null) return fromWeek;
        } on ApiException catch (e) {
          if (e.isNetwork || e.code == _busy || e.code == _inputsChanged) {
            rethrow;
          }
          if (e.code == 'WEEKLY_PLAN_INFEASIBLE') rethrow;
          // 409: hafte ka plan pehle se hai. Neeche usi se is din ka plan lenge.
        }

        final existing = await loadForDate(date);
        if (existing != null) return existing;

        final created =
            await _api.post('/meal-plans', body: {'plan_date': planDate});
        if (created is! Map) {
          throw const FormatException('Created meal plan is not an object.');
        }
        return MealPlanDetails.fromJson(Map<String, dynamic>.from(created));
      } on ApiException catch (e) {
        if (e.code == _consumptionExists) {
          // Is hafte me khana log ho chuka hai: purana plan hi rehta hai
          final protectedPlan = await loadForDate(date);
          if (protectedPlan != null) return protectedPlan;
        }
        final maxAttempts =
            e.code == _busy ? 6 : (e.code == _inputsChanged ? 3 : 0);
        if (attempt + 1 >= maxAttempts) rethrow;
        await Future<void>.delayed(Duration(seconds: e.code == _busy ? 3 : 1));
      }
    }
  }

  MealPlanDetails? _fromWeek(Object? week, String planDate) {
    if (week is! Map) return null;
    final days = week['daily_plans'];
    if (days is! List) return null;
    for (final item in days) {
      if (item is Map && item['plan_date'] == planDate) {
        return MealPlanDetails.fromJson(Map<String, dynamic>.from(item));
      }
    }
    return null;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
