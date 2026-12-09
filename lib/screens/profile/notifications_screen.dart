import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

// Inbox backend se (/notifications, abhi achievements ki notifications).
// Reminders tab phone ki apni settings hain (push ke liye notifications plugin chahiye).

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;

  static const _prefs = [
    _Pref('meal', 'Meal reminders', '30 minutes before each meal'),
    _Pref('grocery', 'Grocery updates', "When next week's list is ready"),
    _Pref('water', 'Hydration nudges', 'Every 2 hours, 9 AM – 7 PM'),
    _Pref('weekly', 'Weekly report', 'Monday mornings'),
    _Pref('streak', 'Streak saves', "If you haven't logged by 8 PM"),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ProgressState>().loadNotifications();
    });
  }

  static String _when(DateTime? t) {
    if (t == null) return '';
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return DateFormat('EEEE').format(t);
    return DateFormat('d MMM').format(t);
  }

  static IconData _icon(String kind) => kind == 'achievement' ? Icons.emoji_events_outlined : Icons.notifications_none_rounded;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.watch<ProgressState>();
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: KColors.action,
          onRefresh: p.loadNotifications,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
            Row(children: [
              const BackCircle(),
              const SizedBox(width: 12),
              Expanded(child: Text('Notifications', style: KText.display(26))),
              if (p.unreadCount > 0)
                TextButton(onPressed: p.markAllRead, child: Text('Mark read', style: KText.body(13, color: KColors.action))),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text(p.unreadCount > 0 ? 'Inbox · ${p.unreadCount} new' : 'Inbox')),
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
              if (p.inboxLoading && p.inbox.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (p.inboxError && p.inbox.isEmpty)
                KCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text("Couldn't load your notifications.", style: KText.body(14, color: KColors.peachInk)),
                    const SizedBox(height: 10),
                    SoftButton('Try again', icon: Icons.refresh_rounded, onPressed: p.loadNotifications),
                  ]),
                )
              else if (p.inbox.isEmpty)
                KCard(
                  child: Text("You're all caught up. Achievements you earn will show up here.",
                      style: KText.body(14, color: KColors.ink3)),
                )
              else
                ...p.inbox.map((n) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: KColors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: KColors.line)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: n.read ? null : () => p.markRead(n.id),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(color: KColors.butter, borderRadius: BorderRadius.circular(13)),
                                child: Icon(_icon(n.kind), color: KColors.butterInk, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(n.title, style: KText.body(14.5, weight: n.read ? FontWeight.w400 : FontWeight.w600)),
                                  if (n.message.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(n.message, style: KText.body(13, color: KColors.ink2)),
                                    ),
                                  const SizedBox(height: 2),
                                  Text(_when(n.createdAt), style: KText.body(12, color: KColors.ink3)),
                                ]),
                              ),
                              if (!n.read)
                                Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6), decoration: const BoxDecoration(color: KColors.fat, shape: BoxShape.circle)),
                            ]),
                          ),
                        ),
                      ),
                    )),
            ] else ...[
              KCard(
                padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
                radius: 22,
                child: Column(children: [
                  for (final pref in _prefs)
                    Container(
                      constraints: const BoxConstraints(minHeight: 64),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(pref.title, style: KText.body(14.5, weight: FontWeight.w500)),
                            Text(pref.subtitle, style: KText.body(12, color: KColors.ink3)),
                          ]),
                        ),
                        KSwitch(value: s.reminders[pref.key] ?? false, label: pref.title, onChanged: (_) => s.toggleReminder(pref.key)),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              Center(child: Text('Quiet hours 10 PM – 7 AM. Push delivery needs a notifications plugin; see README.', textAlign: TextAlign.center, style: KText.body(12.5, color: KColors.ink3))),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Pref {
  const _Pref(this.key, this.title, this.subtitle);
  final String key;
  final String title;
  final String subtitle;
}
