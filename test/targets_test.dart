import 'package:flutter_test/flutter_test.dart';
import 'package:kcalm/data/sample_data.dart';
import 'package:kcalm/models/models.dart';
import 'package:kcalm/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Mifflin–St Jeor targets for the sample profile', () {
    final t = Targets.compute(UserProfile.sample());
    expect(t.bmr, 1659); // 10*70 + 6.25*175 - 5*28 + 5
    expect(t.tdee, 2281); // × 1.375 (light)
    expect(t.kcal, 2280); // maintain, rounded to 10
    expect(t.protein, 140); // 2.0 g/kg
    expect(t.fat, 68); // 27% of calories
    expect(t.protein * 4 + t.carbs * 4 + t.fat * 9, closeTo(t.kcal, 6));
  });

  test('Goal adjusts calories', () {
    final p = UserProfile.sample()..goal = Goal.lose;
    expect(Targets.compute(p).kcal, 1830);
    p.goal = Goal.build;
    expect(Targets.compute(p).kcal, 2580);
  });

  test('Daily plan is portioned to land within 5% of the target', () {
    final s = AppState();
    final total = s.planTotal().kcal;
    expect((total - s.targets.kcal).abs() / s.targets.kcal, lessThanOrEqualTo(0.05));
  });

  test('Swapping keeps the slot and clears its log', () {
    final s = AppState();
    s.logged.add('lunch');
    s.swapMeal('lunch', 'chickpea');
    expect(s.plan['lunch'], 'chickpea');
    expect(s.logged.contains('lunch'), isFalse);
    expect(meals['chickpea']!.slot, 'lunch');
  });

  test('Ingredient amounts scale with servings', () {
    expect(const Ingredient('Lemon', 0.5, '').amountFor(1), '½');
    expect(const Ingredient('Lemon', 0.5, '').amountFor(2), '1');
    expect(const Ingredient('Chicken', 150, 'g').amountFor(3), '450 g');
  });
}
