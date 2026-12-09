import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/meal_plan.dart';
import '../../services/kitchen_service.dart';
import '../../state/app_state.dart';
import '../../state/kitchen_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../cook/backend_recipe_player.dart';
import '../onboarding/form_fields.dart';
import '../shell.dart';

// My Kitchen tab (web ke My Kitchen jaisa): "In my kitchen" aur "Shopping list".
// Backend kitchen sirf ApiConfig.kitchenApi on hone par; shopping list hamesha backend se.

const _groupIcons = <String, IconData>{
  'produce': Icons.eco_outlined,
  'meat_seafood': Icons.egg_outlined,
  'dairy': Icons.water_drop_outlined,
  'grains': Icons.grass_rounded,
  'pantry': Icons.kitchen_outlined,
  'frozen': Icons.ac_unit_rounded,
  'other': Icons.auto_awesome_outlined,
};

const _groupColors = <String, Color>{
  'produce': Color(0xFFE5F3DC),
  'meat_seafood': KColors.blush,
  'dairy': KColors.sky,
  'grains': KColors.butter,
  'pantry': KColors.lavender,
  'frozen': KColors.sky,
  'other': KColors.surface2,
};

const _palettes = <List<Color>>[
  [Color(0xFFF6D365), Color(0xFFFDA085), Color(0xFFE9F6EC)],
  [Color(0xFFD4FC79), Color(0xFF96E6A1), Color(0xFFFFF3CF)],
  [Color(0xFFFBC2EB), Color(0xFFA6C1EE), Color(0xFFF0EDFD)],
  [Color(0xFFFFECD2), Color(0xFFFCB69F), Color(0xFFFFEFE7)],
  [Color(0xFFE0C3FC), Color(0xFF8EC5FC), Color(0xFFE7F3FC)],
];

List<Color> _paletteFor(String name) {
  var h = 0;
  for (final c in name.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _palettes[h % _palettes.length];
}

String _num(int? n, String unit) => n == null ? '—' : '$n$unit';

class MyKitchenScreen extends StatefulWidget {
  const MyKitchenScreen({super.key});

  @override
  State<MyKitchenScreen> createState() => _MyKitchenScreenState();
}

class _MyKitchenScreenState extends State<MyKitchenScreen> {
  int _segment = 0; // 0 = in my kitchen, 1 = shopping list
  String _query = '';
  bool _hideBought = false;

  // Data tab khulne par load hota hai (MainShell.select), app start par nahi:
  // IndexedStack saari tabs pehle hi bana deta hai.

  Future<void> _refresh() async {
    final k = context.read<KitchenState>();
    await Future.wait([
      k.loadGrocery(),
      if (k.backendKitchen) k.refreshKitchen(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.watch<KitchenState>();
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: KColors.action,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            Text('My Kitchen', style: KText.display(30)),
            Text(
              k.backendKitchen
                  ? 'Tick what you have. Kcalm finds recipes around it.'
                  : 'Your shopping list, built from this week\'s plan.',
              style: KText.body(13, color: KColors.ink3),
            ),
            const SizedBox(height: 14),
            _SegmentTabs(
              index: _segment,
              labels: [
                'In my kitchen${k.backendKitchen ? ' · ${k.availableCount}' : ''}',
                'Shopping list · ${k.groceryRemaining}',
              ],
              icons: const [Icons.kitchen_outlined, Icons.shopping_cart_outlined],
              onChanged: (i) => setState(() => _segment = i),
            ),
            const SizedBox(height: 16),
            if (_segment == 0) ..._kitchenBody(context, k) else ..._shoppingBody(context, k),
          ],
        ),
      ),
    );
  }

  /* ======================= In my kitchen ======================= */

  List<Widget> _kitchenBody(BuildContext context, KitchenState k) {
    if (!k.backendKitchen) {
      return [
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: KColors.greenSoft, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.kitchen_outlined, color: KColors.action),
            ),
            const SizedBox(height: 12),
            Text('My Kitchen is almost here', style: KText.display(20)),
            const SizedBox(height: 6),
            Text(
              'Soon you can tick the ingredients you have and get recipes built around them. '
              'Your shopping list already works.',
              style: KText.body(13.5, color: KColors.ink2),
            ),
            const SizedBox(height: 14),
            SoftButton('Open shopping list',
                icon: Icons.shopping_cart_outlined, onPressed: () => setState(() => _segment = 1)),
          ]),
        ),
      ];
    }

    if (k.status == LoadStatus.loading) {
      return [
        const KCard(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (k.status == LoadStatus.error) {
      return [
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k.notice ?? "Couldn't load your kitchen.", style: KText.body(14, color: KColors.peachInk)),
            const SizedBox(height: 12),
            SoftButton('Try again', icon: Icons.refresh_rounded, onPressed: k.retry),
          ]),
        ),
      ];
    }

    final locked = k.stale;
    final ticked = k.ticked;
    final q = _query.trim().toLowerCase();
    final chips = k.chips;
    final groups = <Widget>[];
    for (final g in kitchenCategories) {
      final all = chips.where((c) => c.group == g).toList();
      final shown = q.isEmpty ? all : all.where((c) => c.label.toLowerCase().contains(q)).toList();
      if (shown.isEmpty) continue;
      groups.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _GroupCard(
          group: g,
          all: all,
          shown: shown,
          ticked: ticked,
          pending: k.pending,
          locked: locked,
          onToggle: (key) {
            HapticFeedback.selectionClick();
            k.toggle(key);
          },
          onMany: (keys, on) => k.setMany(keys, on),
        ),
      ));
    }

    return [
      TextField(
        onChanged: (v) => setState(() => _query = v),
        style: KText.body(15),
        decoration: InputDecoration(
          hintText: 'Find an ingredient…',
          hintStyle: KText.body(15, color: KColors.ink3),
          prefixIcon: const Icon(Icons.search_rounded, color: KColors.ink3),
          filled: true,
          fillColor: KColors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: KColors.line2)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: KColors.green, width: 1.5)),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: SoftButton('Add ingredient',
              icon: Icons.add_rounded, onPressed: locked ? null : () => _addIngredient(context)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SoftButton('Clear all',
              icon: Icons.close_rounded,
              bg: KColors.surface2,
              fg: KColors.ink,
              onPressed: locked || k.availableCount == 0 ? null : () => k.clearAll()),
        ),
      ]),
      const SizedBox(height: 12),
      if (k.notice != null) ...[
        _NoticeBanner(
          text: '${k.notice}${k.stale ? ' Showing your last saved kitchen.' : ''}',
          actionLabel: k.stale ? 'Refresh' : null,
          onAction: k.stale ? k.retry : null,
          onDismiss: k.stale ? null : k.dismissNotice,
        ),
        const SizedBox(height: 12),
      ],
      if (groups.isEmpty)
        KCard(
          child: Text(
            q.isNotEmpty
                ? 'No ingredient matches "${_query.trim()}". Use Add ingredient to create it.'
                : 'No ingredients yet. Use Add ingredient to start your kitchen.',
            style: KText.body(14, color: KColors.ink3),
          ),
        )
      else
        ...groups,
      const SizedBox(height: 6),
      const _CookPanel(),
      if (k.hasResults) ...[
        const SizedBox(height: 22),
        const _RecipeResults(),
      ],
    ];
  }

  Future<void> _addIngredient(BuildContext context) {
    final k = context.read<KitchenState>();
    final name = TextEditingController();
    var cat = 'produce';
    var busy = false;
    String? error;
    final form = GlobalKey<FormState>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setLocal) => Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Add an ingredient', style: KText.display(24)),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Ingredient',
                controller: name,
                hint: 'e.g. Mushrooms',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter an ingredient name.' : null,
              ),
              const SizedBox(height: 12),
              Text('Category', style: KText.body(13, weight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kitchenCategories
                    .map((c) => SelectChip(
                          label: kitchenCategoryLabels[c] ?? c,
                          selected: cat == c,
                          onTap: () => setLocal(() => cat = c),
                        ))
                    .toList(),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: KText.body(12.5, color: KColors.roseInk)),
              ],
              const SizedBox(height: 18),
              PrimaryButton(busy ? 'Adding…' : 'Add to my kitchen',
                  icon: Icons.add_rounded,
                  onPressed: busy
                      ? null
                      : () async {
                          if (!(form.currentState?.validate() ?? false)) return;
                          setLocal(() {
                            busy = true;
                            error = null;
                          });
                          final err = await k.addCustom(name.text, cat);
                          if (!ctx.mounted) return;
                          if (err != null) {
                            setLocal(() {
                              busy = false;
                              error = err;
                            });
                            return;
                          }
                          Navigator.of(ctx).pop();
                        }),
            ]),
          ),
        ),
      ),
    );
  }

  /* ======================= Shopping list ======================= */

  List<Widget> _shoppingBody(BuildContext context, KitchenState k) {
    final header = Row(children: [
      Expanded(child: Text('Shopping list', style: KText.display(22))),
      PopupMenuButton<String>(
        tooltip: 'More list actions',
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (v) async {
          if (v == 'copy') {
            final text = [
              "This week's grocery list",
              '',
              ...k.grocery.map((g) => '${g.checked ? '[x]' : '[ ]'} ${g.name} - ${g.qty}'),
            ].join('\n');
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) showToast(context, 'Shopping list copied. Paste it anywhere.');
          } else if (v == 'hide') {
            setState(() => _hideBought = !_hideBought);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'copy', child: Text('Copy list as text')),
          PopupMenuItem(value: 'hide', child: Text(_hideBought ? 'Show bought items' : 'Hide bought items')),
        ],
      ),
      RoundIconButton(Icons.add_rounded,
          tooltip: 'Add item',
          bg: KColors.action,
          fg: KColors.white,
          border: false,
          onTap: k.listId == null ? null : () => _addGroceryItem(context)),
    ]);

    if (k.groceryStatus == LoadStatus.loading && k.grocery.isEmpty) {
      return [
        header,
        const SizedBox(height: 12),
        KCard(child: Text('Loading your list…', style: KText.body(14, color: KColors.ink3))),
      ];
    }
    if (k.groceryStatus == LoadStatus.error && k.grocery.isEmpty) {
      return [
        header,
        const SizedBox(height: 12),
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Couldn't load your shopping list. Please try again in a moment.",
                style: KText.body(14, color: KColors.peachInk)),
            const SizedBox(height: 12),
            SoftButton('Try again', icon: Icons.refresh_rounded, onPressed: () => k.loadGrocery()),
          ]),
        ),
      ];
    }

    final visible = k.grocery.where((g) => !_hideBought || !g.checked).toList();
    final sections = <Widget>[];
    for (final cat in kitchenCategories) {
      final list = visible.where((g) => (kitchenCategories.contains(g.category) ? g.category : 'other') == cat).toList();
      if (list.isEmpty) continue;
      final all = k.grocery.where((g) => g.category == cat).toList();
      sections.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: KCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _groupColors[cat], borderRadius: BorderRadius.circular(10)),
                  child: Icon(_groupIcons[cat], size: 16, color: KColors.ink2),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(kitchenCategoryLabels[cat] ?? cat, style: KText.body(15, weight: FontWeight.w600))),
                Text('${all.where((g) => g.checked).length}/${all.length}', style: KText.mono(11.5, spacing: 0)),
              ]),
            ),
            ...list.map((g) => _GroceryRow(
                  entry: g,
                  busy: k.buying.contains(g.id) || k.unknown.contains(g.id),
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    final msg = await k.toggleGrocery(g.id);
                    if (msg != null && context.mounted) showToast(context, msg);
                  },
                )),
          ]),
        ),
      ));
    }

    return [
      header,
      const SizedBox(height: 12),
      if (k.grocery.isEmpty)
        KCard(child: Text('Your shopping list is empty. Add an item above.', style: KText.body(14, color: KColors.ink3)))
      else if (sections.isEmpty)
        KCard(child: Text('Everything is bought.', style: KText.body(14, color: KColors.ink3)))
      else
        ...sections,
      const SizedBox(height: 4),
      Text(
        k.backendKitchen
            ? 'Ticking an item marks it bought and adds it to your kitchen.'
            : 'Tick items as you shop.',
        style: KText.body(12, color: KColors.ink3),
      ),
    ];
  }

  Future<void> _addGroceryItem(BuildContext context) {
    final k = context.read<KitchenState>();
    final name = TextEditingController();
    final qty = TextEditingController();
    var cat = 'produce';
    var touched = false; // user ne khud category chuni
    var busy = false;
    String? error;
    final form = GlobalKey<FormState>();
    return showModalBottomSheet<void>(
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
              LabeledField(
                label: 'Item',
                controller: name,
                hint: 'e.g. Lemons',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter an item name.' : null,
                onChanged: (v) {
                  if (touched) return;
                  final guess = k.catalogCategoryFor(v);
                  if (guess != null && guess != cat) setLocal(() => cat = guess);
                },
              ),
              const SizedBox(height: 12),
              LabeledField(label: 'Quantity', controller: qty, hint: 'e.g. 3 or 500 g'),
              const SizedBox(height: 12),
              Text('Aisle', style: KText.body(13, weight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kitchenCategories
                    .map((c) => SelectChip(
                          label: kitchenCategoryLabels[c] ?? c,
                          selected: cat == c,
                          onTap: () => setLocal(() {
                            cat = c;
                            touched = true;
                          }),
                        ))
                    .toList(),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: KText.body(12.5, color: KColors.roseInk)),
              ],
              const SizedBox(height: 18),
              PrimaryButton(busy ? 'Adding…' : 'Add to list',
                  icon: Icons.add_rounded,
                  onPressed: busy
                      ? null
                      : () async {
                          if (!(form.currentState?.validate() ?? false)) return;
                          setLocal(() {
                            busy = true;
                            error = null;
                          });
                          final err = await k.addGroceryItem(name.text, qty.text, cat);
                          if (!ctx.mounted) return;
                          if (err != null) {
                            setLocal(() {
                              busy = false;
                              error = err;
                            });
                            return;
                          }
                          Navigator.of(ctx).pop();
                        }),
            ]),
          ),
        ),
      ),
    );
  }
}

/* ======================= Small widgets ======================= */

class _SegmentTabs extends StatelessWidget {
  const _SegmentTabs({required this.index, required this.labels, required this.icons, required this.onChanged});
  final int index;
  final List<String> labels;
  final List<IconData> icons;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: KColors.surface2, borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 42,
                  decoration: BoxDecoration(
                    color: i == index ? KColors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icons[i], size: 16, color: i == index ? KColors.ink : KColors.ink3),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(labels[i],
                          overflow: TextOverflow.ellipsis,
                          style: KText.body(13, color: i == index ? KColors.ink : KColors.ink3, weight: FontWeight.w500)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.label, required this.options, required this.selected, required this.onChanged});
  final String label;
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: KText.body(12, color: KColors.ink3)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: KColors.surface2, borderRadius: BorderRadius.circular(999)),
        child: Row(children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? KColors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(options[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KText.body(12.5, color: i == selected ? KColors.ink : KColors.ink2)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.text, this.actionLabel, this.onAction, this.onDismiss});
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: KColors.peach,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x55F2A07E)),
      ),
      child: Row(children: [
        Expanded(child: Text(text, style: KText.body(13, color: KColors.peachInk))),
        if (actionLabel != null)
          TextButton(
              onPressed: onAction,
              child: Text(actionLabel!, style: KText.body(13, color: KColors.ink, weight: FontWeight.w600))),
        if (onDismiss != null)
          IconButton(
              tooltip: 'Dismiss',
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18, color: KColors.peachInk)),
      ]),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.all,
    required this.shown,
    required this.ticked,
    required this.pending,
    required this.locked,
    required this.onToggle,
    required this.onMany,
  });

  final String group;
  final List<KitchenChip> all;
  final List<KitchenChip> shown;
  final Set<String> ticked;
  final Set<String> pending;
  final bool locked;
  final ValueChanged<String> onToggle;
  final void Function(List<String> keys, bool on) onMany;

  @override
  Widget build(BuildContext context) {
    final label = kitchenCategoryLabels[group] ?? group;
    final inStock = all.where((c) => ticked.contains(c.key)).length;
    final keys = all.map((c) => c.key).toList();
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: KColors.greenSoft, borderRadius: BorderRadius.circular(13)),
            child: Icon(_groupIcons[group], size: 18, color: KColors.ink2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: KText.display(16)),
              const SizedBox(height: 2),
              Text('$inStock of ${all.length} in stock', style: KText.body(12, color: KColors.ink3)),
            ]),
          ),
          TextButton(
            onPressed: locked ? null : () => onMany(keys, true),
            child: Text('All', style: KText.body(13, color: KColors.ink2)),
          ),
          TextButton(
            onPressed: locked ? null : () => onMany(keys, false),
            child: Text('None', style: KText.body(13, color: KColors.ink2)),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: shown.map((c) {
            final busy = pending.contains(c.key);
            final chip = SelectChip(
              label: c.label,
              selected: ticked.contains(c.key),
              onTap: () {
                if (busy || locked) return;
                onToggle(c.key);
              },
            );
            final faded = Opacity(opacity: busy ? 0.5 : 1, child: chip);
            return c.custom
                ? Tooltip(message: 'Your own item: tracked in your kitchen, not used to match recipes', child: faded)
                : faded;
          }).toList(),
        ),
      ]),
    );
  }
}

class _GroceryRow extends StatelessWidget {
  const _GroceryRow({required this.entry, required this.busy, required this.onTap});
  final GroceryEntry entry;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = entry.checked;
    return Semantics(
      checked: done,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: Opacity(
          opacity: busy ? 0.55 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: KColors.line))),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: done ? KColors.green : KColors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: done ? KColors.green : KColors.line2, width: 1.5),
                ),
                child: done ? const Icon(Icons.check_rounded, size: 16, color: KColors.white) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(entry.name,
                      style: KText.body(14.5, weight: FontWeight.w500, color: done ? KColors.ink3 : KColors.ink)
                          .copyWith(decoration: done ? TextDecoration.lineThrough : null)),
                  if (entry.qty.isNotEmpty) Text(entry.qty, style: KText.body(12, color: KColors.ink3)),
                ]),
              ),
              if (busy)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
          ),
        ),
      ),
    );
  }
}

/* ======================= Cook from my kitchen ======================= */

class _CookPanel extends StatelessWidget {
  const _CookPanel();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<KitchenState>();
    final app = context.watch<AppState>();
    final mealIndex = kitchenMeals.indexWhere((m) => m.id == k.meal);
    return KCard(
      radius: 26,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: KColors.greenSoft, borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.soup_kitchen_outlined, size: 18, color: KColors.action),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cook from my kitchen', style: KText.display(16)),
              Text('Recipes matched to what you ticked', style: KText.body(12, color: KColors.ink3)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        _Segmented(
          label: 'Meal',
          options: kitchenMeals.map((m) => m.label).toList(),
          selected: mealIndex < 0 ? 1 : mealIndex,
          onChanged: (i) => k.setMeal(kitchenMeals[i].id),
        ),
        const SizedBox(height: 12),
        _Segmented(
          label: 'Time',
          options: kitchenTimeOptions.map((t) => t.label).toList(),
          selected: k.timeIndex,
          onChanged: k.setTimeIndex,
        ),
        const SizedBox(height: 12),
        _Segmented(
          label: 'Ingredients',
          options: const ['Only what I have', 'Up to 2 extras'],
          selected: k.extras ? 1 : 0,
          onChanged: (i) => k.setExtras(i == 1),
        ),
        const SizedBox(height: 14),
        // Backend per-meal target nahi deta, is liye din ka target (backend developer ki hidayat)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: KColors.ground, borderRadius: BorderRadius.circular(14)),
          child: Text.rich(TextSpan(style: KText.body(13, color: KColors.ink2), children: [
            const TextSpan(text: 'Your day: '),
            TextSpan(
                text: '${fmt(app.targets.kcal)} kcal',
                style: KText.body(13, color: KColors.ink, weight: FontWeight.w600)),
            const TextSpan(text: ' · '),
            TextSpan(
                text: '${app.targets.protein} g protein',
                style: KText.body(13, color: KColors.ink, weight: FontWeight.w600)),
          ])),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          k.recipesLoading ? 'Finding recipes…' : 'Find recipes',
          icon: Icons.auto_awesome_rounded,
          onPressed: k.recipesLoading || k.stale ? null : () => k.findRecipes(),
        ),
        if (k.recipeMessage != null) ...[
          const SizedBox(height: 8),
          Text(k.recipeMessage!, style: KText.body(12.5, color: KColors.peachInk)),
        ],
        const SizedBox(height: 8),
        Text(
          '${k.availableCount} ingredient${k.availableCount == 1 ? '' : 's'} ticked. '
          'Matching checks which ingredients you have, not how much.',
          style: KText.body(12, color: KColors.ink3),
        ),
      ]),
    );
  }
}

class _RecipeResults extends StatelessWidget {
  const _RecipeResults();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<KitchenState>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      MonoLabel('${mealLabel(k.resultsMeal)} · ${k.recipeTotal} match${k.recipeTotal == 1 ? '' : 'es'}'),
      const SizedBox(height: 4),
      Text('Recipes from your kitchen', style: KText.display(24)),
      const SizedBox(height: 12),
      if (k.recipes.isEmpty)
        KCard(
          child: Text(
            'No recipe fits right now. Try "Up to 2 extras", a longer time, or tick a few more ingredients.',
            style: KText.body(14, color: KColors.ink2),
          ),
        )
      else
        ...k.recipes.map((r) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _RecipeCard(recipe: r, mealType: k.resultsMeal),
            )),
      if (k.canShowMore)
        Center(
          child: SecondaryButton(
            k.recipesLoading ? 'Loading…' : 'Show more recipes',
            expand: false,
            height: 46,
            onPressed: k.recipesLoading ? null : () => k.findRecipes(more: true),
          ),
        ),
      if (k.recipeNotes.isNotEmpty) ...[
        const SizedBox(height: 10),
        ...k.recipeNotes.map((n) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(n, style: KText.body(11.5, color: KColors.ink3)),
            )),
      ],
    ]);
  }
}

class _RecipeArt extends StatelessWidget {
  const _RecipeArt({required this.recipe});
  final KitchenRecipe recipe;
  static const double height = 140;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(recipe.name);
    final fallback = Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [palette[0], palette[1]]),
      ),
      alignment: Alignment.center,
      child: PlateArt(palette: palette, size: height * 0.62, label: recipe.name),
    );
    final url = recipe.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: url == null || url.isEmpty
          ? fallback
          : Image.network(
              url,
              height: height,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.mealType});
  final KitchenRecipe recipe;
  final String mealType;

  @override
  Widget build(BuildContext context) {
    final r = recipe;
    final servings = r.servings == r.servings.roundToDouble() ? '${r.servings.toInt()}' : r.servings.toStringAsFixed(1);
    final percent = (r.matchFraction * 100).round();
    return KCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          _RecipeArt(recipe: r),
          Positioned(
            top: 10,
            left: 10,
            child: Pill('From your kitchen', bg: const Color(0xE6FFFFFF), fg: KColors.ink2, icon: Icons.edit_outlined),
          ),
        ]),
        const SizedBox(height: 12),
        Text(r.name, style: KText.display(19)),
        const SizedBox(height: 4),
        Text(
          'Makes $servings serving${r.servings == 1 ? '' : 's'}'
          '${r.requiredEquipment.isEmpty ? '' : ' · Needs ${r.requiredEquipment.join(', ')}'}',
          style: KText.body(12.5, color: KColors.ink3),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(_num(r.perServingAmount('calories'), ' kcal'), bg: KColors.peach, fg: KColors.peachInk, mono: true),
          Pill('${_num(r.perServingAmount('protein'), 'g')} P', bg: KColors.greenSoft, fg: KColors.action, mono: true),
          Pill('${_num(r.perServingAmount('carbohydrates'), 'g')} C', bg: KColors.sky, fg: KColors.skyInk, mono: true),
          Pill('${r.totalTimeMinutes} min', icon: Icons.schedule_rounded, mono: true),
        ]),
        if (!r.nutritionComplete) ...[
          const SizedBox(height: 6),
          Text('Some nutrition values are unavailable.', style: KText.body(12, color: KColors.ink3)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Text(
              'Uses ${r.matchedCount} of your items${r.totalIngredients > r.matchedCount ? ' (${r.totalIngredients} needed)' : ''}',
              style: KText.body(12.5, color: KColors.ink2),
            ),
          ),
          Text('$percent%', style: KText.body(12.5, weight: FontWeight.w600)),
        ]),
        const SizedBox(height: 6),
        MacroBar(value: r.matchFraction, color: KColors.green, height: 5),
        const SizedBox(height: 10),
        if (r.missing.isEmpty)
          const Pill('Everything is in your kitchen', bg: KColors.greenSoft, fg: KColors.action, icon: Icons.check_rounded)
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(color: KColors.peach, borderRadius: BorderRadius.circular(999)),
            child: Text('You need: ${r.missing.map((m) => m.name).join(', ')}',
                style: KText.body(12.5, color: KColors.peachInk)),
          ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            flex: 3,
            child: PrimaryButton('Cook now',
                icon: Icons.play_arrow_rounded,
                height: 44,
                onPressed: () => cookKitchenRecipe(context, r, mealType)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: SecondaryButton('Recipe',
                height: 44, onPressed: () => showKitchenRecipeSheet(context, r, mealType)),
          ),
          const SizedBox(width: 8),
          RoundIconButton(Icons.event_available_outlined,
              tooltip: 'Add to my plan', onTap: () => addKitchenRecipeToPlan(context, r, mealType)),
        ]),
      ]),
    );
  }
}

/* ======================= Actions ======================= */

/// Plan ke bahar ki recipe: direct cooking session, player mein khulti hai (plan mein log nahi hoti).
Future<void> cookKitchenRecipe(BuildContext context, KitchenRecipe recipe, String mealType) async {
  final k = context.read<KitchenState>();
  final app = context.read<AppState>();
  showToast(context, 'Opening ${recipe.name}…');
  try {
    final snapshot = await k.startCooking(recipe.recipeId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final meal = MealPlanMeal(
      id: 'kitchen-${recipe.recipeId}',
      imageUrl: recipe.imageUrl,
      mealType: mealType,
      recipeId: recipe.recipeId,
      recipeName: recipe.name,
      servings: 1,
      position: 0,
      scheduledTime: null,
      nutrition: const <String, double>{},
    );
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BackendRecipePlayerScreen(state: app, meal: meal, snapshot: snapshot, logOnFinish: false),
    ));
  } catch (e) {
    if (context.mounted) showToast(context, "Couldn't open this recipe. ${kitchenErrorMessage(e)}");
  }
}

/// "Add to my plan": aaj ke usi meal ki jagah (confirm ke baad, backend swap + recipe_id).
Future<void> addKitchenRecipeToPlan(BuildContext context, KitchenRecipe recipe, String mealType) async {
  final k = context.read<KitchenState>();
  final app = context.read<AppState>();
  showToast(context, "Checking today's plan…");
  final check = await k.checkTodaySlot(recipe.recipeId, mealType);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  final slot = check.slot;
  if (slot == null) {
    showToast(context, check.message ?? "Couldn't add this recipe to your plan.");
    return;
  }
  final label = slot.slotLabel.toLowerCase();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: KColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(slot.currentName == null ? "Add to today's $label?" : "Replace today's $label?",
          style: KText.display(20)),
      content: Text(
        slot.currentName == null
            ? 'Add ${recipe.name} as today\'s $label?'
            : 'Replace ${slot.currentName} with ${recipe.name}?',
        style: KText.body(14, color: KColors.ink2),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: KColors.action),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(slot.currentName == null ? 'Add' : 'Replace'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  showToast(context, 'Saving…');
  final err = await k.replaceTodayMeal(slot, recipe.recipeId);
  // Home/Plan tab taaza (swap kamyab ho ya jawab gum, dono surat mein)
  app.loadMealPlanForDate(DateTime.now(), force: true);
  if (!context.mounted) return;
  if (err != null) {
    showToast(context, err);
    return;
  }
  showToast(context, "Added to today's $label.", actionLabel: 'View plan', onAction: () {
    if (context.mounted) MainShell.switchTab(context, 1);
  });
}

const _phaseLabels = <String, String>{
  'prep': 'Prep.',
  'cook': 'Cook.',
  'rest': 'Rest.',
  'assemble': 'Assemble.',
  'serve': 'Serve.',
};

/// Recipe popup: ingredients (ek serving, gram) aur steps.
Future<void> showKitchenRecipeSheet(BuildContext context, KitchenRecipe recipe, String mealType) {
  final k = context.read<KitchenState>();
  final missing = recipe.missing.map((m) => m.foodId).toSet();
  final detail = k.recipeDetail(recipe.recipeId); // ek hi baar (sheet rebuild par dobara nahi)
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.88),
        child: FutureBuilder<Map<String, dynamic>>(
          future: detail,
          builder: (ctx, snap) {
            final r = recipe;
            final children = <Widget>[
              Text(r.name, style: KText.display(23)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill(_num(r.perServingAmount('calories'), ' kcal'), bg: KColors.peach, fg: KColors.peachInk, mono: true),
                Pill('${_num(r.perServingAmount('protein'), 'g')} protein', bg: KColors.greenSoft, fg: KColors.action, mono: true),
                Pill('${_num(r.perServingAmount('carbohydrates'), 'g')} carbs', bg: KColors.sky, fg: KColors.skyInk, mono: true),
                Pill('${_num(r.perServingAmount('fat'), 'g')} fat', mono: true),
                Pill('${r.totalTimeMinutes} min', icon: Icons.schedule_rounded, mono: true),
              ]),
              const SizedBox(height: 6),
              Text('Nutrition and amounts are per serving.', style: KText.body(12, color: KColors.ink3)),
              const SizedBox(height: 18),
              Text('Ingredients', style: KText.display(18)),
              const SizedBox(height: 4),
            ];

            if (snap.hasError) {
              children.add(Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text("Couldn't load this recipe. Please try again.", style: KText.body(14, color: KColors.ink2)),
              ));
            } else if (!snap.hasData) {
              children.add(const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ));
            } else {
              final d = snap.data!;
              final rawServings = d['servings'];
              final servings = rawServings is num && rawServings > 0 ? rawServings.toDouble() : 1.0;
              final ingredients = (d['ingredients'] as List? ?? const []).whereType<Map>().toList()
                ..sort((a, b) => ((a['position'] as num?) ?? 0).compareTo((b['position'] as num?) ?? 0));
              for (final i in ingredients) {
                final have = !missing.contains(i['food_id']?.toString());
                final grams = (i['quantity_grams'] as num?) ?? 0;
                children.add(Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                  child: Row(children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: have ? KColors.green : const Color(0xFFF2A07E), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(TextSpan(style: KText.body(14), children: [
                        TextSpan(text: (i['food_name'] ?? '').toString()),
                        if (!have) TextSpan(text: '  (need)', style: KText.body(12, color: KColors.peachInk)),
                      ])),
                    ),
                    Text('${(grams / servings).round()} g', style: KText.mono(12.5, color: KColors.ink2, spacing: 0)),
                  ]),
                ));
              }
              final steps = (d['steps'] as List? ?? const []).whereType<Map>().toList()
                ..sort((a, b) => ((a['position'] as num?) ?? 0).compareTo((b['position'] as num?) ?? 0));
              if (steps.isNotEmpty) {
                children.add(const SizedBox(height: 18));
                children.add(Text('Steps', style: KText.display(18)));
                children.add(const SizedBox(height: 6));
                for (var n = 0; n < steps.length; n++) {
                  final s = steps[n];
                  final lead = _phaseLabels[(s['phase'] ?? '').toString()];
                  children.add(Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text.rich(TextSpan(style: KText.body(14, color: KColors.ink2, height: 1.5), children: [
                      TextSpan(text: '${n + 1}. '),
                      if (lead != null)
                        TextSpan(text: '$lead ', style: KText.body(14, color: KColors.ink, weight: FontWeight.w600)),
                      TextSpan(text: (s['instruction'] ?? '').toString()),
                    ])),
                  ));
                }
              }
            }

            children.addAll([
              const SizedBox(height: 20),
              PrimaryButton('Cook now', icon: Icons.play_arrow_rounded, onPressed: () {
                Navigator.of(sheetContext).pop();
                cookKitchenRecipe(context, recipe, mealType);
              }),
              const SizedBox(height: 10),
              SecondaryButton("Add to today's plan", icon: Icons.event_available_outlined, onPressed: () {
                Navigator.of(sheetContext).pop();
                addKitchenRecipeToPlan(context, recipe, mealType);
              }),
            ]);

            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: children,
            );
          },
        ),
      ),
    ),
  );
}
