import '../core/api_client.dart';

class GroceryService {
  GroceryService(this.api);
  final ApiClient api;

  /// Chal rahe hafte ki active grocery list (web jaisa).
  /// Na mile to hafte ka plan (zaroorat ho to) aur uski list banata hai.
  /// Note: weekly plan ka status "generated" hota hai ("active" sirf grocery list ka status hai).
  Future<Map<String, dynamic>?> loadActive() async {
    final existing = await _findActiveList();
    if (existing != null) return existing;

    final today = TrackingDate.today();
    var weekId = await _currentWeekId(today);
    if (weekId == null) {
      try {
        final created = await api.post('/weekly-meal-plans', body: {'start_date': today});
        if (created is Map && created['weekly_plan_id'] != null) {
          weekId = created['weekly_plan_id'].toString();
        }
      } on ApiException catch (e) {
        if (e.status != 409) rethrow; // hafta pehle se bana hua hai
      }
      weekId ??= await _currentWeekId(today);
    }
    if (weekId == null) return null;

    try {
      final created = await api.post('/weekly-meal-plans/${Uri.encodeComponent(weekId)}/grocery-list');
      return Map<String, dynamic>.from(created as Map);
    } on ApiException catch (e) {
      if (e.status != 409) rethrow;
      return _findActiveList(); // is hafte ki list pehle se bani hai
    }
  }

  /// Wo haftay jo abhi khatam nahi huay (archived nahi)
  Future<Set<String>> _currentWeekIds(String today) async {
    final weeks = await api.get('/weekly-meal-plans') as Map;
    return (weeks['items'] as List? ?? const [])
        .whereType<Map>()
        .where((w) => w['status'] != 'archived' && w['end_date'].toString().compareTo(today) >= 0)
        .map((w) => w['weekly_plan_id'].toString())
        .toSet();
  }

  Future<String?> _currentWeekId(String today) async {
    final ids = await _currentWeekIds(today);
    return ids.isEmpty ? null : ids.first;
  }

  Future<Map<String, dynamic>?> _findActiveList() async {
    final today = TrackingDate.today();
    final current = await _currentWeekIds(today);
    if (current.isEmpty) return null;
    final lists = await api.get('/grocery-lists', query: {'status': 'active'}) as Map;
    final candidates = (lists['items'] as List? ?? const [])
        .whereType<Map>()
        .where((l) => current.contains(l['weekly_plan_id'].toString()))
        .toList()
      ..sort((a, b) => b['generated_at'].toString().compareTo(a['generated_at'].toString()));
    if (candidates.isEmpty) return null;
    return load(candidates.first['grocery_list_id'].toString());
  }

  Future<Map<String, dynamic>> load(String id) async =>
      Map<String, dynamic>.from(
          await api.get('/grocery-lists/${Uri.encodeComponent(id)}') as Map);
  Future<Map<String, dynamic>> update(
          String listId, String itemId, Map<String, dynamic> fields) async =>
      Map<String, dynamic>.from(await api.patch(
          '/grocery-lists/${Uri.encodeComponent(listId)}/items/${Uri.encodeComponent(itemId)}',
          body: fields) as Map);
  Future<Map<String, dynamic>> add(
          String listId, Map<String, dynamic> fields) async =>
      Map<String, dynamic>.from(await api.post(
          '/grocery-lists/${Uri.encodeComponent(listId)}/items',
          body: fields) as Map);

  Future<void> remove(String listId, String itemId) async {
    await api.delete('/grocery-lists/${Uri.encodeComponent(listId)}/items/${Uri.encodeComponent(itemId)}');
  }

  Future<Map<String, dynamic>> recipeCandidates({
    required String mealType,
    required int maxMinutes,
    List<String> excludedRecipeIds = const [],
  }) async => Map<String, dynamic>.from(await api.post('/recipes/candidates/preview', body: {
        'meal_type': mealType,
        'max_total_time_minutes': maxMinutes,
        'excluded_recipe_ids': excludedRecipeIds,
        'require_complete_nutrition': true,
        'required_nutrient_codes': ['calories', 'protein', 'carbohydrates', 'fat'],
      }) as Map);

  Future<Map<String, dynamic>> recipeDetails(String recipeId) async =>
      Map<String, dynamic>.from(await api.get('/recipes/${Uri.encodeComponent(recipeId)}') as Map);

  Future<Map<String, dynamic>> startRecipeExecution(String recipeId, double servings) async =>
      Map<String, dynamic>.from(await api.post('/recipes/${Uri.encodeComponent(recipeId)}/execution-sessions', body: {'servings': servings}) as Map);

  Future<Map<String, dynamic>> updateExecutionProgress(String id, int index) async =>
      Map<String, dynamic>.from(await api.patch('/recipe-execution-sessions/${Uri.encodeComponent(id)}/progress', body: {'current_step_index': index}) as Map);

  Future<Map<String, dynamic>> completeExecutionStep(String id, int index) async =>
      Map<String, dynamic>.from(await api.post('/recipe-execution-sessions/${Uri.encodeComponent(id)}/steps/$index/complete') as Map);

  Future<Map<String, dynamic>> completeExecution(String id) async =>
      Map<String, dynamic>.from(await api.post('/recipe-execution-sessions/${Uri.encodeComponent(id)}/complete') as Map);
}

class TrackingDate {
  static String today() {
    final date = DateTime.now();
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
