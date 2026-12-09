import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'recipe_player_screen.dart' show mmss;

class RecipeStepsScreen extends StatefulWidget {
  const RecipeStepsScreen({super.key, required this.mealId});
  final String mealId;
  @override
  State<RecipeStepsScreen> createState() => _RecipeStepsScreenState();
}

class _RecipeStepsScreenState extends State<RecipeStepsScreen> {
  int _tab = 0;
  int _servings = 1;
  final Set<int> _done = {};

  @override
  Widget build(BuildContext context) {
    final m = meals[widget.mealId]!;
    final firstOpen = List.generate(m.steps.length, (i) => i).where((i) => !_done.contains(i)).firstOrNullValue;

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(children: [
              const BackCircle(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m.minutes} min · ${m.difficulty}', style: KText.body(12, color: KColors.ink3)),
                  Text(m.name, style: KText.display(19), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text('Steps · ${_done.length}/${m.steps.length}')),
                  const ButtonSegment(value: 1, label: Text('Ingredients')),
                ],
                selected: {_tab},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _tab = s.first),
                style: SegmentedButton.styleFrom(
                  backgroundColor: KColors.surface2,
                  selectedBackgroundColor: KColors.white,
                  selectedForegroundColor: KColors.ink,
                  minimumSize: const Size(0, 46),
                  side: const BorderSide(color: KColors.line),
                ),
              ),
            ),
          ),
          Expanded(
            child: _tab == 0
                ? ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    itemCount: m.steps.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final st = m.steps[i];
                      final done = _done.contains(i);
                      final cur = i == firstOpen;
                      return Semantics(
                        checked: done,
                        child: Material(
                          color: cur ? KColors.greenSoft : KColors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cur ? KColors.green : KColors.line, width: 1.5)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => setState(() => done ? _done.remove(i) : _done.add(i)),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: done ? KColors.green : KColors.white,
                                    border: Border.all(color: done || cur ? KColors.green : KColors.line2, width: 1.5),
                                  ),
                                  child: done ? const Icon(Icons.check_rounded, size: 18, color: KColors.white) : Text('${i + 1}', style: KText.mono(12, color: KColors.action, spacing: 0)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(st.title, style: KText.body(15, weight: FontWeight.w600)),
                                    const SizedBox(height: 3),
                                    Text(st.detail, style: KText.body(13, color: KColors.ink2)),
                                  ]),
                                ),
                                Pill(mmss(st.seconds), icon: Icons.schedule_rounded),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
                    KCard(
                      child: Column(children: [
                        Row(children: [
                          Expanded(child: Text('Servings', style: KText.body(15, weight: FontWeight.w600))),
                          IconButton.outlined(tooltip: 'Fewer servings', onPressed: _servings > 1 ? () => setState(() => _servings--) : null, icon: const Icon(Icons.remove_rounded)),
                          SizedBox(width: 34, child: Text('$_servings', textAlign: TextAlign.center, style: KText.display(22))),
                          IconButton.filled(tooltip: 'More servings', onPressed: _servings < 6 ? () => setState(() => _servings++) : null, icon: const Icon(Icons.add_rounded)),
                        ]),
                        const SizedBox(height: 8),
                        ...m.ingredients.map((g) => Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                              child: Row(children: [
                                Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: KColors.green)),
                                const SizedBox(width: 12),
                                Expanded(child: Text(g.name, style: KText.body(14.5))),
                                Text(g.amountFor(_servings), style: KText.mono(13, color: const Color(0xFF33403A), spacing: 0)),
                              ]),
                            )),
                        const SizedBox(height: 14),
                        SoftButton('Add missing to grocery list', icon: Icons.shopping_cart_outlined, onPressed: () {
                          final n = context.read<AppState>().addMissingIngredients(m);
                          showToast(context, n == 0 ? 'Everything is already on your list.' : '$n added to your grocery list.');
                        }),
                      ]),
                    ),
                  ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: PrimaryButton(
              firstOpen == null ? 'Back to the player' : 'Resume step ${firstOpen + 1}',
              icon: Icons.play_arrow_rounded,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ]),
      ),
    );
  }
}

extension _FirstOrNull on Iterable<int> {
  int? get firstOrNullValue => isEmpty ? null : first;
}
