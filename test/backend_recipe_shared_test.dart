import 'package:flutter_test/flutter_test.dart';
import 'package:kcalm/screens/cook/backend_recipe_shared.dart';

void main() {
  group('RecipeIngredientView.parseQuantity', () {
    test('plain, decimal, fraction and mixed numbers', () {
      expect(RecipeIngredientView.parseQuantity('2'), 2);
      expect(RecipeIngredientView.parseQuantity('0.5'), .5);
      expect(RecipeIngredientView.parseQuantity('1,5'), 1.5);
      expect(RecipeIngredientView.parseQuantity('1/2'), .5);
      expect(RecipeIngredientView.parseQuantity('1 1/2'), 1.5);
    });

    test('unknown text gives null', () {
      expect(RecipeIngredientView.parseQuantity(null), isNull);
      expect(RecipeIngredientView.parseQuantity(''), isNull);
      expect(RecipeIngredientView.parseQuantity('a pinch'), isNull);
      expect(RecipeIngredientView.parseQuantity('1/0'), isNull);
    });
  });

  group('RecipeIngredientView.listFrom', () {
    final list = RecipeIngredientView.listFrom([
      {
        'food_name': 'Rice',
        'food_id': 'f2',
        'quantity_grams': 150,
        'display_quantity': null,
        'display_unit': null,
        'position': 2,
      },
      {
        'food_name': 'Egg',
        'food_id': 'f1',
        'quantity_grams': 100,
        'display_quantity': '2',
        'display_unit': 'pcs',
        'preparation_note': 'boiled',
        'position': 1,
      },
    ]);

    test('sorted by position', () {
      expect(list.map((e) => e.name), ['Egg', 'Rice']);
    });

    test('display quantity wins, grams as fallback, scaled by factor', () {
      expect(list[0].amount(), '2 pcs');
      expect(list[0].amount(1.5), '3 pcs');
      expect(list[0].note, 'boiled');
      expect(list[1].amount(), '150 g');
      expect(list[1].amount(.5), '75 g');
    });

    test('non-list input is empty', () {
      expect(RecipeIngredientView.listFrom(null), isEmpty);
      expect(RecipeIngredientView.listFrom({'a': 1}), isEmpty);
    });
  });
}
