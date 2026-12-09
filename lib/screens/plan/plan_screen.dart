import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/backend_meal_plan_view.dart';
import '../../widgets/backend_plan_timeline.dart';
import 'quick_log_sheet.dart';
import 'swap_sheet.dart';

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
    final t = s.targets;
    final today = DateTime.now();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final day = today.add(Duration(days: _offset));
    final isToday = _offset == 0;
    final past = _offset < 0;
    final plan = s.planFor(_offset);
    final total = s.planTotal(_offset);
    final within = (total.kcal - t.kcal).abs() / t.kcal <= 0.05;
    final next = s.nextSlotKey;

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
            if (s.mealPlansEnabled)
              BackendPlanTimeline(state: s)
            else ...[
              KCard(
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text(
                            isToday
                                ? 'Today, ${DateFormat('EEE d MMM').format(day)}'
                                : DateFormat('EEEE d MMM').format(day),
                            style: KText.body(15, weight: FontWeight.w600))),
                    Pill(within ? 'Within ±5% of target' : 'Adjusting',
                        bg: within ? KColors.greenSoft : KColors.peach,
                        fg: within ? KColors.action : KColors.peachInk),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _total('Calories', fmt(total.kcal), total.kcal / t.kcal,
                        KColors.fat),
                    _total('Protein', '${total.protein}g',
                        total.protein / t.protein, KColors.protein),
                    _total('Carbs', '${total.carbs}g', total.carbs / t.carbs,
                        KColors.carbs),
                    _total(
                        'Fat', '${total.fat}g', total.fat / t.fat, KColors.fat),
                  ]),
                  const SizedBox(height: 8),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                          'Portions scaled ×${s.portion(_offset).toStringAsFixed(2)} to fit ${fmt(t.kcal)} kcal',
                          style: KText.body(12, color: KColors.ink3))),
                ]),
              ),
              const SizedBox(height: 16),
              ...plan.map((e) {
                final m = e.meal;
                final mac = s.scaled(m, _offset);
                final done = isToday ? s.logged.contains(e.slot.key) : past;
                final isNext = isToday && e.slot.key == next;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: IntrinsicHeight(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 30,
                            child: Column(children: [
                              const SizedBox(height: 20),
                              Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          done ? KColors.green : KColors.white,
                                      border: Border.all(
                                          color: KColors.green, width: 3))),
                              Expanded(
                                  child: Container(
                                      width: 2, color: KColors.greenSoft2)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: KCard(
                              padding: const EdgeInsets.all(12),
                              radius: 22,
                              borderColor:
                                  isNext ? KColors.green : KColors.line,
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text(
                                              '${e.slot.time} · ${e.slot.label}',
                                              style:
                                                  KText.mono(11, spacing: 0))),
                                      Pill(
                                          done
                                              ? 'Eaten'
                                              : isNext
                                                  ? 'Up next'
                                                  : 'Planned',
                                          bg: done
                                              ? KColors.greenSoft
                                              : isNext
                                                  ? KColors.fat
                                                  : KColors.surface2,
                                          fg: done
                                              ? KColors.action
                                              : isNext
                                                  ? KColors.white
                                                  : KColors.ink2),
                                    ]),
                                    const SizedBox(height: 10),
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed('/meal', arguments: m.id),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Row(children: [
                                        PlateArt(
                                            palette: m.palette,
                                            size: 62,
                                            shadow: false,
                                            label: m.name),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(m.name,
                                                    style: KText.display(17)),
                                                const SizedBox(height: 2),
                                                Text(m.description,
                                                    style: KText.body(12.5,
                                                        color: KColors.ink2),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              ]),
                                        ),
                                      ]),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(children: [
                                      Pill('${mac.kcal} kcal',
                                          bg: KColors.peach,
                                          fg: KColors.peachInk,
                                          mono: true),
                                      const SizedBox(width: 6),
                                      Pill('${mac.protein}g P',
                                          bg: KColors.greenSoft,
                                          fg: KColors.action,
                                          mono: true),
                                      const Spacer(),
                                      if (!past)
                                        RoundIconButton(
                                            Icons.swap_horiz_rounded,
                                            tooltip: 'Swap ${m.name}',
                                            size: 40,
                                            onTap: isToday
                                                ? () => showSwapSheet(
                                                    context, e.slot.key)
                                                : () => showToast(context,
                                                    'Swaps open on the day itself.')),
                                      if (isToday) ...[
                                        const SizedBox(width: 6),
                                        RoundIconButton(
                                          Icons.check_rounded,
                                          tooltip: done
                                              ? 'Mark ${m.name} as not eaten'
                                              : 'Log ${m.name} as eaten',
                                          size: 40,
                                          bg: done
                                              ? KColors.green
                                              : KColors.white,
                                          fg: done
                                              ? KColors.white
                                              : KColors.ink,
                                          border: !done,
                                          onTap: () {
                                            s.toggleLogged(e.slot.key);
                                            if (!done) {
                                              showToast(
                                                  context, '${m.name} logged.',
                                                  actionLabel: 'Undo',
                                                  onAction: () =>
                                                      s.toggleLogged(
                                                          e.slot.key));
                                            }
                                          },
                                        ),
                                      ],
                                      const SizedBox(width: 6),
                                      RoundIconButton(Icons.play_arrow_rounded,
                                          tooltip: 'Cook ${m.name}',
                                          size: 40,
                                          onTap: () => Navigator.of(context)
                                              .pushNamed('/cook',
                                                  arguments: m.id)),
                                    ]),
                                  ]),
                            ),
                          ),
                        ]),
                  ),
                );
              }),
              if (isToday)
                ...s.extras.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 38),
                      child: KCard(
                        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                        radius: 18,
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  '${e.value.name} · ${e.value.macros.kcal} kcal',
                                  style: KText.body(14))),
                          IconButton(
                              tooltip: 'Remove ${e.value.name}',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => s.removeExtra(e.key)),
                        ]),
                      ),
                    )),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child: SoftButton('Add a snack',
                        icon: Icons.add_rounded,
                        bg: KColors.white,
                        fg: KColors.ink,
                        onPressed:
                            isToday ? () => showQuickLog(context) : null)),
                const SizedBox(width: 10),
                Expanded(
                  child: SoftButton('Regenerate day',
                      icon: Icons.refresh_rounded,
                      bg: KColors.lavender,
                      fg: KColors.lavenderInk,
                      onPressed: past
                          ? null
                          : () {
                              s.regeneratePlan();
                              showToast(context,
                                  'New plan generated. Logged meals stayed put.');
                            }),
                ),
              ]),
            ],
          ]),
    );
  }

  Widget _total(String label, String v, double frac, Color color) => Expanded(
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: KText.body(11, color: KColors.ink2)),
            Text(v, style: KText.display(18)),
            const SizedBox(height: 4),
            MacroBar(value: frac, color: color, height: 4),
          ]),
        ),
      );
}
