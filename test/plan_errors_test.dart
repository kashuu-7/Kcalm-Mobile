import 'package:flutter_test/flutter_test.dart';
import 'package:kcalm/core/api_client.dart';
import 'package:kcalm/core/plan_errors.dart';

void main() {
  test('weekly infeasible with no eligible recipes reads as a filter problem, not JSON', () {
    final e = ApiException(422, 'Weekly meal plan could not be generated.',
        code: 'WEEKLY_PLAN_INFEASIBLE',
        details: {
          'failed_date': '2026-12-09',
          'cause_code': 'MEAL_PLAN_INFEASIBLE',
          'cause_details': {
            'infeasibility_reasons': ['no_eligible_candidates'],
          },
        });

    final text = friendlyPlanError(e);

    expect(text, contains('eating style'));
    expect(text, isNot(contains('{')));
    expect(text, isNot(contains('WEEKLY_PLAN_INFEASIBLE')));
    expect(isRecipeShortage(e), isTrue);
  });

  test('infeasible for targets gets the targets message', () {
    final e = ApiException(422, 'x', code: 'MEAL_PLAN_INFEASIBLE', details: {
      'infeasibility_reasons': ['calorie_target_unreachable'],
    });
    expect(friendlyPlanError(e), contains('calorie and macro targets'));
  });

  test('other errors keep the backend message or a generic server line', () {
    expect(friendlyPlanError(ApiException(400, 'Pick a valid date.')), 'Pick a valid date.');
    expect(friendlyPlanError(ApiException(503, 'x')), contains("didn't respond"));
    expect(isRecipeShortage(ApiException(503, 'x')), isFalse);
  });
}
