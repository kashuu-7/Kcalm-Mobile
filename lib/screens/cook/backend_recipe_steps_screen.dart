import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'backend_recipe_shared.dart';
import 'recipe_player_screen.dart' show mmss;

/// Boss ka "Steps & ingredients" design, cooking session ke asli data ke saath.
/// Player ke "All steps" se khulta hai. Step par tap = player us step par jata hai
/// (wapas index milta hai); niche wala button = jahan the wahin wapas.
class BackendRecipeStepsScreen extends StatefulWidget {
  const BackendRecipeStepsScreen({
    super.key,
    required this.name,
    required this.steps,
    required this.done,
    required this.current,
    required this.ingredients,
    this.baseServings = 1,
  });

  final String name;
  final List<BackendStepView> steps;
  final Set<int> done;
  final int current;
  final List<RecipeIngredientView> ingredients;
  final double baseServings; // plan ka portion (amounts isi ke hain)

  @override
  State<BackendRecipeStepsScreen> createState() =>
      _BackendRecipeStepsScreenState();
}

class _BackendRecipeStepsScreenState extends State<BackendRecipeStepsScreen> {
  int _tab = 0;
  late int _servings = widget.baseServings.round().clamp(1, 12).toInt();
  bool _adding = false;

  double get _factor => _servings / (widget.baseServings <= 0 ? 1 : widget.baseServings);

  @override
  Widget build(BuildContext context) {
    final steps = widget.steps;
    final totalSecs = steps.fold<int>(0, (a, s) => a + (s.seconds ?? 0));
    final allDone = widget.done.length >= steps.length;

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(children: [
              const BackCircle(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${steps.length} step${steps.length == 1 ? '' : 's'}'
                          '${totalSecs > 0 ? ' · about ${(totalSecs / 60).ceil()} min' : ''}',
                          style: KText.body(12, color: KColors.ink3)),
                      Text(widget.name,
                          style: KText.display(19),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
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
                  ButtonSegment(
                      value: 0,
                      label: Text(
                          'Steps · ${widget.done.length}/${steps.length}')),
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
          Expanded(child: _tab == 0 ? _stepsList() : _ingredientsList()),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: PrimaryButton(
              allDone
                  ? 'Back to the player'
                  : 'Resume step ${widget.current + 1}',
              icon: Icons.play_arrow_rounded,
              onPressed: () => Navigator.of(context).pop(widget.current),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _stepsList() {
    final steps = widget.steps;
    if (steps.isEmpty) {
      return Center(
          child: Text('No steps for this recipe yet.',
              style: KText.body(14, color: KColors.ink2)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: steps.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final st = steps[i];
        final done = widget.done.contains(i);
        final cur = i == widget.current;
        return Semantics(
          checked: done,
          label: 'Step ${i + 1}',
          child: Material(
            color: cur ? KColors.greenSoft : KColors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                    color: cur ? KColors.green : KColors.line, width: 1.5)),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).pop(i), // player is step par
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? KColors.green : KColors.white,
                          border: Border.all(
                              color: done || cur
                                  ? KColors.green
                                  : KColors.line2,
                              width: 1.5),
                        ),
                        child: done
                            ? const Icon(Icons.check_rounded,
                                size: 18, color: KColors.white)
                            : Text('${i + 1}',
                                style: KText.mono(12,
                                    color: KColors.action, spacing: 0)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(st.title,
                                  style: KText.body(15,
                                      weight: FontWeight.w600)),
                              if (st.detail.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(st.detail,
                                    style: KText.body(13,
                                        color: KColors.ink2)),
                              ],
                            ]),
                      ),
                      if (st.seconds != null)
                        Pill(mmss(st.seconds!), icon: Icons.schedule_rounded),
                    ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _ingredientsList() {
    return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        children: [
          KCard(
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Text('Servings',
                        style: KText.body(15, weight: FontWeight.w600))),
                IconButton.outlined(
                    tooltip: 'Fewer servings',
                    onPressed: _servings > 1
                        ? () => setState(() => _servings--)
                        : null,
                    icon: const Icon(Icons.remove_rounded)),
                SizedBox(
                    width: 34,
                    child: Text('$_servings',
                        textAlign: TextAlign.center,
                        style: KText.display(22))),
                IconButton.filled(
                    tooltip: 'More servings',
                    onPressed: _servings < 12
                        ? () => setState(() => _servings++)
                        : null,
                    icon: const Icon(Icons.add_rounded)),
              ]),
              const SizedBox(height: 8),
              if (widget.ingredients.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('No ingredients listed.',
                        style: KText.body(13.5, color: KColors.ink2))),
              ...widget.ingredients.map((g) => Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(
                        border:
                            Border(bottom: BorderSide(color: KColors.line))),
                    child: Row(children: [
                      Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                              shape: BoxShape.circle, color: KColors.green)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(
                              g.note == null ? g.name : '${g.name}, ${g.note}',
                              style: KText.body(14.5))),
                      Text(g.amount(_factor),
                          style: KText.mono(13,
                              color: const Color(0xFF33403A), spacing: 0)),
                    ]),
                  )),
              const SizedBox(height: 14),
              SoftButton(
                  _adding ? 'Adding…' : 'Add missing to shopping list',
                  icon: Icons.shopping_cart_outlined,
                  onPressed: widget.ingredients.isEmpty || _adding
                      ? null
                      : () async {
                          setState(() => _adding = true);
                          await addMissingToShoppingList(
                              context, widget.ingredients,
                              factor: _factor);
                          if (mounted) setState(() => _adding = false);
                        }),
            ]),
          ),
        ]);
  }
}
