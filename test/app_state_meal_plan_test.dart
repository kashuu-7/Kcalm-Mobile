import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/token_store.dart';
import 'package:kcalm/services/meal_plan_service.dart';
import 'package:kcalm/state/app_state.dart';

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

class _WaitingClient extends http.BaseClient {
  final requests = <http.BaseRequest>[];
  final response = Completer<http.StreamedResponse>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return response.future;
  }
}

void main() {
  test('empty load is read-only', () async {
    final client = _QueueClient([
      jsonEncode({'items': [], 'total': 0})
    ]);
    final state = AppState(
      mealPlanService: MealPlanService(ApiClient(TokenStore(), client: client)),
    );

    await state.loadMealPlanForDate(DateTime(2026, 12, 3));

    expect(state.backendMealPlan, isNull);
    expect(state.mealPlanError, isNull);
    expect(client.requests, hasLength(1));
    expect(client.requests.single.method, 'GET');
  });

  test('switching dates only fetches existing plans', () async {
    final client = _QueueClient([
      jsonEncode({'items': [], 'total': 0}),
      jsonEncode({'items': [], 'total': 0}),
    ]);
    final state = AppState(
      mealPlanService: MealPlanService(ApiClient(TokenStore(), client: client)),
    );

    await state.loadMealPlanForDate(DateTime(2026, 12, 3));
    await state.loadMealPlanForDate(DateTime(2026, 12, 4));

    expect(client.requests, hasLength(2));
    expect(client.requests.every((request) => request.method == 'GET'), isTrue);
    expect(
      client.requests
          .map((request) => request.url.queryParameters['plan_date']),
      ['2026-12-03', '2026-12-04'],
    );
  });

  test('repeated create calls for the same date share one request', () async {
    final client = _WaitingClient();
    final state = AppState(
      mealPlanService: MealPlanService(ApiClient(TokenStore(), client: client)),
    );

    final first = state.createMealPlanForDate(DateTime(2026, 12, 3));
    final second = state.createMealPlanForDate(DateTime(2026, 12, 3));

    expect(client.requests, hasLength(1));
    expect(client.requests.single.method, 'POST');
    expect(client.requests.single.url.path, endsWith('/weekly-meal-plans'));

    client.response.complete(http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode({
        'error': {
          'code': 'WEEKLY_PLAN_INFEASIBLE',
          'message': 'Unable to generate this plan.',
          'details': {
            'cause_details': {
              'infeasibility_reasons': ['no_eligible_candidates'],
            },
          },
        },
      }))),
      422,
      request: client.requests.single,
    ));
    await Future.wait([first, second]);

    expect(client.requests, hasLength(1));
    expect(state.mealPlanError, isA<ApiException>());
    expect(
      (state.mealPlanError as ApiException).details?['cause_details'],
      containsPair('infeasibility_reasons', ['no_eligible_candidates']),
    );
  });
}
