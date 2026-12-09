import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/grocery_service.dart';

class _QueueClient extends http.BaseClient {
  _QueueClient(this.responses);
  final List<String> responses;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(responses.removeAt(0))),
      200,
      request: request,
    );
  }
}

void main() {
  test('recipe preview sends only supported backend filter fields', () async {
    final client = _QueueClient([
      jsonEncode({
        'candidates': [
          {
            'recipe_id': 'recipe-1',
            'name': 'Kitchen lentils',
            'per_serving_nutrition': [],
          }
        ],
        'unsupported_dietary_restrictions': [],
      })
    ]);
    final service = GroceryService(ApiClient(TokenStore(), client: client));

    final result = await service.recipeCandidates(
      mealType: 'dinner',
      maxMinutes: 30,
    );

    expect(client.requests.single.url.path, endsWith('/recipes/candidates/preview'));
    final request = client.requests.single as http.Request;
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body['meal_type'], 'dinner');
    expect(body['max_total_time_minutes'], 30);
    expect(body['required_nutrient_codes'], ['calories', 'protein', 'carbohydrates', 'fat']);
    expect(body.containsKey('ingredients'), isFalse);
    expect((result['candidates'] as List).single['recipe_id'], 'recipe-1');
  });

  test('recipe detail and cooking actions use the existing backend routes', () async {
    final client = _QueueClient([
      jsonEncode({'id': 'recipe-1', 'ingredients': [], 'steps': []}),
      jsonEncode({'session_id': 'session-1', 'current_step_index': 0}),
      jsonEncode({'session_id': 'session-1', 'current_step_index': 1}),
      jsonEncode({'session_id': 'session-1', 'status': 'completed'}),
    ]);
    final service = GroceryService(ApiClient(TokenStore(), client: client));

    await service.recipeDetails('recipe-1');
    await service.startRecipeExecution('recipe-1', 1);
    await service.completeExecutionStep('session-1', 0);
    await service.completeExecution('session-1');

    expect(client.requests.map((request) => request.url.path), [
      '/api/v1/recipes/recipe-1',
      '/api/v1/recipes/recipe-1/execution-sessions',
      '/api/v1/recipe-execution-sessions/session-1/steps/0/complete',
      '/api/v1/recipe-execution-sessions/session-1/complete',
    ]);
  });
}
