import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

const slots = <MealSlot>[
  MealSlot('breakfast', 'Breakfast', '08:15'),
  MealSlot('lunch', 'Lunch', '12:45'),
  MealSlot('snack', 'Pre-workout', '15:30'),
  MealSlot('dinner', 'Dinner', '19:30'),
];

MealSlot slotFor(String key) => slots.firstWhere((s) => s.key == key);

const _c = Color(0xFFF3EFE7);

final meals = <String, Meal>{
  'avo': Meal(
    id: 'avo', slot: 'breakfast', name: 'Avocado & Poached Egg', description: 'Sprouted grain toast, chili flakes, microgreens',
    base: Macros(380, 22, 28, 18), minutes: 10, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFCDE8B8), Color(0xFFFFE7A3), Color(0xFFE9D6B8)],
    ingredients: [Ingredient('Sprouted grain bread', 2, 'slices'), Ingredient('Avocado', 0.5, ''), Ingredient('Eggs', 2, ''), Ingredient('Chili flakes', 1, 'pinch'), Ingredient('Microgreens', 1, 'handful')],
    steps: [
      RecipeStep('Toast the bread', 'Toast the sprouted grain bread until crisp.', SceneType.chop, 120),
      RecipeStep('Poach the eggs', 'Simmer water, swirl it and poach the eggs for 3 minutes.', SceneType.cook, 180),
      RecipeStep('Smash the avocado', 'Mash the avocado with lemon and a pinch of salt.', SceneType.mix, 90),
      RecipeStep('Plate & serve', 'Top the toast with avocado, eggs and chili flakes.', SceneType.plate, 60),
    ],
  ),
  'oats': Meal(
    id: 'oats', slot: 'breakfast', name: 'Overnight Oats & Berries', description: 'Rolled oats, chia, Greek yogurt, mixed berries',
    base: Macros(360, 18, 52, 9), minutes: 5, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFF1E4CF), Color(0xFFD9C2F2), Color(0xFFFFC9D2)],
    ingredients: [Ingredient('Rolled oats', 50, 'g'), Ingredient('Chia seeds', 1, 'tbsp'), Ingredient('Greek yogurt', 100, 'g'), Ingredient('Milk', 120, 'ml'), Ingredient('Mixed berries', 80, 'g')],
    steps: [
      RecipeStep('Combine the base', 'Stir oats, chia, yogurt and milk in a jar.', SceneType.mix, 60),
      RecipeStep('Chill overnight', 'Cover and refrigerate for at least 6 hours.', SceneType.season, 30),
      RecipeStep('Top & serve', 'Add berries and a drizzle of honey.', SceneType.plate, 45),
    ],
  ),
  'omelette': Meal(
    id: 'omelette', slot: 'breakfast', name: 'Veggie Omelette & Roti', description: 'Three eggs, spinach, tomato, whole wheat roti',
    base: Macros(420, 26, 30, 20), minutes: 12, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFFFE39A), Color(0xFFBFE3A6), Color(0xFFE8CFA8)],
    ingredients: [Ingredient('Eggs', 3, ''), Ingredient('Spinach', 40, 'g'), Ingredient('Tomato', 1, ''), Ingredient('Whole wheat roti', 1, ''), Ingredient('Olive oil', 1, 'tsp')],
    steps: [
      RecipeStep('Chop the vegetables', 'Dice the tomato and roughly chop the spinach.', SceneType.chop, 90),
      RecipeStep('Whisk the eggs', 'Whisk the eggs with salt and pepper.', SceneType.mix, 60),
      RecipeStep('Cook the omelette', 'Cook in oil, add the vegetables and fold when set.', SceneType.cook, 240),
      RecipeStep('Serve', 'Plate with a warm roti.', SceneType.plate, 45),
    ],
  ),
  'chicken': Meal(
    id: 'chicken', slot: 'lunch', name: 'Grilled Lemon Herb Chicken', description: 'Tri-color quinoa, steamed broccoli, tahini lemon',
    base: Macros(540, 44, 48, 14), minutes: 15, difficulty: 'Easy',
    palette: [Color(0xFFF2C27B), Color(0xFFCDEBC9), _c],
    ingredients: [Ingredient('Chicken breast', 150, 'g'), Ingredient('Tri-color quinoa', 60, 'g dry'), Ingredient('Broccoli', 100, 'g'), Ingredient('Lemon', 0.5, ''), Ingredient('Tahini', 1, 'tbsp'), Ingredient('Fresh herbs', 1, 'tbsp')],
    steps: [
      RecipeStep('Prepare ingredients', 'Wash the broccoli, pat the chicken dry and zest half a lemon.', SceneType.chop, 120),
      RecipeStep('Season the chicken', 'Rub herbs, lemon zest, salt and pepper evenly over both sides.', SceneType.season, 180),
      RecipeStep('Grill the chicken', 'Cook 6–8 minutes, turning once, until golden and 74 °C inside.', SceneType.cook, 360),
      RecipeStep('Plate & serve', 'Slice over quinoa and broccoli, then drizzle tahini lemon.', SceneType.plate, 120),
    ],
  ),
  'chickpea': Meal(
    id: 'chickpea', slot: 'lunch', name: 'Lemon Chickpea Salad', description: 'Cucumber, tomato, red onion, feta, sumac',
    base: Macros(480, 20, 52, 20), minutes: 12, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFF2D49B), Color(0xFFCFEBC6), Color(0xFFFFC9B5)],
    ingredients: [Ingredient('Chickpeas', 1, 'can'), Ingredient('Cucumber', 1, ''), Ingredient('Tomato', 1, ''), Ingredient('Red onion', 0.25, ''), Ingredient('Feta', 40, 'g'), Ingredient('Lemon', 1, '')],
    steps: [
      RecipeStep('Rinse the chickpeas', 'Rinse and drain the chickpeas.', SceneType.chop, 60),
      RecipeStep('Dice the vegetables', 'Dice cucumber, tomato and red onion.', SceneType.chop, 180),
      RecipeStep('Make the dressing', 'Whisk lemon, olive oil and sumac.', SceneType.mix, 60),
      RecipeStep('Toss & serve', 'Toss everything together and top with feta.', SceneType.plate, 60),
    ],
  ),
  'shawarma': Meal(
    id: 'shawarma', slot: 'lunch', name: 'Chicken Shawarma Bowl', description: 'Brown rice, pickles, garlic yogurt',
    base: Macros(550, 42, 56, 15), minutes: 14, difficulty: 'Easy',
    palette: [Color(0xFFE7A867), Color(0xFFF6F2EA), Color(0xFFCDEBC9)],
    ingredients: [Ingredient('Chicken thigh', 150, 'g'), Ingredient('Brown rice', 60, 'g'), Ingredient('Shawarma spice', 1, 'tbsp'), Ingredient('Greek yogurt', 60, 'g'), Ingredient('Pickles', 30, 'g')],
    steps: [
      RecipeStep('Slice the chicken', 'Slice the chicken into thin strips.', SceneType.chop, 90),
      RecipeStep('Spice it', 'Toss with shawarma spice and a little oil.', SceneType.season, 60),
      RecipeStep('Sear', 'Sear in a hot pan for 6 minutes until charred.', SceneType.cook, 360),
      RecipeStep('Build the bowl', 'Layer rice, chicken, pickles and garlic yogurt.', SceneType.plate, 90),
    ],
  ),
  'yogurt': Meal(
    id: 'yogurt', slot: 'snack', name: 'Greek Yogurt & Wild Berries', description: 'Whipped yogurt, roasted walnuts, honey',
    base: Macros(260, 20, 24, 8), minutes: 5, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFF6F2EA), Color(0xFFC9A7EB), Color(0xFFE9C9A0)],
    ingredients: [Ingredient('Greek yogurt', 170, 'g'), Ingredient('Wild berries', 60, 'g'), Ingredient('Walnuts', 10, 'g'), Ingredient('Honey', 1, 'tsp')],
    steps: [
      RecipeStep('Whip the yogurt', 'Whisk the yogurt until light and smooth.', SceneType.mix, 45),
      RecipeStep('Top & serve', 'Add berries, walnuts and honey.', SceneType.plate, 45),
    ],
  ),
  'apple': Meal(
    id: 'apple', slot: 'snack', name: 'Apple & Peanut Butter', description: 'Crisp apple slices, natural peanut butter',
    base: Macros(210, 6, 26, 10), minutes: 3, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFFF9F8A), Color(0xFFE7C48A), Color(0xFFCDEBC9)],
    ingredients: [Ingredient('Apple', 1, ''), Ingredient('Peanut butter', 1, 'tbsp')],
    steps: [
      RecipeStep('Slice the apple', 'Core and slice the apple.', SceneType.chop, 60),
      RecipeStep('Serve', 'Serve with peanut butter for dipping.', SceneType.plate, 30),
    ],
  ),
  'chana': Meal(
    id: 'chana', slot: 'snack', name: 'Roasted Spiced Chana', description: 'Crunchy chickpeas, chaat masala, lime',
    base: Macros(190, 10, 28, 4), minutes: 20, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFE0A95E), Color(0xFFF4D9A6), Color(0xFFCDEBC9)],
    ingredients: [Ingredient('Chickpeas', 1, 'can'), Ingredient('Chaat masala', 1, 'tsp'), Ingredient('Lime', 0.5, '')],
    steps: [
      RecipeStep('Dry the chickpeas', 'Pat the chickpeas dry.', SceneType.chop, 60),
      RecipeStep('Season', 'Toss with oil and chaat masala.', SceneType.season, 60),
      RecipeStep('Air fry', 'Air fry for 15 minutes until crunchy.', SceneType.cook, 900),
      RecipeStep('Serve', 'Squeeze lime over and serve.', SceneType.plate, 30),
    ],
  ),
  'salmon': Meal(
    id: 'salmon', slot: 'dinner', name: 'Miso Glazed Salmon', description: 'Steamed bok choy, jasmine rice, sesame',
    base: Macros(520, 38, 32, 20), minutes: 20, difficulty: 'Medium',
    palette: [Color(0xFFF4A77E), Color(0xFFBFE3A6), _c],
    ingredients: [Ingredient('Salmon fillet', 140, 'g'), Ingredient('White miso', 1, 'tbsp'), Ingredient('Bok choy', 1, 'head'), Ingredient('Jasmine rice', 50, 'g'), Ingredient('Sesame seeds', 1, 'tsp')],
    steps: [
      RecipeStep('Make the glaze', 'Mix miso, honey and rice vinegar.', SceneType.mix, 60),
      RecipeStep('Glaze the salmon', 'Brush the glaze over the salmon.', SceneType.season, 60),
      RecipeStep('Bake', 'Bake at 200 °C for 12 minutes.', SceneType.cook, 720),
      RecipeStep('Plate & serve', 'Serve with bok choy and rice.', SceneType.plate, 90),
    ],
  ),
  'karahi': Meal(
    id: 'karahi', slot: 'dinner', name: 'Chicken Karahi, Light', description: 'Tomato-ginger masala, cucumber raita, one roti',
    base: Macros(610, 46, 40, 24), minutes: 25, difficulty: 'Medium',
    palette: [Color(0xFFE77E4E), Color(0xFFF6F2EA), Color(0xFFE8CFA8)],
    ingredients: [Ingredient('Chicken thigh', 160, 'g'), Ingredient('Tomatoes', 2, ''), Ingredient('Ginger', 1, 'inch'), Ingredient('Green chili', 1, ''), Ingredient('Yogurt', 60, 'g'), Ingredient('Roti', 1, '')],
    steps: [
      RecipeStep('Prep the masala', 'Chop the tomatoes, ginger and chili.', SceneType.chop, 150),
      RecipeStep('Sear the chicken', 'Sear the chicken in a hot karahi.', SceneType.cook, 300),
      RecipeStep('Simmer', 'Add the tomatoes and cook them down.', SceneType.cook, 600),
      RecipeStep('Finish & serve', 'Top with ginger and serve with raita.', SceneType.plate, 90),
    ],
  ),
  'tofu': Meal(
    id: 'tofu', slot: 'dinner', name: 'Tofu Teriyaki Bowl', description: 'Crispy tofu, edamame, rice, pickled carrot',
    base: Macros(560, 28, 70, 16), minutes: 20, difficulty: 'Easy', vegetarian: true,
    palette: [Color(0xFFE8B96A), Color(0xFFBFE3A6), Color(0xFFFFB48A)],
    ingredients: [Ingredient('Firm tofu', 150, 'g'), Ingredient('Edamame', 60, 'g'), Ingredient('Rice', 60, 'g'), Ingredient('Carrot', 1, ''), Ingredient('Teriyaki sauce', 2, 'tbsp')],
    steps: [
      RecipeStep('Press & cube', 'Press the tofu and cut it into cubes.', SceneType.chop, 120),
      RecipeStep('Crisp the tofu', 'Pan-fry until golden on all sides.', SceneType.cook, 480),
      RecipeStep('Glaze', 'Toss with teriyaki sauce.', SceneType.season, 60),
      RecipeStep('Build the bowl', 'Assemble with rice and toppings.', SceneType.plate, 90),
    ],
  ),
};

const snacks = <Snack>[
  Snack('Protein shake', Macros(180, 25, 8, 3), '1 scoop'),
  Snack('Banana', Macros(105, 1, 27, 0), '1 medium'),
  Snack('Handful of almonds', Macros(170, 6, 6, 15), '28 g'),
  Snack('Hummus & carrots', Macros(150, 5, 14, 8), '1 cup'),
  Snack('Boiled eggs', Macros(155, 13, 1, 11), '2 eggs'),
];

List<GroceryCategory> sampleGrocery() => [
      GroceryCategory('Vegetables', const Color(0xFFE5F3DC), [
        GroceryItem('Broccoli', '2 heads', 1.80, 'Lunch ×3', done: true),
        GroceryItem('Spinach', '200 g', 2.20, 'Breakfast', done: true),
        GroceryItem('Bell peppers', '3', 3.10, 'Dinner'),
        GroceryItem('Cucumber', '2', 1.20, 'Salad'),
      ]),
      GroceryCategory('Protein', const Color(0xFFFDE7D8), [
        GroceryItem('Chicken breast', '600 g', 9.00, 'Lunch ×3', done: true),
        GroceryItem('Salmon fillet', '400 g', 11.90, 'Dinner ×2', done: true),
        GroceryItem('Eggs', '12', 3.40, 'Breakfast'),
      ]),
      GroceryCategory('Dairy', KColors.sky, [
        GroceryItem('Greek yogurt', '500 g', 3.90, 'Snack ×4', done: true),
        GroceryItem('Feta', '150 g', 3.20, 'Salad'),
      ]),
      GroceryCategory('Grains & pantry', KColors.butter, [
        GroceryItem('Tri-color quinoa', '500 g', 4.90, 'Lunch ×3'),
        GroceryItem('Rolled oats', '500 g', 2.10, 'Breakfast', done: true),
        GroceryItem('Tahini', '1 jar', 5.60, 'Dressing'),
        GroceryItem('White miso', '1 tub', 4.40, 'Dinner'),
      ]),
    ];

const dietOptions = ['Balanced', 'High-protein', 'Vegetarian', 'Vegan', 'Keto', 'Halal', 'Dairy free', 'Gluten free'];
const allergyOptions = ['Nuts', 'Seafood', 'Eggs', 'Soy', 'Sesame', 'Shellfish'];
const equipmentOptions = ['Stovetop', 'Oven', 'Air fryer', 'Microwave', 'Blender', 'Slow cooker'];

const notifications = <AppNotification>[
  AppNotification('Lunch in 30 min: Grilled Lemon Herb Chicken', 'Today · tap to start cooking', Icons.restaurant_rounded, KColors.greenSoft, KColors.action, route: '/meal'),
  AppNotification('Protein goal hit 3 days in a row', 'Yesterday', Icons.star_rounded, KColors.butter, KColors.butterInk),
  AppNotification('Grocery list updated for next week', 'Sunday · 13 items', Icons.shopping_cart_outlined, KColors.sky, KColors.skyInk, route: '/grocery'),
];
