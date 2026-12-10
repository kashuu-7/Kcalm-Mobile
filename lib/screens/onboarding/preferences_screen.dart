import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/profile_sync.dart';
import '../../data/profile_options.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Cooking time, eating style, allergies and equipment. Also reachable from Profile.
class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = state.profile;
    final editing = state.onboarded;

    void toggle(Set<String> Function(UserProfile) pick, String v) {
      state.updateProfile((x) {
        final set = pick(x);
        set.contains(v) ? set.remove(v) : set.add(v);
      });
    }

    Widget chips(Iterable<String> options, Set<String> selected, Set<String> Function(UserProfile) pick, {bool danger = false}) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((o) => SelectChip(label: o, selected: selected.contains(o), danger: danger, onTap: () => toggle(pick, o))).toList(),
        );

    Widget heading(String a, [String? b]) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Row(children: [
            Expanded(child: Text(a, style: KText.body(15, weight: FontWeight.w600))),
            if (b != null) Text(b, style: KText.body(12, color: KColors.ink3)),
          ]),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
          if (editing) const Align(alignment: Alignment.centerLeft, child: BackCircle()) else const OnboardingHeader(step: 2),
          const SizedBox(height: 26),
          const AccentTitle('Your food,', 'your kitchen.'),
          const SizedBox(height: 8),
          Text('We only suggest recipes you can and want to make.', style: KText.body(14, color: KColors.ink2)),
          heading('Time to cook, per meal'),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [ButtonSegment(value: 10, label: Text('10 min')), ButtonSegment(value: 20, label: Text('20 min')), ButtonSegment(value: 30, label: Text('30+ min'))],
              selected: {p.cookMinutes},
              showSelectedIcon: false,
              onSelectionChanged: (s) => state.updateProfile((x) => x.cookMinutes = s.first),
              style: SegmentedButton.styleFrom(
                backgroundColor: KColors.surface2,
                selectedBackgroundColor: KColors.white,
                selectedForegroundColor: KColors.ink,
                foregroundColor: KColors.ink2,
                minimumSize: const Size(0, 46),
                side: const BorderSide(color: KColors.line),
              ),
            ),
          ),
          heading('Eating style', 'Pick any'),
          chips(dietOptions, p.diets, (x) => x.diets),
          heading('Leave out', 'Allergies'),
          chips(allergyOptions, p.allergies, (x) => x.allergies, danger: true),
          heading('Equipment you have'),
          chips(equipmentOptions, p.equipment, (x) => x.equipment),
          const SizedBox(height: 30),
          PrimaryButton(editing ? 'Save preferences' : 'See my targets', onPressed: () async {
            if (editing) {
              if (!await saveProfileEdits(context)) return;
              if (!context.mounted) return;
              showToast(context, 'Preferences saved. Tomorrow\'s plan will follow them.');
              Navigator.of(context).maybePop();
            } else {
              Navigator.of(context).pushNamed('/targets');
            }
          }),
        ]),
      ),
    );
  }
}
