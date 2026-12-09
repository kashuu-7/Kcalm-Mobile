import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/models/meal_plan.dart';
import 'package:kcalm/services/meal_plan_service.dart';
import 'package:kcalm/state/app_state.dart';
import 'package:kcalm/widgets/backend_meal_plan_view.dart';

class _SwapClient extends http.BaseClient {
  final requests = <http.Request>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final typed = request as http.Request;
    requests.add(typed);
    final path = typed.url.path;
    Object response;
    if (path.endsWith('/recipes/candidates/preview')) {
      response = _candidateResponse;
    } else if (path.endsWith('/items/item-1/swap')) {
      response = _plan(recipeId: 'new-recipe', recipeName: 'Turkey rice');
    } else if (path.endsWith('/logs')) {
      response = <Object>[];
    } else if (path.endsWith('/actual-summary')) {
      response = {'actual_totals': <String, double>{}};
    } else {
      throw StateError('Unexpected request: ${typed.method} $path');
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      path.endsWith('/items/item-1/swap') ? 200 : 200,
      request: typed,
    );
  }
}

final Map<String, dynamic> _candidateResponse = {
  'candidates': [
    {
      'recipe_id': 'new-recipe',
      'image_url': null,
      'name': 'Turkey rice',
      'servings': 2.0,
      'total_time_minutes': 20,
      'meal_tags': ['lunch'],
      'tags': [],
      'required_equipment': [],
      'total_nutrition': [
        {'code': 'calories', 'name': 'Calories', 'amount': 700, 'unit': 'kcal'},
        {'code': 'protein', 'name': 'Protein', 'amount': 60, 'unit': 'g'},
        {
          'code': 'carbohydrates',
          'name': 'Carbohydrates',
          'amount': 80,
          'unit': 'g'
        },
        {'code': 'fat', 'name': 'Fat', 'amount': 20, 'unit': 'g'},
      ],
      'per_serving_nutrition': [
        {'code': 'calories', 'name': 'Calories', 'amount': 350, 'unit': 'kcal'},
        {'code': 'protein', 'name': 'Protein', 'amount': 30, 'unit': 'g'},
        {
          'code': 'carbohydrates',
          'name': 'Carbohydrates',
          'amount': 40,
          'unit': 'g'
        },
        {'code': 'fat', 'name': 'Fat', 'amount': 10, 'unit': 'g'},
      ],
      'nutrition_complete': true,
      'missing_nutrient_codes': [],
      'preference_match_count': 0,
      'matched_preference_food_names': [],
      'matched_preference_tags': [],
    },
  ],
  'total_eligible': 1,
  'exclusion_summary': <String, int>{},
  'excluded': <Object>[],
  'allergy_filtering_supported': true,
  'unsupported_dietary_restrictions': <String>[],
  'filter_order': <String>[],
};

Map<String, dynamic> _plan(
        {String recipeId = 'old-recipe', String recipeName = 'Old lunch'}) =>
    {
      'meal_plan_id': 'plan-1',
      'plan_date': '2026-12-03',
      'status': 'generated',
      'solver_status': 'optimal',
      'meals': [
        {
          'id': 'item-1',
          'image_url': null,
          'meal_type': 'lunch',
          'recipe_id': recipeId,
          'recipe_name': recipeName,
          'servings': 1.0,
          'position': 1,
          'scheduled_time': null,
          'nutrition': {
            'calories': 500,
            'protein': 25,
            'carbohydrates': 50,
            'fat': 15,
          },
        },
      ],
      'daily_totals': {'calories': 500, 'protein_g': 25},
      'targets': {
        'calories': 2000,
        'protein_g': 120,
        'carbohydrates_g': 220,
        'fat_g': 65,
        'micronutrients': [],
      },
      'deviations': [],
      'micronutrient_coverage': [],
      'within_preferred_tolerance': true,
      'objective_value': null,
      'solve_time_seconds': 0.1,
      'candidate_count': 3,
      'created_at': '2026-12-03T08:00:00Z',
      'updated_at': '2026-12-03T08:00:00Z',
    };

Future<(AppState, _SwapClient)> _mountPicker(WidgetTester tester) async {
  final client = _SwapClient();
  final state = AppState(
    mealPlanService: MealPlanService(ApiClient(TokenStore(), client: client)),
  )
    ..backendMealPlan = MealPlanDetails.fromJson(_plan())
    ..mealPlanDate = '2026-12-03';
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: BackendMealPlanView(state: state)),
  ));
  return (state, client);
}

void main() {
  testWidgets('tapping Swap opens alternatives without replacing the meal',
      (tester) async {
    final (state, client) = await _mountPicker(tester);

    await tester.tap(find.byTooltip('Swap Old lunch'));
    await tester.pumpAndSettle();

    expect(find.text('Swap lunch'), findsOneWidget);
    expect(find.text('Turkey rice'), findsOneWidget);
    expect(client.requests, hasLength(1));
    expect(client.requests.single.url.path,
        endsWith('/recipes/candidates/preview'));
    expect(client.requests.single.method, 'POST');
    final body =
        jsonDecode(client.requests.single.body) as Map<String, dynamic>;
    expect(body['meal_type'], 'lunch');
    expect(body['excluded_recipe_ids'], ['old-recipe']);
    expect(
      client.requests.where((request) => request.url.path.endsWith('/swap')),
      isEmpty,
    );
    expect(state.backendMealPlan!.meals.single.recipeId, 'old-recipe');
  });

  testWidgets('confirming a selected alternative posts its recipe ID',
      (tester) async {
    final (state, client) = await _mountPicker(tester);

    await tester.tap(find.byTooltip('Swap Old lunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turkey rice', skipOffstage: false).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Swap to Turkey rice'));
    await tester.pumpAndSettle();

    final swapRequest = client.requests.singleWhere(
        (request) => request.url.path.endsWith('/items/item-1/swap'));
    expect(swapRequest.method, 'POST');
    expect(jsonDecode(swapRequest.body), {'recipe_id': 'new-recipe'});
    expect(state.backendMealPlan!.meals.single.recipeId, 'new-recipe');
    expect(
        client.requests
            .any((request) => request.url.path.endsWith('/actual-summary')),
        isTrue);
  });
}
