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

Map<String, dynamic> _plan(String date, {String id = 'plan-1'}) => {
      'meal_plan_id': id,
      'plan_date': date,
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
          'nutrition': {'calories': 500, 'protein': 25},
        }
      ],
      'daily_totals': {'calories': 500},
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
      'candidate_count': 10,
      'created_at': '2026-12-03T08:00:00Z',
      'updated_at': '2026-12-03T08:00:00Z',
    };

String _emptyList() => jsonEncode({'items': [], 'total': 0});

String _listWith(String date, String id) => jsonEncode({
      'items': [
        {
          'meal_plan_id': id,
          'plan_date': date,
          'status': 'generated',
          'solver_status': 'optimal',
          'daily_totals': {'calories': 500},
          'within_preferred_tolerance': true,
          'created_at': '2026-12-03T08:00:00Z',
          'updated_at': '2026-12-03T08:00:00Z',
        },
      ],
      'total': 1,
    });

String _error(String code) => jsonEncode({
      'error': {'code': code, 'message': 'x'}
    });

void main() {
  test('explicit create posts weekly plan and returns the requested day',
      () async {
    final client = _QueueClient([
      jsonEncode({
        'weekly_plan_id': 'week-1',
        'start_date': '2026-12-03',
        'end_date': '2026-12-09',
        'daily_plans': [
          _plan('2026-12-03', id: 'plan-3'),
          _plan('2026-12-04', id: 'plan-4'),
        ],
      }),
    ], statuses: [
      201
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.createForDate(DateTime(2026, 12, 3));

    expect(client.requests, hasLength(1));
    expect(client.requests.single.method, 'POST');
    expect(client.requests.single.url.path, endsWith('/weekly-meal-plans'));
    expect(
        (client.requests.single as http.Request).body, contains('2026-12-03'));
    expect(result.mealPlanId, 'plan-3');
    expect(result.planDate, '2026-12-03');
  });

  test('uses the existing plan when the weekly plan already exists (409)',
      () async {
    final client = _QueueClient([
      _error('WEEKLY_PLAN_ALREADY_EXISTS'),
      _listWith('2026-12-03', 'plan-3'),
      jsonEncode(_plan('2026-12-03', id: 'plan-3')),
    ], statuses: [
      409,
      200,
      200
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.createForDate(DateTime(2026, 12, 3));

    expect(client.requests, hasLength(3));
    expect(result.mealPlanId, 'plan-3');
  });

  test('creates a single-day plan when nothing exists for the date', () async {
    final client = _QueueClient([
      _error('DAILY_PLAN_ALREADY_EXISTS_FOR_WEEK'),
      _emptyList(),
      jsonEncode(_plan('2026-12-03', id: 'plan-new')),
    ], statuses: [
      409,
      200,
      201
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.createForDate(DateTime(2026, 12, 3));

    expect(client.requests, hasLength(3));
    expect(client.requests[2].method, 'POST');
    expect(client.requests[2].url.path, endsWith('/meal-plans'));
    expect((client.requests[2] as http.Request).body, contains('plan_date'));
    expect(result.mealPlanId, 'plan-new');
  });

  test('does not create anything when the plan already exists', () async {
    final client = _QueueClient([
      _error('WEEKLY_PLAN_ALREADY_EXISTS'),
      _listWith('2026-12-03', 'plan-3'),
      jsonEncode(_plan('2026-12-03', id: 'plan-3')),
    ], statuses: [
      409,
      200,
      200
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    final result = await service.createForDate(DateTime(2026, 12, 3));

    expect(client.requests, hasLength(3));
    expect(client.requests.first.method, 'POST');
    expect(client.requests.skip(1).every((r) => r.method == 'GET'), isTrue);
    expect(result.mealPlanId, 'plan-3');
  });

  test('weekly infeasibility is surfaced without daily-generation fallback',
      () async {
    final client = _QueueClient([
      jsonEncode({
        'error': {
          'code': 'WEEKLY_PLAN_INFEASIBLE',
          'message': 'Weekly meal plan could not be generated.',
          'details': {
            'failed_date': '2026-12-03',
            'cause_code': 'MEAL_PLAN_INFEASIBLE',
            'cause_details': {
              'infeasibility_reasons': ['no_eligible_candidates'],
            },
          },
        },
      }),
    ], statuses: [
      422
    ]);
    final service = MealPlanService(ApiClient(TokenStore(), client: client));

    await expectLater(
      service.createForDate(DateTime(2026, 12, 3)),
      throwsA(isA<ApiException>()
          .having((error) => error.code, 'code', 'WEEKLY_PLAN_INFEASIBLE')
          .having((error) => error.details?['failed_date'], 'failed date',
              '2026-12-03')),
    );

    expect(client.requests, hasLength(1));
    expect(client.requests.single.method, 'POST');
    expect(client.requests.single.url.path, endsWith('/weekly-meal-plans'));
  });
}
