import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/backend_plan_timeline.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  int _offset = 0; // days from today

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final today = DateTime.now();
    final monday = today.subtract(Duration(days: today.weekday - 1));

    return SafeArea(
      bottom: false,
      child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            Row(children: [
              Expanded(child: Text('Daily plan', style: KText.display(30))),
              RoundIconButton(Icons.today_rounded, tooltip: 'Jump to today',
                  onTap: () {
                setState(() => _offset = 0);
                s.loadMealPlanForDate(DateTime.now());
              }),
            ]),
            const SizedBox(height: 14),
            Row(
                children: List.generate(7, (i) {
              final d = monday.add(Duration(days: i));
              final off = DateTime(d.year, d.month, d.day)
                  .difference(DateTime(today.year, today.month, today.day))
                  .inDays;
              final on = off == _offset;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 6 ? 5 : 0),
                  child: Semantics(
                    button: true,
                    selected: on,
                    label: DateFormat('EEEE d MMMM').format(d),
                    child: Material(
                      color: on ? KColors.action : KColors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                              color: on ? KColors.action : KColors.line)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          setState(() => _offset = off);
                          s.loadMealPlanForDate(d);
                        },
                        child: SizedBox(
                          height: 66,
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(DateFormat('E').format(d),
                                    style: KText.body(11,
                                        color: on
                                            ? const Color(0xD9FFFFFF)
                                            : KColors.ink2)),
                                Text('${d.day}',
                                    style: KText.display(18,
                                        color:
                                            on ? KColors.white : KColors.ink)),
                                const SizedBox(height: 3),
                                Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: off < 0
                                            ? KColors.green
                                            : off == 0
                                                ? (on
                                                    ? KColors.white
                                                    : KColors.fat)
                                                : Colors.transparent)),
                              ]),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            })),
            const SizedBox(height: 16),
            BackendPlanTimeline(state: s),
          ]),
    );
  }
}
