import 'api_client.dart';

// Meal plan ke backend errors -> user ke liye seedhi zabaan (code ya JSON nahi).

/// Plan isliye nahi bana ke filters ke saath recipes kam pad gayin
/// (eating style, allergies, cooking time, equipment). Profile -> Preferences se theek hota hai.
bool isRecipeShortage(Object error) {
  if (error is! ApiException) return false;
  const infeasible = {'WEEKLY_PLAN_INFEASIBLE', 'MEAL_PLAN_INFEASIBLE', 'NO_SWAP_CANDIDATE'};
  return infeasible.contains(error.code);
}

String friendlyPlanError(Object error) {
  if (error is ApiException) {
    if (error.isNetwork) return error.message;
    final reasons = _reasons(error.details);
    switch (error.code) {
      case 'WEEKLY_PLAN_INFEASIBLE':
      case 'MEAL_PLAN_INFEASIBLE':
        if (reasons.contains('no_eligible_candidates')) {
          return "We couldn't find enough recipes that match your eating style, allergies, "
              'cooking time and equipment. Try removing a filter or allowing more cooking time.';
        }
        return "We couldn't build a plan that fits your calorie and macro targets with the "
            'recipes available. Try allowing more cooking time or fewer filters.';
      case 'NO_SWAP_CANDIDATE':
        return 'No other recipe fits this meal with your current preferences.';
      case 'MEAL_SOLVER_TIME_LIMIT_EXCEEDED':
      case 'MEAL_PLAN_INPUTS_CHANGED':
      case 'MEAL_PLAN_BUSY':
      case 'WEEKLY_PLAN_BUSY':
        return 'Kcalm is still working on your plan. Try again in a moment.';
      case 'MEAL_PLAN_ITEM_ALREADY_LOGGED':
        return 'This meal is already logged.';
      case 'MEAL_PLAN_ARCHIVED':
      case 'MEAL_PLAN_ITEM_NOT_FOUND':
        return 'This plan changed. Pull down to refresh.';
      case 'PROFILE_NOT_FOUND':
        return 'Finish setting up your profile to get a meal plan.';
    }
    if (error.status >= 500) return "The server didn't respond properly. Please try again.";
    return error.message;
  }
  return 'Please try again.';
}

/// details.cause_details.infeasibility_reasons (weekly) ya details.infeasibility_reasons (daily)
Set<String> _reasons(Map<String, dynamic>? details) {
  final out = <String>{};
  void collect(Object? m) {
    if (m is! Map) return;
    final r = m['infeasibility_reasons'];
    if (r is List) out.addAll(r.map((e) => e.toString()));
    collect(m['cause_details']);
  }

  collect(details);
  return out;
}
