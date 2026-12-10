import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../state/kitchen_state.dart';
import '../state/progress_state.dart';
import 'cook/backend_recipe_player.dart';
import '../widgets/common.dart';
import '../widgets/kcalm_tab_bar.dart';
import 'home/home_screen.dart';
import 'insights/insights_screen.dart';
import 'kitchen/my_kitchen_screen.dart';
import 'plan/plan_screen.dart';

/// The four main tabs plus the floating tab bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0});
  final int initialTab;

  static void switchTab(BuildContext context, int index) {
    context.findAncestorStateOfType<_MainShellState>()?.select(index);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialTab.clamp(0, 3).toInt();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final progress = context.read<ProgressState>();
      progress.loadNotifications(); // Home ki ghanti ka dot
      progress.loadToday(onWater: context.read<AppState>().setWater); // Home: steps, water, micros
      if (_index == 2) context.read<KitchenState>().ensureLoaded();
      if (_index == 3) context.read<ProgressState>().loadProgress();
    });
  }

  void select(int i) {
    setState(() => _index = i);
    if (i == 0) {
      context.read<AppState>().loadMealPlanForDate(DateTime.now());
      context.read<ProgressState>().loadToday(force: true, onWater: context.read<AppState>().setWater);
    }
    if (i == 2) context.read<KitchenState>().ensureLoaded(); // My Kitchen tab: taaza data
    if (i == 3) context.read<ProgressState>().loadProgress(force: true); // Progress tab: taaza data
  }

  bool _opening = false;

  /// Beech wala cook button: aaj ke plan ka agla (bina log kiya) meal, backend recipe player mein.
  Future<void> _cookNext() async {
    if (_opening) return;
    _opening = true;
    final s = context.read<AppState>();
    try {
      await s.loadMealPlanForDate(DateTime.now()); // aaj ka plan (pehle se ho to dobara nahi)
      if (!mounted) return;
      final meal = s.backendNextMeal;
      if (meal == null) {
        showToast(
            context,
            s.mealPlanError != null
                ? "Couldn't load today's plan. Open the Plan tab to try again."
                : "All of today's meals are logged. Nicely done.");
        return;
      }
      showToast(context, 'Opening ${meal.recipeName}…');
      final snapshot = await s.startBackendRecipe(meal);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => BackendRecipePlayerScreen(state: s, meal: meal, snapshot: snapshot)));
    } catch (_) {
      if (mounted) showToast(context, "Couldn't open the recipe. Please try again.");
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: const [
        HomeScreen(),
        PlanScreen(),
        MyKitchenScreen(),
        InsightsScreen()
      ]),
      bottomNavigationBar: KcalmTabBar(
        index: _index,
        onTap: select,
        onCook: _cookNext,
      ),
    );
  }
}
