import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TabItem {
  const TabItem(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const tabItems = [
  TabItem('Home', Icons.home_outlined, Icons.home_rounded),
  TabItem('Plan', Icons.calendar_today_outlined, Icons.calendar_today_rounded),
  TabItem('Kitchen', Icons.kitchen_outlined, Icons.kitchen_rounded),
  TabItem('Progress', Icons.bar_chart_rounded, Icons.bar_chart_rounded),
];

/// Floating pill tab bar with a raised Cook button in the middle.
class KcalmTabBar extends StatelessWidget {
  const KcalmTabBar({super.key, required this.index, required this.onTap, required this.onCook});
  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onCook;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    Widget tab(int i) {
      final t = tabItems[i];
      final on = i == index;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          label: t.label,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onTap(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 56,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: on ? KColors.greenSoft : Colors.transparent, borderRadius: BorderRadius.circular(18)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(on ? t.activeIcon : t.icon, size: 22, color: on ? KColors.action : KColors.ink3),
                const SizedBox(height: 3),
                Text(t.label, style: KText.body(11, color: on ? KColors.action : KColors.ink3, weight: FontWeight.w500, height: 1)),
              ]),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom : 16),
      child: SizedBox(
        height: 86,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          Container(
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: const Color(0xF2FFFFFF),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: KColors.line),
              boxShadow: const [BoxShadow(color: Color(0x401D2A22), blurRadius: 40, offset: Offset(0, 18), spreadRadius: -18)],
            ),
            child: Row(children: [tab(0), tab(1), const SizedBox(width: 72), tab(2), tab(3)]),
          ),
          Positioned(
            bottom: 26,
            child: Semantics(
              button: true,
              label: 'Cook your next meal',
              child: GestureDetector(
                onTap: onCook,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: KColors.action,
                    shape: BoxShape.circle,
                    border: Border.all(color: KColors.white, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x992E6B3E), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -8)],
                  ),
                  child: const Icon(Icons.soup_kitchen_outlined, color: KColors.white, size: 24),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
