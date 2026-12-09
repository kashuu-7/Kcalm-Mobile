import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../state/kitchen_state.dart';
import '../state/progress_state.dart';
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
      context.read<ProgressState>().loadNotifications(); // Home ki ghanti ka dot
      if (_index == 2) context.read<KitchenState>().ensureLoaded();
      if (_index == 3) context.read<ProgressState>().loadProgress();
    });
  }

  void select(int i) {
    setState(() => _index = i);
    if (i == 0) context.read<AppState>().loadMealPlanForDate(DateTime.now());
    if (i == 2) context.read<KitchenState>().ensureLoaded(); // My Kitchen tab: taaza data
    if (i == 3) context.read<ProgressState>().loadProgress(force: true); // Progress tab: taaza data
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
        onCook: () {
          final meal = context.read<AppState>().nextMeal;
          Navigator.of(context).pushNamed('/cook', arguments: meal.id);
        },
      ),
    );
  }
}
