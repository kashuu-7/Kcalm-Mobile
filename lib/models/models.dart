enum Sex { male, female }

enum Activity {
  sedentary(1.2, 'Sedentary', 'Desk job, little exercise'),
  light(1.375, 'Light', '1–2 workouts a week'),
  moderate(1.55, 'Moderate', '3–5 workouts a week'),
  active(1.725, 'Very active', 'Daily intense training');

  const Activity(this.multiplier, this.label, this.description);
  final double multiplier;
  final String label;
  final String description;
}

enum Goal {
  lose(-450, 'Lose fat', 'A gentle 450 kcal deficit'),
  maintain(0, 'Maintain weight', 'Eat at your burn'),
  build(300, 'Build muscle', 'A lean 300 kcal surplus');

  const Goal(this.adjustment, this.label, this.description);
  final int adjustment;
  final String label;
  final String description;
}

class UserProfile {
  UserProfile({
    required this.name,
    required this.email,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.targetWeightKg,
    required this.sex,
    required this.activity,
    required this.goal,
    required this.cookMinutes,
    required this.diets,
    required this.allergies,
    required this.equipment,
    required this.proteinPerKg,
  });

  String name;
  String email;
  int age;
  int heightCm;
  double weightKg;
  double targetWeightKg;
  Sex sex;
  Activity activity;
  Goal goal;
  int cookMinutes;
  Set<String> diets;
  Set<String> allergies;
  Set<String> equipment;
  double proteinPerKg;

  factory UserProfile.sample() => UserProfile(
        name: 'Humdoon Tahir',
        email: 'you@example.com',
        age: 28,
        heightCm: 175,
        weightKg: 70,
        targetWeightKg: 74,
        sex: Sex.male,
        activity: Activity.light,
        goal: Goal.maintain,
        cookMinutes: 20,
        diets: {'Halal', 'Dairy free', 'Gluten free'},
        allergies: {},
        equipment: {'Stovetop', 'Oven', 'Air fryer'},
        proteinPerKg: 2.0,
      );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  String get firstName => name.trim().split(' ').first;

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'targetWeightKg': targetWeightKg,
        'sex': sex.name,
        'activity': activity.name,
        'goal': goal.name,
        'cookMinutes': cookMinutes,
        'diets': diets.toList(),
        'allergies': allergies.toList(),
        'equipment': equipment.toList(),
        'proteinPerKg': proteinPerKg,
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) {
    final d = UserProfile.sample();
    T byName<T extends Enum>(List<T> values, Object? n, T fallback) =>
        values.firstWhere((v) => v.name == n, orElse: () => fallback);
    return UserProfile(
      name: j['name'] as String? ?? d.name,
      email: j['email'] as String? ?? d.email,
      age: (j['age'] as num?)?.toInt() ?? d.age,
      heightCm: (j['heightCm'] as num?)?.toInt() ?? d.heightCm,
      weightKg: (j['weightKg'] as num?)?.toDouble() ?? d.weightKg,
      targetWeightKg: (j['targetWeightKg'] as num?)?.toDouble() ?? d.targetWeightKg,
      sex: byName(Sex.values, j['sex'], d.sex),
      activity: byName(Activity.values, j['activity'], d.activity),
      goal: byName(Goal.values, j['goal'], d.goal),
      cookMinutes: (j['cookMinutes'] as num?)?.toInt() ?? d.cookMinutes,
      diets: ((j['diets'] as List?) ?? d.diets.toList()).map((e) => e.toString()).toSet(),
      allergies: ((j['allergies'] as List?) ?? const []).map((e) => e.toString()).toSet(),
      equipment: ((j['equipment'] as List?) ?? d.equipment.toList()).map((e) => e.toString()).toSet(),
      proteinPerKg: (j['proteinPerKg'] as num?)?.toDouble() ?? d.proteinPerKg,
    );
  }
}

/// Daily targets from the Mifflin–St Jeor equation.
class Targets {
  const Targets({required this.bmr, required this.tdee, required this.tef, required this.activeBurn, required this.kcal, required this.protein, required this.carbs, required this.fat});

  final int bmr;
  final int tdee;
  final int tef;
  final int activeBurn;
  final int kcal;
  final int protein;
  final int carbs;
  final int fat;

  factory Targets.compute(UserProfile p) {
    final bmr = (10 * p.weightKg + 6.25 * p.heightCm - 5 * p.age + (p.sex == Sex.male ? 5 : -161)).round();
    final tdee = (bmr * p.activity.multiplier).round();
    final tef = (tdee * 0.1).round();
    final activeBurn = tdee - bmr - tef;
    final kcal = (((tdee + p.goal.adjustment) / 10).round() * 10);
    final protein = (p.proteinPerKg * p.weightKg).round();
    final fat = (kcal * 0.27 / 9).round();
    final carbs = ((kcal - protein * 4 - fat * 9) / 4).round().clamp(0, 2000).toInt();
    return Targets(bmr: bmr, tdee: tdee, tef: tef, activeBurn: activeBurn, kcal: kcal, protein: protein, carbs: carbs, fat: fat);
  }

  /// Backend ke POST /nutrition/calculate ka jawab.
  factory Targets.fromBackend(Map<String, dynamic> j) {
    final bmr = (j['bmr'] as num).round();
    final tdee = (j['tdee'] as num).round();
    final tef = (tdee * 0.1).round();
    final macros = j['macros'] as Map<String, dynamic>;
    return Targets(
      bmr: bmr,
      tdee: tdee,
      tef: tef,
      activeBurn: tdee - bmr - tef,
      kcal: (j['target_calories'] as num).round(),
      protein: (macros['protein_g'] as num).round(),
      carbs: (macros['carbs_g'] as num).round(),
      fat: (macros['fat_g'] as num).round(),
    );
  }
}

/// Cooking player ki animation (kitchen_scene.dart)
enum SceneType { chop, season, cook, mix, plate }
