typedef JsonMap = Map<String, dynamic>;

JsonMap _object(Object? value, String field) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw FormatException('$field must be an object.');
}

List<T> _list<T>(Object? value, String field, T Function(Object?) parse) {
  if (value is! List) throw FormatException('$field must be a list.');
  return value.map(parse).toList(growable: false);
}

double _number(Object? value, String field) {
  if (value is num) return value.toDouble();
  throw FormatException('$field must be numeric.');
}

class MealPlanListItem {
  const MealPlanListItem({
    required this.mealPlanId,
    required this.planDate,
    required this.status,
    required this.solverStatus,
    required this.dailyTotals,
    required this.withinPreferredTolerance,
    required this.createdAt,
    required this.updatedAt,
  });

  final String mealPlanId;
  final String planDate;
  final String status;
  final String solverStatus;
  final Map<String, double> dailyTotals;
  final bool withinPreferredTolerance;
  final String createdAt;
  final String updatedAt;

  factory MealPlanListItem.fromJson(JsonMap json) => MealPlanListItem(
        mealPlanId: _requiredString(json, 'meal_plan_id'),
        planDate: _requiredString(json, 'plan_date'),
        status: _requiredString(json, 'status'),
        solverStatus: _requiredString(json, 'solver_status'),
        dailyTotals: _nutrition(json['daily_totals'], 'daily_totals'),
        withinPreferredTolerance:
            _requiredBool(json, 'within_preferred_tolerance'),
        createdAt: _requiredString(json, 'created_at'),
        updatedAt: _requiredString(json, 'updated_at'),
      );
}

class MealPlanListResponse {
  const MealPlanListResponse({required this.items, required this.total});

  final List<MealPlanListItem> items;
  final int total;

  factory MealPlanListResponse.fromJson(JsonMap json) => MealPlanListResponse(
        items: _list(json['items'], 'items', (item) {
          return MealPlanListItem.fromJson(_object(item, 'items[]'));
        }),
        total: _requiredInt(json, 'total'),
      );
}

class MealPlanMeal {
  const MealPlanMeal({
    required this.id,
    required this.imageUrl,
    required this.mealType,
    required this.recipeId,
    required this.recipeName,
    required this.servings,
    required this.position,
    required this.scheduledTime,
    required this.nutrition,
  });

  final String id;
  final String? imageUrl;
  final String mealType;
  final String recipeId;
  final String recipeName;
  final double servings;
  final int position;
  final String? scheduledTime;
  final Map<String, double> nutrition;

  factory MealPlanMeal.fromJson(JsonMap json) => MealPlanMeal(
        id: _requiredString(json, 'id'),
        imageUrl: _nullableString(json, 'image_url'),
        mealType: _requiredString(json, 'meal_type'),
        recipeId: _requiredString(json, 'recipe_id'),
        recipeName: _requiredString(json, 'recipe_name'),
        servings: _number(json['servings'], 'servings'),
        position: _requiredInt(json, 'position'),
        scheduledTime: _nullableString(json, 'scheduled_time'),
        nutrition: _nutrition(json['nutrition'], 'nutrition'),
      );
}

class MicronutrientTarget {
  const MicronutrientTarget({
    required this.code,
    required this.name,
    required this.target,
    required this.unit,
    required this.minimumTarget,
    required this.upperLimit,
    required this.upperLimitType,
  });

  final String code;
  final String name;
  final double target;
  final String unit;
  final double? minimumTarget;
  final double? upperLimit;
  final String? upperLimitType;

  factory MicronutrientTarget.fromJson(JsonMap json) => MicronutrientTarget(
        code: _requiredString(json, 'code'),
        name: _requiredString(json, 'name'),
        target: _number(json['target'], 'target'),
        unit: _requiredString(json, 'unit'),
        minimumTarget: _nullableNumber(json, 'minimum_target'),
        upperLimit: _nullableNumber(json, 'upper_limit'),
        upperLimitType: _nullableString(json, 'upper_limit_type'),
      );
}

class MealPlanTargets {
  const MealPlanTargets({
    required this.calories,
    required this.proteinG,
    required this.carbohydratesG,
    required this.fatG,
    required this.micronutrients,
  });

  final double calories;
  final double proteinG;
  final double carbohydratesG;
  final double fatG;
  final List<MicronutrientTarget> micronutrients;

  factory MealPlanTargets.fromJson(JsonMap json) => MealPlanTargets(
        calories: _number(json['calories'], 'targets.calories'),
        proteinG: _number(json['protein_g'], 'targets.protein_g'),
        carbohydratesG:
            _number(json['carbohydrates_g'], 'targets.carbohydrates_g'),
        fatG: _number(json['fat_g'], 'targets.fat_g'),
        micronutrients: _list(
          json['micronutrients'],
          'targets.micronutrients',
          (value) => MicronutrientTarget.fromJson(
            _object(value, 'targets.micronutrients[]'),
          ),
        ),
      );
}

class MealPlanDetails {
  const MealPlanDetails({
    required this.mealPlanId,
    required this.planDate,
    required this.status,
    required this.solverStatus,
    required this.meals,
    required this.dailyTotals,
    required this.targets,
    required this.deviations,
    required this.micronutrientCoverage,
    required this.withinPreferredTolerance,
    required this.objectiveValue,
    required this.solveTimeSeconds,
    required this.candidateCount,
    required this.createdAt,
    required this.updatedAt,
  });

  final String mealPlanId;
  final String planDate;
  final String status;
  final String solverStatus;
  final List<MealPlanMeal> meals;
  final Map<String, double> dailyTotals;
  final MealPlanTargets targets;
  final List<JsonMap> deviations;
  final List<JsonMap> micronutrientCoverage;
  final bool withinPreferredTolerance;
  final int? objectiveValue;
  final double solveTimeSeconds;
  final int candidateCount;
  final String createdAt;
  final String updatedAt;

  factory MealPlanDetails.fromJson(JsonMap json) => MealPlanDetails(
        mealPlanId: _requiredString(json, 'meal_plan_id'),
        planDate: _requiredString(json, 'plan_date'),
        status: _requiredString(json, 'status'),
        solverStatus: _requiredString(json, 'solver_status'),
        meals: _list(
            json['meals'],
            'meals',
            (value) => MealPlanMeal.fromJson(
                  _object(value, 'meals[]'),
                )),
        dailyTotals: _nutrition(json['daily_totals'], 'daily_totals'),
        targets: MealPlanTargets.fromJson(_object(json['targets'], 'targets')),
        deviations: _maps(json['deviations'], 'deviations'),
        micronutrientCoverage:
            _maps(json['micronutrient_coverage'], 'micronutrient_coverage'),
        withinPreferredTolerance:
            _requiredBool(json, 'within_preferred_tolerance'),
        objectiveValue: _nullableInt(json, 'objective_value'),
        solveTimeSeconds:
            _number(json['solve_time_seconds'], 'solve_time_seconds'),
        candidateCount: _requiredInt(json, 'candidate_count'),
        createdAt: _requiredString(json, 'created_at'),
        updatedAt: _requiredString(json, 'updated_at'),
      );
}

class RecipeCandidateNutrient {
  const RecipeCandidateNutrient({
    required this.code,
    required this.name,
    required this.amount,
    required this.unit,
  });

  final String code;
  final String name;
  final double amount;
  final String unit;

  factory RecipeCandidateNutrient.fromJson(JsonMap json) =>
      RecipeCandidateNutrient(
        code: _requiredString(json, 'code'),
        name: _requiredString(json, 'name'),
        amount: _number(json['amount'], 'amount'),
        unit: _requiredString(json, 'unit'),
      );
}

class RecipeSwapCandidate {
  const RecipeSwapCandidate({
    required this.recipeId,
    required this.imageUrl,
    required this.name,
    required this.servings,
    required this.totalTimeMinutes,
    required this.totalNutrition,
    required this.perServingNutrition,
  });

  final String recipeId;
  final String? imageUrl;
  final String name;
  final double servings;
  final int totalTimeMinutes;
  final List<RecipeCandidateNutrient> totalNutrition;
  final List<RecipeCandidateNutrient> perServingNutrition;

  factory RecipeSwapCandidate.fromJson(JsonMap json) => RecipeSwapCandidate(
        recipeId: _requiredString(json, 'recipe_id'),
        imageUrl: _nullableString(json, 'image_url'),
        name: _requiredString(json, 'name'),
        servings: _number(json['servings'], 'servings'),
        totalTimeMinutes: _requiredInt(json, 'total_time_minutes'),
        totalNutrition: _list(
          json['total_nutrition'],
          'total_nutrition',
          (value) => RecipeCandidateNutrient.fromJson(
            _object(value, 'total_nutrition[]'),
          ),
        ),
        perServingNutrition: _list(
          json['per_serving_nutrition'],
          'per_serving_nutrition',
          (value) => RecipeCandidateNutrient.fromJson(
            _object(value, 'per_serving_nutrition[]'),
          ),
        ),
      );
}

class RecipeCandidatePreview {
  const RecipeCandidatePreview({
    required this.candidates,
    required this.totalEligible,
  });

  final List<RecipeSwapCandidate> candidates;
  final int totalEligible;

  factory RecipeCandidatePreview.fromJson(JsonMap json) =>
      RecipeCandidatePreview(
        candidates: _list(
          json['candidates'],
          'candidates',
          (value) => RecipeSwapCandidate.fromJson(
            _object(value, 'candidates[]'),
          ),
        ),
        totalEligible: _requiredInt(json, 'total_eligible'),
      );
}

List<JsonMap> _maps(Object? value, String field) => _list(
      value,
      field,
      (item) => _object(item, '$field[]'),
    );

Map<String, double> _nutrition(Object? value, String field) =>
    _object(value, field)
        .map((key, amount) => MapEntry(key, _number(amount, '$field.$key')));

String _requiredString(JsonMap json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('$key must be a string.');
}

String? _nullableString(JsonMap json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('$key must be a string or null.');
}

bool _requiredBool(JsonMap json, String key) {
  final value = json[key];
  if (value is bool) return value;
  throw FormatException('$key must be a boolean.');
}

int _requiredInt(JsonMap json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('$key must be an integer.');
}

int? _nullableInt(JsonMap json, String key) {
  final value = json[key];
  if (value == null || value is int) return value as int?;
  throw FormatException('$key must be an integer or null.');
}

double? _nullableNumber(JsonMap json, String key) {
  final value = json[key];
  if (value == null || value is num) return value?.toDouble();
  throw FormatException('$key must be numeric or null.');
}
