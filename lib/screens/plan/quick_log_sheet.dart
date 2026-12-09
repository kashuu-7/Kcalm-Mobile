import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

Future<void> showQuickLog(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => const _QuickLogSheet(),
  );
}

class _QuickLogSheet extends StatefulWidget {
  const _QuickLogSheet();
  @override
  State<_QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<_QuickLogSheet> {
  final Map<Snack, int> _qty = {};
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final next = s.nextSlotKey;
    final total = _qty.entries.fold<int>(0, (a, e) => a + e.key.macros.kcal * e.value);
    final count = _qty.values.fold<int>(0, (a, b) => a + b);
    final list = snacks.where((x) => x.name.toLowerCase().contains(_query.toLowerCase())).toList();
    const tints = [KColors.greenSoft, KColors.butter, KColors.peach, KColors.lavender, KColors.sky];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Log food', style: KText.display(26)),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search foods, e.g. banana',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: KColors.surface2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            if (next != null)
              Material(
                color: KColors.greenSoft,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    final meal = meals[s.plan[next]]!;
                    s.toggleLogged(next);
                    showToast(context, '${meal.name} logged.');
                    Navigator.of(context).pop();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(width: 40, height: 40, decoration: BoxDecoration(color: KColors.green, borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.check_rounded, color: KColors.white)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Ate ${slotFor(next).label.toLowerCase()} as planned', style: KText.body(15, weight: FontWeight.w600)),
                          Text('${meals[s.plan[next]]!.name} · ${s.scaled(meals[s.plan[next]]!).kcal} kcal', style: KText.body(12.5, color: KColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.38),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: KColors.line),
                itemBuilder: (_, i) {
                  final x = list[i];
                  final q = _qty[x] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: tints[snacks.indexOf(x) % tints.length], borderRadius: BorderRadius.circular(13)),
                        child: Text(x.name.substring(0, 2), style: KText.display(13)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(x.name, style: KText.body(14.5, weight: FontWeight.w500)),
                          Text('${x.macros.kcal} kcal · ${x.serving}', style: KText.mono(11, spacing: 0)),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Remove ${x.name}',
                        onPressed: q == 0 ? null : () => setState(() => _qty[x] = q - 1),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      SizedBox(width: 16, child: Text('$q', textAlign: TextAlign.center, style: KText.mono(13, color: KColors.ink, spacing: 0))),
                      IconButton(
                        tooltip: 'Add ${x.name}',
                        onPressed: () => setState(() => _qty[x] = q + 1),
                        icon: const Icon(Icons.add_circle_rounded, color: KColors.action),
                      ),
                    ]),
                  );
                },
              ),
            ),
            if (list.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('No match. Try “eggs” or “banana”.', style: KText.body(13, color: KColors.ink3))),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: KColors.ground, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Adding', style: KText.body(12, color: KColors.ink2)),
                    Text('$total kcal', style: KText.display(22)),
                    Text('${fmt(s.remaining - total)} kcal left today', style: KText.body(12, color: KColors.ink2)),
                  ]),
                ),
                PrimaryButton(
                  count == 0 ? 'Pick an item' : 'Log $count item${count == 1 ? '' : 's'}',
                  expand: false,
                  height: 50,
                  onPressed: count == 0
                      ? null
                      : () {
                          s.addSnacks(Map.of(_qty)..removeWhere((_, v) => v == 0));
                          showToast(context, 'Logged $total kcal.');
                          Navigator.of(context).pop();
                        },
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
