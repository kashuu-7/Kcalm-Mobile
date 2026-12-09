import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../onboarding/form_fields.dart';

class GroceryScreen extends StatelessWidget {
  const GroceryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final all = s.groceryItems;
    final done = s.groceryDone;
    final frac = all.isEmpty ? 0.0 : done / all.length;

    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 130), children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Grocery list', style: KText.display(30)),
              Text("Built from this week's plan", style: KText.body(13, color: KColors.ink3)),
            ]),
          ),
          RoundIconButton(Icons.add_rounded, tooltip: 'Add item', bg: KColors.action, fg: KColors.white, border: false, onTap: () => _addItem(context)),
        ]),
        const SizedBox(height: 16),
        KCard(
          radius: 26,
          child: Row(children: [
            RingProgress(
              value: frac,
              size: 96,
              stroke: 10,
              semanticLabel: '$done of ${all.length} items in your cart',
              child: Column(mainAxisSize: MainAxisSize.min, children: [Text('$done', style: KText.display(24)), Text('of ${all.length}', style: KText.body(11, color: KColors.ink3))]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Estimated cost', style: KText.body(12, color: KColors.ink2)),
                Text('\$${s.groceryCost.toStringAsFixed(2)}', style: KText.display(30)),
                Text('\$${s.groceryLeft.toStringAsFixed(2)} still to buy', style: KText.body(12.5, color: KColors.ink2)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SoftButton(
              s.shoppingMode ? 'Shopping mode on · show all' : 'Start shopping mode',
              icon: Icons.shopping_cart_outlined,
              bg: s.shoppingMode ? KColors.action : KColors.greenSoft,
              fg: s.shoppingMode ? KColors.white : KColors.action,
              onPressed: s.toggleShoppingMode,
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'More list actions',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (v) async {
              if (v == 'copy') {
                final text = s.grocery.map((c) => '${c.name.toUpperCase()}\n${c.items.map((i) => '${i.done ? '[x]' : '[ ]'} ${i.name} (${i.qty})').join('\n')}').join('\n\n');
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) showToast(context, 'Grocery list copied. Paste it anywhere.');
              } else if (v == 'clear') {
                s.setAllGrocery(false);
              } else if (v == 'all') {
                s.setAllGrocery(true);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'copy', child: Text('Copy list as text')),
              PopupMenuItem(value: 'all', child: Text('Check everything')),
              PopupMenuItem(value: 'clear', child: Text('Uncheck everything')),
            ],
          ),
        ]),
        const SizedBox(height: 14),
        ...s.grocery.map((c) {
          final items = c.items.where((i) => !s.shoppingMode || !i.done).toList();
          if (items.isEmpty && s.shoppingMode) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: KCard(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: c.color, borderRadius: BorderRadius.circular(10)), child: Text(c.name[0], style: KText.display(13))),
                    const SizedBox(width: 10),
                    Expanded(child: Text(c.name, style: KText.body(15, weight: FontWeight.w600))),
                    Text('${c.items.where((i) => i.done).length}/${c.items.length}', style: KText.mono(11.5, spacing: 0)),
                  ]),
                ),
                ...items.map((i) => Semantics(
                      checked: i.done,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          s.toggleGrocery(i);
                          if (s.groceryItems.every((x) => x.done)) showToast(context, 'Shopping complete!');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: const BoxDecoration(border: Border(top: BorderSide(color: KColors.line))),
                          child: Row(children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: i.done ? KColors.green : KColors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: i.done ? KColors.green : KColors.line2, width: 1.5),
                              ),
                              child: i.done ? const Icon(Icons.check_rounded, size: 16, color: KColors.white) : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(i.name, style: KText.body(14.5, weight: FontWeight.w500, color: i.done ? KColors.ink3 : KColors.ink).copyWith(decoration: i.done ? TextDecoration.lineThrough : null)),
                                Text('${i.qty} · ${i.note}', style: KText.body(12, color: KColors.ink3)),
                              ]),
                            ),
                            Text('\$${i.price.toStringAsFixed(2)}', style: KText.mono(12, color: KColors.ink2, spacing: 0)),
                          ]),
                        ),
                      ),
                    )),
              ]),
            ),
          );
        }),
        if (s.shoppingMode && s.groceryLeft == 0)
          Padding(padding: const EdgeInsets.all(20), child: Center(child: Text('Everything is in your cart.', style: KText.body(15, color: KColors.ink2)))),
      ]),
    );
  }

  Future<void> _addItem(BuildContext context) {
    final s = context.read<AppState>();
    final name = TextEditingController();
    final qty = TextEditingController();
    var cat = s.grocery.first.name;
    final form = GlobalKey<FormState>();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setLocal) => Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Add an item', style: KText.display(24)),
              const SizedBox(height: 14),
              LabeledField(label: 'Item', controller: name, hint: 'e.g. Avocados', validator: (v) => (v ?? '').trim().isEmpty ? 'Enter an item name.' : null),
              const SizedBox(height: 12),
              LabeledField(label: 'Quantity', controller: qty, hint: 'e.g. 3 pieces'),
              const SizedBox(height: 12),
              Text('Aisle', style: KText.body(13, weight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: s.grocery.map((c) => SelectChip(label: c.name, selected: cat == c.name, onTap: () => setLocal(() => cat = c.name))).toList()),
              const SizedBox(height: 18),
              PrimaryButton('Add to list', icon: Icons.add_rounded, onPressed: () {
                if (!(form.currentState?.validate() ?? false)) return;
                s.addGroceryItem(cat, name.text.trim(), qty.text.trim());
                showToast(context, '${name.text.trim()} added.');
                Navigator.of(ctx).pop();
              }),
            ]),
          ),
        ),
      ),
    );
  }
}
