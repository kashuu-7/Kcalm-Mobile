import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/meal_plan_service.dart';

class _QueueClient extends http.BaseClient {
  _QueueClient(this.responses, {this.statuses = const []});

  final List<String> responses;
  final List<int> statuses;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final body = responses.removeAt(0);
    final status = statuses.isEmpty ? 200 : statuses.removeAt(0);
    return http.StreamedResponse(Stream.value(utf8.encode(body)), status,
        request: request);
  }
}

void main() {
  test('fetches list by selected date, then detail for the matching plan',
      () async {
    final client = _QueueClient([
      jsonEncode({
        'items': [
          {
            'meal_plan_id': 'plan-42',
            'plan_date': '2026-12-02',
            'status': 'generated',
            'solver_status': 'optimal',
            'daily_totals': {'calories': 1250.5},
            'within_preferred_tolerance': true,
            'created_at': '2026-12-02T08:00:00Z',
            'updated_at': '2026-12-02T08:00:00Z',
          },
        ],
        'total': 1,
      }),
      jsonEncode({
        'meal_plan_id': 'plan-42',
        'plan_date': '2026-12-02',
        'status': 'generated',
        'solver_status': 'optimal',
        'meals': [
          {
            'id': 'item-1',
            'image_url': null,
            'meal_type': 'breakfast',
            'recipe_id': 'recipe-1',
            'recipe_name': 'Backend oats',
            'servings': 1.5,
            'position': 1,
            'scheduled_time': null,
            'nutrition': {'calories': 500, 'protein': 25, 'custom_nutrient': 3},
          }
        ],
        'daily_totals': {'calories': 500, 'custom_nutrient': 3},
        'targets': {
          'calories': 2000,
          'protein_g': 120,
          'carbohydrates_g': 220,
          'fat_g': 65,
          'micronutrients': [
            {
              'code': 'iron',
              'name': 'Iron',
              'target': 14,
              'unit': 'mg',
              'minimum_target': null,
              'upper_limit': 45,
              'upper_limit_type': 'UL'
            }
          ]
        },
        'deviations': [],
        'micronutrient_coverage': [],
        'within_preferred_tolerance': true,
        'objective_value': null,
        'solve_time_seconds': 0.1,
        'candidate_count': 10,
        'created_at': '2026-12-02T08:00:00Z',
        'updated_at': '2026-12-02T08:00:00Z',
      }),
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.loadForDate(DateTime(2026, 12, 2, 18));

    expect(client.requests, hasLength(2));
    expect(client.requests[0].url.path, endsWith('/meal-plans'));
    expect(client.requests[0].url.queryParameters['plan_date'], '2026-12-02');
    expect(client.requests[1].url.path, endsWith('/meal-plans/plan-42'));
    expect(result?.mealPlanId, 'plan-42');
    expect(result?.meals.single.recipeName, 'Backend oats');
    expect(result?.meals.single.imageUrl, isNull);
    expect(result?.meals.single.scheduledTime, isNull);
    expect(result?.meals.single.nutrition['custom_nutrient'], 3);
    expect(result?.dailyTotals['custom_nutrient'], 3);
    expect(result?.targets.micronutrients.single.code, 'iron');
  });

  test('returns null and does not create a plan when selected date is empty',
      () async {
    final client = _QueueClient([
      jsonEncode({'items': [], 'total': 0})
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.loadForDate(DateTime(2026, 12, 3));

    expect(result, isNull);
    expect(client.requests, hasLength(1));
  });

  test('matches plan dates exactly', () async {
    final client = _QueueClient([
      jsonEncode({
        'items': [
          {
            'meal_plan_id': 'wrong',
            'plan_date': '2026-12-020',
            'status': 'generated',
            'solver_status': 'optimal',
            'daily_totals': {},
            'within_preferred_tolerance': true,
            'created_at': 'x',
            'updated_at': 'x'
          }
        ],
        'total': 1
      })
    ]);
    final result =
        await MealPlanService(ApiClient(TokenStore(), client: client))
            .loadForDate(DateTime(2026, 12, 2));
    expect(result, isNull);
    expect(client.requests, hasLength(1));
  });

  test('surfaces API errors from meal-plan retrieval', () async {
    final client = _QueueClient([
      jsonEncode({
        'error': {
          'code': 'INVALID_TOKEN',
          'message': 'Sign in again.',
          'details': {}
        }
      })
    ], statuses: [
      401
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));
    await expectLater(service.loadForDate(DateTime(2026, 12, 2)),
        throwsA(isA<ApiException>()));
  });
}
