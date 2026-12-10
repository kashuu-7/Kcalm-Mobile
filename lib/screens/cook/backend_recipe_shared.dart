import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/meal_plan.dart';
import '../../state/app_state.dart';
import '../../state/kitchen_state.dart';
import '../../widgets/common.dart';
import 'backend_recipe_player.dart';

/// Backend recipe ka ek ingredient (recipe detail ya cooking snapshot se)
class RecipeIngredientView {
  const RecipeIngredientView(
      {required this.name,
      required this.foodId,
      required this.quantity,
      required this.unit,
      required this.grams,
      required this.note});

  final String name;
  final String? foodId;
  final double? quantity; // display_quantity number ho to
  final String unit; // display_unit ya 'g'
  final double? grams;
  final String? note; // "chopped" waghera

  static List<RecipeIngredientView> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final rows = raw.whereType<Map>().toList()
      ..sort((a, b) => ((a['position'] as num?) ?? 0)
          .compareTo((b['position'] as num?) ?? 0));
    return [
      for (final m in rows)
        RecipeIngredientView(
          name: (m['food_name'] ?? m['name'] ?? '').toString(),
          foodId: m['food_id']?.toString(),
          quantity: parseQuantity(m['display_quantity']?.toString()),
          unit: (m['display_quantity'] != null
                  ? (m['display_unit'] ?? '')
                  : 'g')
              .toString(),
          grams: (m['quantity_grams'] as num?)?.toDouble(),
          note: (m['preparation_note'] as String?)?.trim().isEmpty == true
              ? null
              : m['preparation_note'] as String?,
        ),
    ];
  }

  /// "2", "0.5", "1/2", "1 1/2" → number. Na samjhe to null.
  static double? parseQuantity(String? text) {
    if (text == null) return null;
    final t = text.trim();
    if (t.isEmpty) return null;
    final mixed = RegExp(r'^(\d+)\s+(\d+)/(\d+)$').firstMatch(t);
    if (mixed != null) {
      final d = int.parse(mixed[3]!);
      return d == 0 ? null : int.parse(mixed[1]!) + int.parse(mixed[2]!) / d;
    }
    final frac = RegExp(r'^(\d+)/(\d+)$').firstMatch(t);
    if (frac != null) {
      final d = int.parse(frac[2]!);
      return d == 0 ? null : int.parse(frac[1]!) / d;
    }
    return double.tryParse(t.replaceAll(',', '.'));
  }

  /// Amount, factor (servings) ke hisaab se
  String amount([double factor = 1]) {
    final q = quantity ?? grams;
    if (q == null) return '';
    final v = q * factor;
    final s = (v - v.roundToDouble()).abs() < .05
        ? v.round().toString()
        : v.toStringAsFixed(1);
    final u = quantity != null ? unit : 'g';
    return u.isEmpty ? s : '$s $u';
  }

  /// Kitchen mein maujood ya shopping list par pehle se?
  bool haveIn(KitchenState k) {
    final n = name.toLowerCase().trim();
    final inKitchen = k.items.any((i) =>
        i.available &&
        ((foodId != null && i.foodId == foodId) ||
            i.name.toLowerCase().trim() == n));
    if (inKitchen) return true;
    return k.grocery.any((g) => g.name.toLowerCase().trim() == n);
  }
}

/// "Add missing to list": jo kitchen mein nahi aur list par bhi nahi, wo shopping list mein.
Future<void> addMissingToShoppingList(
    BuildContext context, List<RecipeIngredientView> ingredients,
    {double factor = 1}) async {
  final k = context.read<KitchenState>();
  if (k.listId == null) await k.loadGrocery();
  if (!context.mounted) return;
  if (k.listId == null) {
    showToast(context, 'Your shopping list is not ready yet.');
    return;
  }
  final missing = ingredients.where((g) => !g.haveIn(k)).toList();
  if (missing.isEmpty) {
    showToast(context, 'Everything is already in your kitchen or on your list.');
    return;
  }
  var added = 0;
  String? error;
  for (final g in missing) {
    final amount = g.amount(factor);
    error = await k.addGroceryItem(
        g.name, amount.isEmpty ? '1' : amount, 'other');
    if (error != null) break;
    added++;
  }
  if (!context.mounted) return;
  if (error != null && added == 0) {
    showToast(context, error);
  } else {
    showToast(context,
        '$added ingredient${added == 1 ? '' : 's'} added to your shopping list.');
  }
}

/// Plan ka meal pakana: session shuru karke player kholo.
Future<void> openBackendCooking(
    BuildContext context, AppState state, MealPlanMeal meal) async {
  try {
    final snapshot = await state.startBackendRecipe(meal);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => BackendRecipePlayerScreen(
            state: state, meal: meal, snapshot: snapshot)));
  } catch (error) {
    if (context.mounted) showToast(context, 'Could not open recipe: $error');
  }
}

/// Player ka ek step, Steps screen ke liye
class BackendStepView {
  const BackendStepView(
      {required this.title, required this.detail, required this.seconds});
  final String title;
  final String detail;
  final int? seconds;
}
