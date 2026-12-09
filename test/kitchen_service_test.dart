import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/kitchen_service.dart';

class _Reply {
  const _Reply(this.body, [this.status = 200]);
  final Object? body;
  final int status;
}

class _QueueClient extends http.BaseClient {
  _QueueClient(this.replies);
  final List<_Reply> replies;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final r = replies.removeAt(0);
    final text = r.body == null ? '' : jsonEncode(r.body);
    return http.StreamedResponse(Stream.value(utf8.encode(text)), r.status, request: request);
  }
}

Map<String, dynamic> _body(http.BaseRequest r) =>
    jsonDecode((r as http.Request).body) as Map<String, dynamic>;

void main() {
  test('food categories map to Kitchen groups like the handoff table', () {
    expect(kitchenCategoryForFood('vegetable'), 'produce');
    expect(kitchenCategoryForFood('Starchy Vegetable'), 'produce');
    expect(kitchenCategoryForFood('protein'), 'meat_seafood');
    expect(kitchenCategoryForFood('fat'), 'pantry');
    expect(kitchenCategoryForFood('grain'), 'grains');
    expect(kitchenCategoryForFood(null), 'other');
    expect(kitchenCategoryForFood('spice'), 'other');
  });

  test('kitchen items are paged until total is reached', () async {
    final item = {
      'id': 'k1',
      'food_id': 'f1',
      'name': 'Egg',
      'category': 'meat_seafood',
      'available': true,
    };
    final client = _QueueClient([
      _Reply({'items': List.filled(100, item), 'total': 101, 'limit': 100, 'offset': 0}),
      _Reply({'items': [item], 'total': 101, 'limit': 100, 'offset': 100}),
    ]);
    final service = KitchenService(ApiClient(TokenStore(), client: client));

    final items = await service.items();

    expect(items.length, 101);
    expect(client.requests.map((r) => r.url.queryParameters['offset']), ['0', '100']);
    expect(client.requests.first.url.path, '/api/v1/kitchen/items');
  });

  test('untick sends only {available:false}', () async {
    final client = _QueueClient([
      _Reply({'id': 'k1', 'food_id': null, 'name': 'Paprika', 'category': 'pantry', 'available': false}),
    ]);
    final service = KitchenService(ApiClient(TokenStore(), client: client));

    final item = await service.setAvailable('k1', false);

    expect(client.requests.single.method, 'PATCH');
    expect(client.requests.single.url.path, '/api/v1/kitchen/items/k1');
    expect(_body(client.requests.single), {'available': false});
    expect(item.available, isFalse);
    expect(item.foodId, isNull);
  });

  test('bought uses kitchen-transfer PUT with an empty body', () async {
    final client = _QueueClient([
      _Reply({'status': 'transferred', 'checked': true}),
    ]);
    final service = KitchenService(ApiClient(TokenStore(), client: client));

    await service.transferToKitchen('list-1', 'item-1');

    expect(client.requests.single.method, 'PUT');
    expect(client.requests.single.url.path, '/api/v1/grocery-lists/list-1/items/item-1/kitchen-transfer');
    expect(_body(client.requests.single), <String, dynamic>{});
  });

  test('recipe preview sends the strict contract and parses missing ingredients', () async {
    final client = _QueueClient([
      _Reply({
        'items': [
          {
            'recipe_id': 'r1',
            'image_url': null,
            'name': 'Broccoli Rice Frittata',
            'servings': 1,
            'total_time_minutes': 18,
            'required_equipment': ['stovetop'],
            'per_serving_nutrition': [
              {'code': 'calories', 'amount': 488.4},
              {'code': 'protein', 'amount': 26},
            ],
            'nutrition_complete': true,
            'matched_ingredient_count': 3,
            'missing_ingredient_count': 1,
            'missing_ingredients': [
              {'food_id': 'f9', 'name': 'Egg'}
            ],
          }
        ],
        'total': 1,
        'limit': 12,
        'offset': 0,
        'allergy_filtering_supported': true,
        'unsupported_allergies': [],
        'quantity_limitation': 'Quantities are not assessed.',
        'allergy_limitation': 'Cross-contact is not assessed.',
      }),
    ]);
    final service = KitchenService(ApiClient(TokenStore(), client: client));

    final r = await service.preview(mealType: 'dinner', maxMinutes: 240, maxMissing: 2, offset: 0);

    expect(_body(client.requests.single), {
      'meal_type': 'dinner',
      'max_total_time_minutes': 240,
      'max_missing_ingredients': 2,
      'require_complete_nutrition': true,
      'limit': 12,
      'offset': 0,
    });
    final recipe = r.items.single;
    expect(recipe.perServingAmount('calories'), 488);
    expect(recipe.perServingAmount('fat'), isNull); // na ho to null, zero nahi
    expect(recipe.missing.single.name, 'Egg');
    expect(recipe.matchFraction, 0.75);
    expect(r.notes, ['Quantities are not assessed.', 'Cross-contact is not assessed.']);
  });

  test('busy and network errors are classified for no automatic retry', () async {
    final client = _QueueClient([
      _Reply({
        'error': {'code': 'KITCHEN_BUSY', 'message': 'busy', 'details': {}}
      }, 503),
    ]);
    final service = KitchenService(ApiClient(TokenStore(), client: client));

    try {
      await service.setAvailable('k1', true);
      fail('expected an error');
    } on ApiException catch (e) {
      expect(e.code, 'KITCHEN_BUSY');
      expect(isAmbiguousError(e), isFalse); // lock timeout: commit nahi hua
      expect(kitchenErrorMessage(e), contains('busy'));
    }
    expect(isAmbiguousError(ApiException(0, 'offline')), isTrue);
    expect(isAmbiguousError(ApiException(502, 'bad gateway')), isTrue);
  });
}
