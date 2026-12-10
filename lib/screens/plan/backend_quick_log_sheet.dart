import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/backend_nutrition.dart';
import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Boss ka "Log food" design, backend ke saath:
/// - "Ate X as planned" → plan ka agla meal log
/// - Foods catalog (/foods) se search, + / − se servings
/// - Na mile to apna item (naam + kcal + macros)
/// Sab aaj ki date par /nutrition/snacks mein jata hai.
Future<void> showBackendQuickLog(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => const _BackendQuickLogSheet(),
  );
}

/// Ek food ki serving aur us serving ki nutrition (detail se)
class _FoodInfo {
  const _FoodInfo(
      {required this.servingName,
      required this.grams,
      required this.kcal,
      required this.complete});
  final String servingName;
  final double grams; // ek serving
  final double kcal; // ek serving
  final bool complete; // chaaron macros hain? warna backend 422 deta hai

  static _FoodInfo fromDetail(Map<String, dynamic> d) {
    final nutrients = <String, double>{
      for (final n in (d['nutrients_per_100g'] as List? ?? const []))
        if (n is Map && n['amount'] is num)
          n['code'].toString(): (n['amount'] as num).toDouble(),
    };
    final servings = (d['servings'] as List? ?? const [])
        .whereType<Map>()
        .where((s) => s['grams'] is num && (s['grams'] as num) > 0)
        .toList();
    final first = servings.isEmpty ? null : servings.first;
    final grams = first == null ? 100.0 : (first['grams'] as num).toDouble();
    final name = first == null
        ? '100 g'
        : '${first['name']} · ${grams.round()} g';
    final complete = const ['calories', 'protein', 'carbohydrates', 'fat']
        .every(nutrients.containsKey);
    return _FoodInfo(
      servingName: name,
      grams: grams,
      kcal: (nutrients['calories'] ?? 0) * grams / 100,
      complete: complete,
    );
  }
}

class _Custom {
  const _Custom(this.name, this.kcal, this.protein, this.carbs, this.fat);
  final String name;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
}

class _BackendQuickLogSheet extends StatefulWidget {
  const _BackendQuickLogSheet();
  @override
  State<_BackendQuickLogSheet> createState() => _BackendQuickLogSheetState();
}

class _BackendQuickLogSheetState extends State<_BackendQuickLogSheet> {
  static const _tints = [
    KColors.greenSoft,
    KColors.butter,
    KColors.peach,
    KColors.lavender,
    KColors.sky
  ];

  final _search = TextEditingController();
  Timer? _debounce;
  int _searchSeq = 0;

  List<Map<String, dynamic>> _foods = const [];
  bool _searching = true;
  String? _searchError;

  final Map<String, String> _names = {}; // foodId → naam
  final Map<String, _FoodInfo> _info = {}; // detail aa chuki
  final Set<String> _loadingInfo = {};
  final Map<String, int> _qty = {}; // foodId → servings
  final List<_Custom> _custom = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(v));
  }

  Future<void> _runSearch(String q) async {
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final list = await context.read<ProgressState>().searchFoods(q);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _foods = list;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _foods = const [];
        _searching = false;
        _searchError = 'Could not search foods. Check your connection.';
      });
    }
  }

  Future<void> _add(String id, String name) async {
    _names[id] = name;
    if (!_info.containsKey(id)) {
      if (_loadingInfo.contains(id)) return;
      setState(() => _loadingInfo.add(id));
      try {
        final d = await context.read<ProgressState>().foodDetail(id);
        if (!mounted) return;
        final info = _FoodInfo.fromDetail(d);
        setState(() {
          _loadingInfo.remove(id);
          _info[id] = info;
        });
        if (!info.complete) {
          showToast(context,
              '$name has no full nutrition yet. Add it as your own item instead.');
          return;
        }
      } catch (_) {
        if (!mounted) return;
        setState(() => _loadingInfo.remove(id));
        showToast(context, 'Could not load $name.');
        return;
      }
    }
    if (_info[id]?.complete != true) return;
    setState(() => _qty[id] = (_qty[id] ?? 0) + 1);
  }

  void _remove(String id) {
    final q = _qty[id] ?? 0;
    if (q == 0) return;
    setState(() => q == 1 ? _qty.remove(id) : _qty[id] = q - 1);
  }

  double get _total =>
      _qty.entries.fold<double>(
          0, (a, e) => a + (_info[e.key]?.kcal ?? 0) * e.value) +
      _custom.fold<double>(0, (a, c) => a + c.kcal);

  int get _count => _qty.values.fold<int>(0, (a, b) => a + b) + _custom.length;

  Future<void> _save() async {
    if (_saving || _count == 0) return;
    setState(() => _saving = true);
    final total = _total;
    final error = await context.read<ProgressState>().logSnacks(
          foods: [
            for (final e in _qty.entries)
              SnackFood(e.key, _info[e.key]!.grams * e.value),
          ],
          custom: [
            for (final c in _custom)
              CustomSnack(
                  name: c.name,
                  calories: c.kcal,
                  protein: c.protein,
                  carbs: c.carbs,
                  fat: c.fat),
          ],
        );
    if (!mounted) return;
    if (error != null) {
      setState(() => _saving = false);
      showToast(context, error);
      return;
    }
    showToast(context, 'Logged ${fmt(total)} kcal.');
    Navigator.of(context).pop();
  }

  Future<void> _ateAsPlanned(AppState s) async {
    final meal = s.backendNextMeal;
    if (meal == null) return;
    await s.toggleBackendMealLogged(meal);
    if (!mounted) return;
    if (s.mealActionError != null) {
      showToast(context, 'Could not log ${meal.recipeName}.');
      return;
    }
    showToast(context, '${meal.recipeName} logged.');
    Navigator.of(context).pop();
  }

  Future<void> _addOwn() async {
    final item = await showDialog<_Custom>(
        context: context, builder: (_) => const _CustomFoodDialog());
    if (item == null || !mounted) return;
    setState(() => _custom.add(item));
  }

  Future<void> _deleteLogged(Map<String, dynamic> snack) async {
    final id = snack['id']?.toString();
    if (id == null) return;
    final error = await context.read<ProgressState>().deleteSnack(id);
    if (!mounted) return;
    showToast(context, error ?? '${snack['name'] ?? 'Item'} removed.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = context.watch<ProgressState>();
    final next = s.backendNextMeal;
    final eaten = EatenToday.of(s, p);
    final total = _total;
    final count = _count;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Log food', style: KText.display(26)),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: _onQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search foods, e.g. banana',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: KColors.surface2,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                if (next != null)
                  Material(
                    color: KColors.greenSoft,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _saving ? null : () => _ateAsPlanned(s),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                  color: KColors.green,
                                  borderRadius: BorderRadius.circular(13)),
                              child: const Icon(Icons.check_rounded,
                                  color: KColors.white)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      'Ate ${slotLabelOf(next.mealType).toLowerCase()} as planned',
                                      style: KText.body(15,
                                          weight: FontWeight.w600)),
                                  Text(
                                      '${next.recipeName} · ${fmt(mealKcal(next))} kcal',
                                      style: KText.body(12.5,
                                          color: KColors.ink2),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.38),
                  child: _list(p),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: KColors.ground,
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Adding',
                                style: KText.body(12, color: KColors.ink2)),
                            Text('${fmt(total)} kcal',
                                style: KText.display(22)),
                            Text(
                                '${fmt((s.targets.kcal - eaten.kcal - total).clamp(0, double.infinity))} kcal left today',
                                style: KText.body(12, color: KColors.ink2)),
                          ]),
                    ),
                    PrimaryButton(
                      _saving
                          ? 'Saving…'
                          : count == 0
                              ? 'Pick an item'
                              : 'Log $count item${count == 1 ? '' : 's'}',
                      expand: false,
                      height: 50,
                      onPressed: count == 0 || _saving ? null : _save,
                    ),
                  ]),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _list(ProgressState p) {
    final children = <Widget>[];

    // Pehle se aaj log kiye snacks (hata sakte ho)
    if (p.todaySnacks.isNotEmpty) {
      children.add(Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: MonoLabel('Logged today · ${p.todaySnacks.length}')));
      for (final x in p.todaySnacks) {
        children.add(_row(
          name: x['name']?.toString() ?? 'Snack',
          sub: '${fmt((x['calories'] as num?) ?? 0)} kcal',
          tint: KColors.surface2,
          trailing: IconButton(
            tooltip: 'Remove ${x['name'] ?? 'item'}',
            onPressed: () => _deleteLogged(x),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ));
      }
      children.add(const Divider(height: 18, color: KColors.line));
    }

    // Apne items (abhi save nahi hue)
    for (var i = 0; i < _custom.length; i++) {
      final c = _custom[i];
      children.add(_row(
        name: c.name,
        sub: '${fmt(c.kcal)} kcal · your item',
        tint: KColors.butter,
        trailing: IconButton(
          tooltip: 'Remove ${c.name}',
          onPressed: () => setState(() => _custom.removeAt(i)),
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
      ));
    }

    if (_searching) {
      children.add(const Padding(
          padding: EdgeInsets.all(18),
          child: Center(
              child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4)))));
    } else if (_searchError != null) {
      children.add(Padding(
          padding: const EdgeInsets.all(12),
          child: Text(_searchError!,
              style: KText.body(13, color: KColors.ink3))));
    } else if (_foods.isEmpty) {
      children.add(Padding(
          padding: const EdgeInsets.all(12),
          child: Text('No match. Try “egg” or “banana”, or add your own.',
              style: KText.body(13, color: KColors.ink3))));
    } else {
      for (var i = 0; i < _foods.length; i++) {
        final f = _foods[i];
        final id = f['id']?.toString() ?? '';
        final name = f['name']?.toString() ?? '';
        if (id.isEmpty) continue;
        final info = _info[id];
        final q = _qty[id] ?? 0;
        final loading = _loadingInfo.contains(id);
        children.add(_row(
          name: name,
          sub: info == null
              ? (f['category']?.toString() ?? 'Tap + to add')
              : info.complete
                  ? '${fmt(info.kcal)} kcal · ${info.servingName}'
                  : 'Nutrition missing',
          tint: _tints[i % _tints.length],
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Remove $name',
              onPressed: q == 0 ? null : () => _remove(id),
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
            SizedBox(
                width: 16,
                child: Text('$q',
                    textAlign: TextAlign.center,
                    style: KText.mono(13, color: KColors.ink, spacing: 0))),
            loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : IconButton(
                    tooltip: 'Add $name',
                    onPressed: () => _add(id, name),
                    icon: const Icon(Icons.add_circle_rounded,
                        color: KColors.action),
                  ),
          ]),
        ));
      }
    }

    children.add(Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _addOwn,
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text("Can't find it? Add your own"),
      ),
    ));

    return ListView(shrinkWrap: true, children: children);
  }

  Widget _row(
          {required String name,
          required String sub,
          required Color tint,
          required Widget trailing}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: tint, borderRadius: BorderRadius.circular(13)),
            child: Text(
                name.length >= 2 ? name.substring(0, 2) : name,
                style: KText.display(13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: KText.body(14.5, weight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(sub,
                      style: KText.mono(11, spacing: 0),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ]),
          ),
          trailing,
        ]),
      );
}

/// Apna item: naam aur kcal zaroori, macros optional (khali = 0)
class _CustomFoodDialog extends StatefulWidget {
  const _CustomFoodDialog();
  @override
  State<_CustomFoodDialog> createState() => _CustomFoodDialogState();
}

class _CustomFoodDialogState extends State<_CustomFoodDialog> {
  final _name = TextEditingController();
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _kcal, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) {
    final t = c.text.trim().replaceAll(',', '.');
    if (t.isEmpty) return 0;
    final v = double.tryParse(t);
    return v == null || v < 0 ? null : v;
  }

  void _submit() {
    final name = _name.text.trim();
    final kcal = _num(_kcal);
    final p = _num(_protein), c = _num(_carbs), f = _num(_fat);
    if (name.isEmpty) return setState(() => _error = 'Enter a name.');
    if (_kcal.text.trim().isEmpty || kcal == null) {
      return setState(() => _error = 'Enter the calories.');
    }
    if (p == null || c == null || f == null) {
      return setState(() => _error = 'Macros must be numbers.');
    }
    Navigator.of(context).pop(_Custom(name, kcal, p, c, f));
  }

  Widget _field(TextEditingController c, String label,
          {bool number = true, String? suffix}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          textCapitalization:
              number ? TextCapitalization.none : TextCapitalization.sentences,
          decoration: InputDecoration(
              labelText: label, suffixText: suffix, isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add your own'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _field(_name, 'Name', number: false),
          _field(_kcal, 'Calories', suffix: 'kcal'),
          Row(children: [
            Expanded(child: _field(_protein, 'Protein', suffix: 'g')),
            const SizedBox(width: 8),
            Expanded(child: _field(_carbs, 'Carbs', suffix: 'g')),
            const SizedBox(width: 8),
            Expanded(child: _field(_fat, 'Fat', suffix: 'g')),
          ]),
          if (_error != null)
            Align(
                alignment: Alignment.centerLeft,
                child: Text(_error!,
                    style: KText.body(12.5, color: KColors.peachInk))),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
