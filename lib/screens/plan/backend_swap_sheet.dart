import 'package:flutter/material.dart';

import '../../models/meal_plan.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

Future<void> showBackendSwapSheet(
    BuildContext context, AppState state, MealPlanMeal meal) {
  if (state.backendLoggedMealIds.contains(meal.id)) {
    showToast(context, 'Logged meals cannot be swapped.');
    return Future<void>.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) => _BackendSwapSheet(state: state, meal: meal),
  );
}

class _BackendSwapSheet extends StatefulWidget {
  const _BackendSwapSheet({required this.state, required this.meal});

  final AppState state;
  final MealPlanMeal meal;

  @override
  State<_BackendSwapSheet> createState() => _BackendSwapSheetState();
}

class _BackendSwapSheetState extends State<_BackendSwapSheet> {
  bool _loading = true;
  bool _submitting = false;
  Object? _error;
  List<RecipeSwapCandidate> _candidates = const [];
  RecipeSwapCandidate? _selected;
  late final String? _planId = widget.state.backendMealPlan?.mealPlanId;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final result = await widget.state.loadBackendSwapCandidates(widget.meal);
      if (!mounted) return;
      setState(() {
        _candidates = result.candidates;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _confirm() async {
    final candidate = _selected;
    if (candidate == null || _submitting) return;
    if (widget.state.backendMealPlan?.mealPlanId != _planId ||
        widget.state.backendLoggedMealIds.contains(widget.meal.id)) {
      setState(() => _error = StateError(
          'The selected meal plan changed or this meal was logged. Reopen Swap to refresh.'));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final success = await widget.state.swapBackendMeal(widget.meal, candidate);
    if (!mounted) return;
    if (success) {
      showToast(context, 'Swapped to ${candidate.name}.');
      Navigator.of(context).pop();
    } else {
      setState(() {
        _submitting = false;
        _error = widget.state.mealActionError ??
            StateError(
                'The selected meal plan changed. Reopen Swap to refresh.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.meal.mealType.replaceAll('_', ' ').toLowerCase();
    final maxHeight = MediaQuery.sizeOf(context).height * .9;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: KColors.line2,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Swap $slot', style: KText.display(24)),
              const SizedBox(height: 4),
              Text('Choose an alternative for ${widget.meal.recipeName}.',
                  style: KText.body(13.5, color: KColors.ink2)),
              const SizedBox(height: 14),
              Expanded(child: _content()),
              const SizedBox(height: 12),
              PrimaryButton(
                _submitting
                    ? 'Swapping…'
                    : _selected == null
                        ? 'Choose a meal'
                        : 'Swap to ${_selected!.name}',
                onPressed: _selected == null ||
                        _loading ||
                        _error != null ||
                        _submitting
                    ? null
                    : _confirm,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  color: KColors.ink3, size: 30),
              const SizedBox(height: 10),
              Text('Alternative meals could not be loaded.',
                  textAlign: TextAlign.center,
                  style: KText.body(14, weight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(_errorText(_error!),
                  textAlign: TextAlign.center,
                  style: KText.body(12, color: KColors.ink2)),
              const SizedBox(height: 12),
              SoftButton('Retry',
                  icon: Icons.refresh_rounded, onPressed: _loadCandidates),
            ],
          ),
        ),
      );
    }
    if (_candidates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.restaurant_menu_rounded,
                  color: KColors.ink3, size: 32),
              const SizedBox(height: 10),
              Text('No alternative meals are available for this slot.',
                  textAlign: TextAlign.center,
                  style: KText.body(14, weight: FontWeight.w600)),
              const SizedBox(height: 5),
              Text('Your current meal has not been changed.',
                  textAlign: TextAlign.center,
                  style: KText.body(12, color: KColors.ink2)),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: _candidates.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _candidateCard(_candidates[index]),
      ),
    );
  }

  Widget _candidateCard(RecipeSwapCandidate candidate) {
    final selected = _selected?.recipeId == candidate.recipeId;
    final nutrition = candidate.perServingNutrition;
    String amount(String code) {
      final item = nutrition.where((entry) => entry.code == code).firstOrNull;
      if (item == null) return '—';
      final value = item.amount == item.amount.roundToDouble()
          ? item.amount.toInt().toString()
          : item.amount.toStringAsFixed(1);
      return '$value${code == 'calories' ? ' kcal' : 'g'}';
    }

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? KColors.greenSoft : KColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
              color: selected ? KColors.green : KColors.line2, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _selected = candidate),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: candidate.imageUrl == null
                    ? Container(
                        width: 60,
                        height: 60,
                        color: KColors.surface2,
                        child: const Icon(Icons.restaurant_rounded,
                            color: KColors.ink3),
                      )
                    : Image.network(
                        candidate.imageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 60,
                          height: 60,
                          color: KColors.surface2,
                          child: const Icon(Icons.restaurant_rounded,
                              color: KColors.ink3),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(candidate.name,
                        style: KText.body(15, weight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text('${candidate.totalTimeMinutes} min · per serving',
                        style: KText.body(11.5, color: KColors.ink2)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 5, runSpacing: 4, children: [
                      Pill(amount('calories'),
                          bg: KColors.peach, fg: KColors.peachInk, mono: true),
                      Pill('${amount('protein')} P',
                          bg: KColors.greenSoft,
                          fg: KColors.action,
                          mono: true),
                      Pill('${amount('carbohydrates')} C', mono: true),
                      Pill('${amount('fat')} F', mono: true),
                    ]),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? KColors.green : KColors.ink3,
              ),
            ]),
          ),
        ),
      ),
    );
  }

  String _errorText(Object error) => error.toString();
}
