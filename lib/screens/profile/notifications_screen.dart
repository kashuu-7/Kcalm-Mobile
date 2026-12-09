import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;

  static const _prefs = [
    ('meal', 'Meal reminders', '30 minutes before each meal'),
    ('grocery', 'Grocery updates', "When next week's list is ready"),
    ('water', 'Hydration nudges', 'Every 2 hours, 9 AM – 7 PM'),
    ('weekly', 'Weekly report', 'Monday mornings'),
    ('streak', 'Streak saves', "If you haven't logged by 8 PM"),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
          Row(children: [
            const BackCircle(),
            const SizedBox(width: 12),
            Expanded(child: Text('Notifications', style: KText.display(26))),
            if (s.unread > 0) TextButton(onPressed: s.markAllRead, child: Text('Mark read', style: KText.body(13, color: KColors.action))),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(s.unread > 0 ? 'Inbox · ${s.unread} new' : 'Inbox')),
                const ButtonSegment(value: 1, label: Text('Reminders')),
              ],
              selected: {_tab},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _tab = v.first),
              style: SegmentedButton.styleFrom(backgroundColor: KColors.surface2, selectedBackgroundColor: KColors.white, minimumSize: const Size(0, 46), side: const BorderSide(color: KColors.line)),
            ),
          ),
          const SizedBox(height: 16),
          if (_tab == 0) ...[
            ...notifications.map((n) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: KColors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: KColors.line)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: n.route == null
                          ? null
                          : () {
                              if (n.route == '/grocery') {
                                Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false, arguments: 2);
                              } else {
                                Navigator.of(context).pushNamed(n.route!, arguments: s.nextMeal.id);
                              }
                            },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(width: 40, height: 40, decoration: BoxDecoration(color: n.tint, borderRadius: BorderRadius.circular(13)), child: Icon(n.icon, color: n.ink, size: 20)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(n.title, style: KText.body(14.5, weight: FontWeight.w500)),
                              Text(n.when, style: KText.body(12, color: KColors.ink3)),
                            ]),
                          ),
                          if (s.unread > 0) Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6), decoration: const BoxDecoration(color: KColors.fat, shape: BoxShape.circle)),
                        ]),
                      ),
                    ),
                  ),
                )),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: KColors.line2)),
              child: Text('Weekly report: you averaged ${fmt(s.targets.kcal - 50)} kcal and cooked 9 meals.', style: KText.body(13.5, color: KColors.ink2)),
            ),
          ] else ...[
            KCard(
              padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
              radius: 22,
              child: Column(children: [
                for (final p in _prefs)
                  Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(p.$2, style: KText.body(14.5, weight: FontWeight.w500)),
                          Text(p.$3, style: KText.body(12, color: KColors.ink3)),
                        ]),
                      ),
                      KSwitch(value: s.reminders[p.$1] ?? false, label: p.$2, onChanged: (_) => s.toggleReminder(p.$1)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Center(child: Text('Quiet hours 10 PM – 7 AM. Push delivery needs a notifications plugin; see README.', textAlign: TextAlign.center, style: KText.body(12.5, color: KColors.ink3))),
          ],
        ]),
      ),
    );
  }
}
