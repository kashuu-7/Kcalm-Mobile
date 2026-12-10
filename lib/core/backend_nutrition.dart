import '../models/meal_plan.dart';
import '../state/app_state.dart';
import '../state/progress_state.dart';

/// Backend nutrition maps mein naam alag ho sakte hain (calories / energy_kcal…).
/// Pehla jo mile wo lo, warna 0.
double nutrientOf(Map<String, double> values, List<String> keys) {
  for (final key in keys) {
    final v = values[key];
    if (v != null) return v;
  }
  return 0;
}

const kcalKeys = ['calories', 'energy_kcal'];
const proteinKeys = ['protein_g', 'protein'];
const carbsKeys = ['carbohydrates_g', 'carbohydrates', 'carbs'];
const fatKeys = ['fat_g', 'fat'];

double mealKcal(MealPlanMeal m) => nutrientOf(m.nutrition, kcalKeys);
double mealProtein(MealPlanMeal m) => nutrientOf(m.nutrition, proteinKeys);
double mealCarbs(MealPlanMeal m) => nutrientOf(m.nutrition, carbsKeys);
double mealFat(MealPlanMeal m) => nutrientOf(m.nutrition, fatKeys);

/// Aaj ka asal khaya: plan ke log kiye meals + snacks
class EatenToday {
  const EatenToday(this.kcal, this.protein, this.carbs, this.fat);
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  factory EatenToday.of(AppState s, ProgressState p) {
    final a = s.backendActualTotals;
    final sn = p.snackTotals;
    return EatenToday(
      nutrientOf(a, kcalKeys) + (sn['calories'] ?? 0),
      nutrientOf(a, proteinKeys) + (sn['protein_g'] ?? 0),
      nutrientOf(a, carbsKeys) + (sn['carbohydrates_g'] ?? 0),
      nutrientOf(a, fatKeys) + (sn['fat_g'] ?? 0),
    );
  }

  /// Target mein se kitna baqi (manfi nahi)
  int kcalLeft(int target) => (target - kcal).clamp(0, target.toDouble()).round();
}

String slotLabelOf(String mealType) => mealType
    .replaceAll('_', ' ')
    .split(' ')
    .map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}')
    .join(' ');

/// "08:30:00" ya ISO time → "08:30"
String? hhmmOf(String? time) {
  if (time == null || time.isEmpty) return null;
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(time);
  if (m == null) return null;
  return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
}
