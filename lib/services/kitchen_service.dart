import '../core/api_client.dart';

// ---------------------------------------------------------------------------
// My Kitchen ka API (backend: docs/MY_KITCHEN_FRONTEND_HANDOFF.md).
// Sirf tab bulaya jata hai jab ApiConfig.kitchenApi on ho.
// ---------------------------------------------------------------------------

/// Backend ki Kitchen categories (inventory aur grocery dono mein yahi).
const kitchenCategories = <String>[
  'produce',
  'meat_seafood',
  'dairy',
  'grains',
  'pantry',
  'frozen',
  'other',
];

const kitchenCategoryLabels = <String, String>{
  'produce': 'Produce',
  'meat_seafood': 'Protein',
  'dairy': 'Dairy',
  'grains': 'Grains',
  'pantry': 'Pantry',
  'frozen': 'Frozen',
  'other': 'Other',
};

/// Food ki category -> Kitchen group (handoff doc ki table).
String kitchenCategoryForFood(String? category) {
  final c = (category ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
  switch (c) {
    case 'vegetable':
    case 'fruit':
    case 'starchy_vegetable':
      return 'produce';
    case 'grain':
    case 'grains':
      return 'grains';
    case 'protein':
      return 'meat_seafood';
    case 'dairy':
      return 'dairy';
    case 'fat':
    case 'pantry':
      return 'pantry';
    case 'frozen':
      return 'frozen';
    default:
      return 'other';
  }
}

class Food {
  const Food({required this.id, required this.name, required this.category});
  final String id;
  final String name;
  final String category; // backend ki raw category

  factory Food.fromJson(Map<String, dynamic> j) => Food(
        id: j['id'].toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
      );
}

class KitchenItem {
  const KitchenItem({
    required this.id,
    required this.foodId,
    required this.name,
    required this.category,
    required this.available,
  });

  final String id;
  final String? foodId;
  final String name;
  final String category;
  final bool available;

  KitchenItem copyWith({bool? available}) => KitchenItem(
        id: id,
        foodId: foodId,
        name: name,
        category: category,
        available: available ?? this.available,
      );

  factory KitchenItem.fromJson(Map<String, dynamic> j) => KitchenItem(
        id: j['id'].toString(),
        foodId: j['food_id']?.toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? 'other').toString(),
        available: j['available'] == true,
      );
}

class MissingIngredient {
  const MissingIngredient(this.foodId, this.name);
  final String foodId;
  final String name;
}

class KitchenNutrient {
  const KitchenNutrient(this.code, this.amount);
  final String code;
  final double amount;
}

class KitchenRecipe {
  const KitchenRecipe({
    required this.recipeId,
    required this.imageUrl,
    required this.name,
    required this.servings,
    required this.totalTimeMinutes,
    required this.requiredEquipment,
    required this.perServing,
    required this.nutritionComplete,
    required this.matchedCount,
    required this.missingCount,
    required this.missing,
  });

  final String recipeId;
  final String? imageUrl;
  final String name;
  final double servings;
  final int totalTimeMinutes;
  final List<String> requiredEquipment;
  final List<KitchenNutrient> perServing;
  final bool nutritionComplete;
  final int matchedCount;
  final int missingCount;
  final List<MissingIngredient> missing;

  /// Ek serving ka nutrient. Backend mein na ho to null (zero nahi banate).
  int? perServingAmount(String code) {
    for (final n in perServing) {
      if (n.code == code) return n.amount.round();
    }
    return null;
  }

  int get totalIngredients => matchedCount + missingCount;
  double get matchFraction => totalIngredients == 0 ? 0 : matchedCount / totalIngredients;

  factory KitchenRecipe.fromJson(Map<String, dynamic> j) {
    final nutrients = <KitchenNutrient>[];
    final raw = j['per_serving_nutrition'];
    if (raw is List) {
      for (final n in raw.whereType<Map>()) {
        final amount = n['amount'];
        if (amount is num) nutrients.add(KitchenNutrient(n['code'].toString(), amount.toDouble()));
      }
    }
    final missing = <MissingIngredient>[];
    final rawMissing = j['missing_ingredients'];
    if (rawMissing is List) {
      for (final m in rawMissing.whereType<Map>()) {
        missing.add(MissingIngredient(m['food_id'].toString(), (m['name'] ?? '').toString()));
      }
    }
    return KitchenRecipe(
      recipeId: j['recipe_id'].toString(),
      imageUrl: j['image_url']?.toString(),
      name: (j['name'] ?? '').toString(),
      servings: (j['servings'] as num?)?.toDouble() ?? 1,
      totalTimeMinutes: (j['total_time_minutes'] as num?)?.toInt() ?? 0,
      requiredEquipment: (j['required_equipment'] is List)
          ? (j['required_equipment'] as List).map((e) => e.toString()).toList()
          : const <String>[],
      perServing: nutrients,
      nutritionComplete: j['nutrition_complete'] == true,
      matchedCount: (j['matched_ingredient_count'] as num?)?.toInt() ?? 0,
      missingCount: (j['missing_ingredient_count'] as num?)?.toInt() ?? 0,
      missing: missing,
    );
  }
}

class KitchenPreview {
  const KitchenPreview({
    required this.items,
    required this.total,
    required this.notes,
  });
  final List<KitchenRecipe> items;
  final int total;
  final List<String> notes; // backend ki limitations (user ko dikhani hain)
}

class KitchenService {
  KitchenService(this.api);
  final ApiClient api;

  static const _maxPages = 100; // 100 * 100 = backend ka offset limit

  Future<List<Map<String, dynamic>>> _readAll(String path) async {
    final out = <Map<String, dynamic>>[];
    for (var page = 0; page < _maxPages; page++) {
      final r = await api.get(path, query: {'limit': '100', 'offset': '${page * 100}'});
      if (r is! Map) throw const FormatException('Page response is not an object.');
      final items = (r['items'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      out.addAll(items);
      final total = (r['total'] as num?)?.toInt() ?? out.length;
      if (items.isEmpty || out.length >= total) break;
    }
    return out;
  }

  /// Foods ka poora catalog (ingredient chips isi se bante hain).
  Future<List<Food>> foods() async => (await _readAll('/foods')).map(Food.fromJson).toList();

  /// User ki poori kitchen, available aur unavailable dono.
  Future<List<KitchenItem>> items() async =>
      (await _readAll('/kitchen/items')).map(KitchenItem.fromJson).toList();

  /// Catalog ki cheez. 201 = nayi, 200 = pehle se thi (available ho ya na ho).
  Future<KitchenItem> addCatalog(String foodId) async =>
      KitchenItem.fromJson(Map<String, dynamic>.from(
          await api.post('/kitchen/items', body: {'food_id': foodId}) as Map));

  /// Apni (custom) cheez. Recipes se match nahi hoti.
  Future<KitchenItem> addCustom(String name, String category) async =>
      KitchenItem.fromJson(Map<String, dynamic>.from(
          await api.post('/kitchen/items', body: {'name': name, 'category': category}) as Map));

  /// Tick / untick. Untick par delete nahi hota, sirf available=false.
  Future<KitchenItem> setAvailable(String itemId, bool available) async =>
      KitchenItem.fromJson(Map<String, dynamic>.from(await api.patch(
          '/kitchen/items/${Uri.encodeComponent(itemId)}',
          body: {'available': available}) as Map));

  /// "Bought": grocery item checked + kitchen mein available (ek hi transaction).
  Future<void> transferToKitchen(String listId, String itemId) async {
    await api.put(
      '/grocery-lists/${Uri.encodeComponent(listId)}/items/${Uri.encodeComponent(itemId)}/kitchen-transfer',
      body: <String, dynamic>{},
    );
  }

  /// Kitchen ki available cheezon se recipes (sirf parhta hai).
  Future<KitchenPreview> preview({
    required String mealType,
    required int maxMinutes,
    required int maxMissing,
    required int offset,
    int limit = 12,
  }) async {
    final r = await api.post('/kitchen/recipes/preview', body: {
      'meal_type': mealType,
      'max_total_time_minutes': maxMinutes,
      'max_missing_ingredients': maxMissing,
      'require_complete_nutrition': true,
      'limit': limit,
      'offset': offset,
    });
    if (r is! Map) throw const FormatException('Kitchen preview is not an object.');
    final items = (r['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => KitchenRecipe.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final notes = <String>[];
    if (r['allergy_filtering_supported'] == false) {
      final un = (r['unsupported_allergies'] as List? ?? const []).join(', ');
      notes.add("Recipes can't be filtered for: $un. To keep you safe, none are shown.");
    }
    for (final k in ['quantity_limitation', 'allergy_limitation']) {
      final v = r[k];
      if (v is String && v.isNotEmpty) notes.add(v);
    }
    return KitchenPreview(items: items, total: (r['total'] as num?)?.toInt() ?? items.length, notes: notes);
  }

  /// Recipe ke ingredients (gram) aur steps.
  Future<Map<String, dynamic>> recipeDetail(String recipeId) async =>
      Map<String, dynamic>.from(await api.get('/recipes/${Uri.encodeComponent(recipeId)}') as Map);

  /// Plan ke bahar ki recipe pakane ke liye cooking session.
  Future<Map<String, dynamic>> startCooking(String recipeId, {double servings = 1}) async =>
      Map<String, dynamic>.from(await api.post(
          '/recipes/${Uri.encodeComponent(recipeId)}/execution-sessions',
          body: {'servings': servings}) as Map);
}

/// Network toota ya server ka jawab nahi aaya: write hua ya nahi, pata nahi.
bool isAmbiguousError(Object e) {
  if (e is! ApiException) return true;
  if (e.isNetwork) return true;
  return e.status >= 500 && e.code != 'KITCHEN_BUSY' && e.code != 'GROCERY_LIST_BUSY';
}

/// Backend error -> user ka message.
String kitchenErrorMessage(Object e) {
  if (e is! ApiException) return 'Something went wrong. Please try again.';
  switch (e.code) {
    case 'KITCHEN_BUSY':
    case 'GROCERY_LIST_BUSY':
      return 'Your kitchen is busy saving another change. Try again in a second.';
    case 'KITCHEN_UNAVAILABLE':
    case 'GROCERY_LIST_UNAVAILABLE':
    case 'KITCHEN_RECIPE_PREVIEW_UNAVAILABLE':
      return 'My Kitchen is temporarily unavailable. Please try again shortly.';
    case 'KITCHEN_ITEM_CONFLICT':
      return 'That ingredient is already in your kitchen under another category.';
    case 'INVALID_KITCHEN_ITEM':
      return "That ingredient name isn't valid.";
    case 'FOOD_NOT_FOUND':
    case 'KITCHEN_ITEM_NOT_FOUND':
      return 'That ingredient no longer exists. Your kitchen was refreshed.';
    case 'GROCERY_LIST_NOT_FOUND':
    case 'GROCERY_LIST_ITEM_NOT_FOUND':
      return 'This item changed (the list may have been regenerated). Your list was refreshed.';
    case 'GROCERY_LIST_ARCHIVED':
      return "This shopping list is archived and can't be changed.";
    case 'KITCHEN_TRANSFER_MAPPING_CONFLICT':
    case 'INVALID_KITCHEN_TRANSFER':
      return "This item couldn't be added to your kitchen.";
    case 'UNSUPPORTED_KITCHEN_DIETARY_RESTRICTIONS':
      return "One of your dietary preferences isn't supported for kitchen recipes yet. Update it in your profile.";
    case 'PROFILE_NOT_FOUND':
      return 'Finish setting up your profile to get kitchen recipes.';
  }
  if (e.isNetwork) return e.message;
  if (e.status >= 500) return "The server didn't respond properly. Please try again.";
  return e.message;
}
