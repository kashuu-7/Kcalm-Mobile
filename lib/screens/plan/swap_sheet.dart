import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

Future<void> showSwapSheet(BuildContext context, String slotKey) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => _SwapSheet(slotKey: slotKey),
  );
}

/// Lets the user pick a replacement for one meal; portions rebalance automatically.
class _SwapSheet extends StatefulWidget {
  const _SwapSheet({required this.slotKey});
  final String slotKey;
  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  late String _picked = context.read<AppState>().plan[widget.slotKey]!;
  String _filter = 'All';

  bool _passes(Meal m) {
    switch (_filter) {
      case 'Under 15 min':
        return m.minutes <= 15;
      case 'More protein':
        return m.base.protein >= 25;
      case 'Vegetarian':
        return m.vegetarian;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final current = s.plan[widget.slotKey]!;
    final options = meals.values.where((m) => m.slot == widget.slotKey).toList();
    final shown = options.where((m) => m.id == current || _passes(m)).toList();
    final slot = slotFor(widget.slotKey);
    final picked = meals[_picked]!;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Swap ${slot.label.toLowerCase()}', style: KText.display(24)),
          const SizedBox(height: 4),
          Text('Portions rebalance so your day stays on target.', style: KText.body(13.5, color: KColors.ink2)),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: ['All', 'Under 15 min', 'More protein', 'Vegetarian']
                .map((f) => Padding(padding: const EdgeInsets.only(right: 8), child: SelectChip(label: f, selected: _filter == f, onTap: () => setState(() => _filter = f))))
                .toList()),
          ),
          const SizedBox(height: 14),
          ...shown.map((m) {
            final on = m.id == _picked;
            final mac = s.scaled(m);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                selected: on,
                button: true,
                child: Material(
                  color: on ? KColors.greenSoft : KColors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: on ? KColors.green : KColors.line2, width: 1.5)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _picked = m.id),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(children: [
                        PlateArt(palette: m.palette, size: 60, shadow: false),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.id == current ? '${m.name} · current' : m.name, style: KText.body(15, weight: FontWeight.w600)),
                            Text(m.description, style: KText.body(12, color: KColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Wrap(spacing: 5, children: [
                              Pill('${mac.kcal} kcal', bg: KColors.peach, fg: KColors.peachInk, mono: true),
                              Pill('${mac.protein}g P', bg: KColors.greenSoft, fg: KColors.action, mono: true),
                              Pill('${m.minutes} min', mono: true),
                            ]),
                          ]),
                        ),
                        Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? KColors.green : KColors.ink3),
                      ]),
                    ),
                  ),
                ),
              ),
            );
          }),
          if (shown.length == 1)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('No other ${slot.label.toLowerCase()} matches this filter yet.', style: KText.body(13, color: KColors.ink3))),
          Row(children: [
            const Icon(Icons.check_rounded, size: 16, color: KColors.action),
            const SizedBox(width: 6),
            Text('Your day stays within ±5% of ${fmt(s.targets.kcal)} kcal', style: KText.body(12.5, color: KColors.action)),
          ]),
          const SizedBox(height: 14),
          PrimaryButton(
            _picked == current ? 'Keep current meal' : 'Swap to ${picked.name}',
            onPressed: () {
              final old = meals[current]!.name;
              if (_picked != current) s.swapMeal(widget.slotKey, _picked);
              if (_picked != current) showToast(context, 'Swapped $old for ${picked.name}.');
              Navigator.of(context).pop();
            },
          ),
        ]),
      ),
    );
  }
}
