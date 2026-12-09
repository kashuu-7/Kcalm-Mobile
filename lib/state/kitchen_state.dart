import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../services/grocery_service.dart';
import '../services/kitchen_service.dart';
import '../services/meal_plan_service.dart';

// ---------------------------------------------------------------------------
// My Kitchen tab ka state: kitchen inventory, shopping list (backend grocery
// list) aur "Cook from my kitchen" recipes.
//
// Qaide (backend handoff doc):
// - Untick = PATCH available=false, delete nahi.
// - Writes ek ek karke (serial). Fail ya jawab gum ho to apne aap dobara
//   NAHI bhejte, sirf GET se dobara parh lete hain.
// - Account badle to purane account ka jawab naye account par nahi lagta (_epoch).
// ---------------------------------------------------------------------------

enum LoadStatus { loading, ready, error }

class KitchenChip {
  const KitchenChip({required this.key, required this.label, required this.group, required this.custom});

  /// "food:<food_id>" catalog ki cheez, "item:<item_id>" user ki apni cheez
  final String key;
  final String label;
  final String group; // Kitchen category
  final bool custom; // catalog se nahi judi: recipes mein nahi ginti
}

class GroceryEntry {
  const GroceryEntry({
    required this.id,
    required this.name,
    required this.qty,
    required this.category,
    required this.checked,
  });

  final String id;
  final String name;
  final String qty;
  final String category;
  final bool checked;

  GroceryEntry copyWith({bool? checked}) =>
      GroceryEntry(id: id, name: name, qty: qty, category: category, checked: checked ?? this.checked);

  factory GroceryEntry.fromJson(Map<String, dynamic> j) {
    final q = j['quantity'];
    final qty = q is num ? (q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')) : '';
    return GroceryEntry(
      id: j['id'].toString(),
      name: (j['food_name'] ?? '').toString(),
      qty: '$qty ${(j['unit'] ?? '').toString()}'.trim(),
      category: (j['category'] ?? 'other').toString(),
      checked: j['checked'] == true,
    );
  }
}

/// Aaj ke plan ka wo slot jahan recipe lag sakti hai (confirm se pehle).
class TodaySlot {
  const TodaySlot({required this.planId, required this.itemId, required this.slotLabel, required this.currentName});
  final String planId;
  final String itemId;
  final String slotLabel;
  final String? currentName;
}

class TodaySlotResult {
  const TodaySlotResult.ok(TodaySlot this.slot) : message = null;
  const TodaySlotResult.blocked(String this.message) : slot = null;
  final TodaySlot? slot;
  final String? message;
}

class KitchenTimeOption {
  const KitchenTimeOption(this.label, this.minutes);
  final String label;
  final int minutes;
}

class KitchenMeal {
  const KitchenMeal(this.id, this.label);
  final String id;
  final String label;
}

/// Panel ke time options: label -> backend ka max minutes ("45m+" = backend ki had 240)
const kitchenTimeOptions = <KitchenTimeOption>[
  KitchenTimeOption('10m', 10),
  KitchenTimeOption('20m', 20),
  KitchenTimeOption('30m', 30),
  KitchenTimeOption('45m+', 240),
];

/// Pre-workout jaan boojh kar nahi: backend ka kitchen preview usay support nahi karta
const kitchenMeals = <KitchenMeal>[
  KitchenMeal('breakfast', 'Breakfast'),
  KitchenMeal('lunch', 'Lunch'),
  KitchenMeal('snack', 'Snack'),
  KitchenMeal('dinner', 'Dinner'),
];

class _Query {
  const _Query(this.meal, this.minutes, this.missing);
  final String meal;
  final int minutes;
  final int missing;
}

class _Qty {
  const _Qty(this.quantity, this.unit);
  final double quantity;
  final String unit;
}

String mealLabel(String mealType) {
  for (final m in kitchenMeals) {
    if (m.id == mealType) return m.label;
  }
  final t = mealType.replaceAll('_', ' ');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

class KitchenState extends ChangeNotifier {
  KitchenState(ApiClient api)
      : _kitchen = KitchenService(api),
        _grocery = GroceryService(api),
        _plans = MealPlanService(api);

  final KitchenService _kitchen;
  final GroceryService _grocery;
  final MealPlanService _plans;

  bool get backendKitchen => ApiConfig.kitchenApi;

  int _epoch = 0;
  String? _owner;
  bool _disposed = false;

  /// Login wala user badla (ya logout): sab saaf.
  void setAccount(String? userId) {
    if (userId == _owner) return;
    _owner = userId;
    _epoch++;
    _resetAll();
    _notify();
  }

  void _resetAll() {
    status = LoadStatus.loading;
    foods = const [];
    items = const [];
    pending.clear();
    stale = false;
    notice = null;
    _loading = null;
    _writes = Future<void>.value();

    groceryStatus = LoadStatus.loading;
    listId = null;
    grocery = const [];
    buying.clear();
    unknown.clear();
    _groceryLoading = null;

    recipes = const [];
    recipeTotal = 0;
    recipeNotes = const [];
    hasResults = false;
    recipeMessage = null;
    recipesLoading = false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool Function() _mine() {
    final e = _epoch;
    return () => e == _epoch;
  }

  /* ======================= Kitchen inventory ======================= */

  LoadStatus status = LoadStatus.loading;
  List<Food> foods = const [];
  List<KitchenItem> items = const [];
  final Set<String> pending = {};
  bool stale = false; // pichli refresh fail: purana (isi account ka) data dikh raha hai
  String? notice;
  Future<void>? _loading;
  Future<void> _writes = Future<void>.value();

  /// Tab khulne par: pehli baar poora load, warna kitchen taaza.
  void ensureLoaded() {
    if (_groceryLoading == null && groceryStatus != LoadStatus.ready) loadGrocery();
    if (!backendKitchen) return;
    if (status == LoadStatus.ready) {
      refreshKitchen();
    } else if (_loading == null) {
      load();
    }
  }

  Future<void> load() {
    final existing = _loading;
    if (existing != null) return existing;
    final alive = _mine();
    final hadData = status == LoadStatus.ready;
    if (!hadData) {
      status = LoadStatus.loading;
      _notify();
    }
    final f = () async {
      try {
        final results = await Future.wait([_kitchen.foods(), _kitchen.items()]);
        if (!alive()) return;
        foods = results[0] as List<Food>;
        items = results[1] as List<KitchenItem>;
        status = LoadStatus.ready;
        stale = false;
      } catch (e) {
        if (!alive()) return;
        notice = kitchenErrorMessage(e);
        // 503 ka matlab "kitchen khali" nahi: purana data rakho, warning dikhao
        if (hadData) {
          stale = true;
        } else {
          status = LoadStatus.error;
        }
      } finally {
        if (alive()) {
          _loading = null;
          _notify();
        }
      }
    }();
    _loading = f;
    return f;
  }

  /// Sirf kitchen items dobara (transfer ke baad bhi).
  Future<void> refreshKitchen() async {
    if (!backendKitchen) return;
    if (status != LoadStatus.ready) return load();
    final alive = _mine();
    try {
      final fresh = await _kitchen.items();
      if (!alive()) return;
      items = fresh;
      stale = false;
    } catch (e) {
      if (!alive()) return;
      stale = true;
      notice = kitchenErrorMessage(e);
    }
    _notify();
  }

  void retry() {
    notice = null;
    if (status == LoadStatus.ready) {
      refreshKitchen();
    } else {
      load();
    }
    _notify();
  }

  void dismissNotice() {
    notice = null;
    _notify();
  }

  static String _norm(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  KitchenItem? _itemFor(String key) {
    if (key.startsWith('food:')) {
      final foodId = key.substring(5);
      for (final i in items) {
        if (i.foodId == foodId) return i;
      }
      return null;
    }
    final id = key.substring(5);
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  void _upsert(KitchenItem item) {
    items = [...items.where((i) => i.id != item.id), item];
  }

  Future<T> _enqueue<T>(Future<T> Function() fn) {
    final run = _writes.then((_) => fn());
    _writes = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  List<KitchenChip> get chips {
    final out = <KitchenChip>[];
    final seen = <String>{};
    for (final f in foods) {
      seen.add(f.id);
      out.add(KitchenChip(key: 'food:${f.id}', label: f.name, group: kitchenCategoryForFood(f.category), custom: false));
    }
    for (final i in items) {
      final fid = i.foodId;
      if (fid != null && seen.contains(fid)) continue;
      out.add(KitchenChip(
        key: fid != null ? 'food:$fid' : 'item:${i.id}',
        label: i.name,
        group: kitchenCategories.contains(i.category) ? i.category : 'other',
        custom: fid == null,
      ));
    }
    out.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return out;
  }

  Set<String> get ticked => {
        for (final i in items)
          if (i.available) i.foodId != null ? 'food:${i.foodId}' : 'item:${i.id}',
      };

  int get availableCount => items.where((i) => i.available).length;
  int get linkedAvailable => items.where((i) => i.available && i.foodId != null).length;

  /// Ek chip available / unavailable. true = ho gaya.
  Future<bool> _apply(String key, bool on) async {
    if (pending.contains(key) || stale) return false;
    final alive = _mine();
    final before = _itemFor(key);
    if (before != null && before.available == on) return true;
    if (before == null && !on) return true;
    if (before == null && !key.startsWith('food:')) return false;

    pending.add(key);
    if (before != null) _upsert(before.copyWith(available: on)); // pehle screen badlo
    _notify();

    try {
      await _enqueue(() async {
        if (!alive()) return;
        if (before != null) {
          final saved = await _kitchen.setAvailable(before.id, on);
          if (alive()) _upsert(saved);
          return;
        }
        // Nayi catalog cheez. Pehle se thi aur untick thi to 200 + available=false aata hai.
        var saved = await _kitchen.addCatalog(key.substring(5));
        if (alive() && !saved.available) saved = await _kitchen.setAvailable(saved.id, true);
        if (alive()) _upsert(saved);
      });
      return true;
    } catch (e) {
      if (!alive()) return false;
      if (before != null) _upsert(before);
      notice = kitchenErrorMessage(e);
      final notFound = e is ApiException && e.status == 404;
      if (isAmbiguousError(e) || notFound) unawaited(refreshKitchen()); // sirf parhna
      return false;
    } finally {
      if (alive()) {
        pending.remove(key);
        _notify();
      }
    }
  }

  void toggle(String key) {
    final item = _itemFor(key);
    _apply(key, !(item?.available ?? false));
  }

  /// "All" / "None" ek group ke liye. Bulk endpoint nahi, ek ek karke.
  Future<void> setMany(List<String> keys, bool on) async {
    final alive = _mine();
    var failed = 0;
    for (final key in keys) {
      if (!alive()) return;
      final ok = await _apply(key, on);
      if (!ok && _itemFor(key)?.available != on) failed++;
    }
    if (alive() && failed > 0) {
      notice = "$failed ingredient${failed == 1 ? '' : 's'} couldn't be updated. Please try again.";
      _notify();
    }
  }

  /// "Clear all" = sab untick (delete nahi; purchases aur custom cheezein rehti hain).
  Future<void> clearAll() => setMany(
        items.where((i) => i.available).map((i) => i.foodId != null ? 'food:${i.foodId}' : 'item:${i.id}').toList(),
        false,
      );

  /// Nayi cheez. Catalog mein bilkul yahi naam ho to wahi tick hoti hai (recipes match
  /// ho sakein), warna apni custom cheez. Wapas: error message ya null.
  Future<String?> addCustom(String name, String category) async {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    if (stale) return 'Refresh your kitchen before adding ingredients.';

    for (final f in foods) {
      if (_norm(f.name) == _norm(clean)) {
        final ok = await _apply('food:${f.id}', true);
        return ok ? null : notice;
      }
    }

    final alive = _mine();
    final key = 'new:${_norm(clean)}';
    if (pending.contains(key)) return null;
    pending.add(key);
    _notify();
    try {
      await _enqueue(() async {
        if (!alive()) return;
        var saved = await _kitchen.addCustom(clean, category);
        // Pehle se thi magar untick thi: dobara tick
        if (alive() && !saved.available) saved = await _kitchen.setAvailable(saved.id, true);
        if (alive()) _upsert(saved);
      });
      return null;
    } catch (e) {
      if (!alive()) return null;
      if (isAmbiguousError(e)) unawaited(refreshKitchen());
      return kitchenErrorMessage(e);
    } finally {
      if (alive()) {
        pending.remove(key);
        _notify();
      }
    }
  }

  /// Shopping list mein naya item: catalog ke bilkul same naam par uski category.
  String? catalogCategoryFor(String name) {
    for (final f in foods) {
      if (_norm(f.name) == _norm(name)) return kitchenCategoryForFood(f.category);
    }
    return null;
  }

  /* ======================= Shopping list ======================= */

  LoadStatus groceryStatus = LoadStatus.loading;
  String? listId;
  List<GroceryEntry> grocery = const [];
  final Set<String> buying = {}; // transfer chal raha hai
  final Set<String> unknown = {}; // jawab gum: list dobara parhne tak tap band
  Future<void>? _groceryLoading;

  int get groceryRemaining => grocery.where((g) => !g.checked).length;

  void _applyList(Map<String, dynamic> list) {
    listId = list['grocery_list_id']?.toString();
    grocery = (list['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => GroceryEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    unknown.clear(); // server ki taaza list: ab kuch "pata nahi" nahi
    groceryStatus = LoadStatus.ready;
  }

  Future<void> loadGrocery() {
    final existing = _groceryLoading;
    if (existing != null) return existing;
    final alive = _mine();
    if (groceryStatus != LoadStatus.ready) {
      groceryStatus = LoadStatus.loading;
      _notify();
    }
    final f = () async {
      try {
        final list = await _grocery.loadActive();
        if (!alive()) return;
        if (list == null) {
          listId = null;
          grocery = const [];
          groceryStatus = LoadStatus.ready;
        } else {
          _applyList(list);
        }
      } catch (_) {
        if (!alive()) return;
        if (groceryStatus != LoadStatus.ready) groceryStatus = LoadStatus.error;
      } finally {
        if (alive()) {
          _groceryLoading = null;
          _notify();
        }
      }
    }();
    _groceryLoading = f;
    return f;
  }

  /// Item tap. Wapas: user ke liye message ya null.
  /// Backend kitchen on: "bought" = kitchen-transfer PUT (legacy PATCH nahi).
  Future<String?> toggleGrocery(String id) async {
    final lid = listId;
    final idx = grocery.indexWhere((g) => g.id == id);
    if (lid == null || idx < 0) return null;
    if (buying.contains(id) || unknown.contains(id)) return null;
    final item = grocery[idx];
    final alive = _mine();

    if (!backendKitchen || item.checked) {
      // Purana tareeqa / untick: sirf list (kitchen aur purchase history waisi rehti hai)
      final next = !item.checked;
      buying.add(id);
      grocery = [for (final g in grocery) g.id == id ? g.copyWith(checked: next) : g];
      _notify();
      try {
        final list = await _grocery.update(lid, id, {'checked': next});
        if (alive()) _applyList(list);
        return null;
      } catch (e) {
        if (!alive()) return null;
        grocery = [for (final g in grocery) g.id == id ? g.copyWith(checked: item.checked) : g];
        return e is ApiException ? e.message : 'Could not update this item.';
      } finally {
        if (alive()) {
          buying.remove(id);
          _notify();
        }
      }
    }

    // Bought -> kitchen-transfer
    buying.add(id);
    grocery = [for (final g in grocery) g.id == id ? g.copyWith(checked: true) : g];
    _notify();

    String? message;
    var wasUnknown = false;
    try {
      await _kitchen.transferToKitchen(lid, id);
    } catch (e) {
      if (!alive()) return null;
      message = kitchenErrorMessage(e);
      if (isAmbiguousError(e)) {
        wasUnknown = true;
        unknown.add(id);
        message = 'We couldn\'t confirm whether "${item.name}" was saved. Checking your list…';
      } else {
        grocery = [for (final g in grocery) g.id == id ? g.copyWith(checked: false) : g];
      }
    } finally {
      if (alive()) {
        buying.remove(id);
        _notify();
      }
    }
    if (!alive()) return null;

    // Kamyabi ho ya na ho: server se list aur kitchen dobara parho (sirf GET)
    try {
      final fresh = await _grocery.load(lid);
      if (!alive()) return null;
      _applyList(fresh);
      if (wasUnknown) {
        final saved = grocery.where((g) => g.id == id).any((g) => g.checked);
        message = saved ? null : '"${item.name}" wasn\'t saved. Tap it again to retry.';
      }
    } catch (_) {
      if (wasUnknown) message = 'We couldn\'t confirm whether "${item.name}" was saved. Pull down to refresh before trying again.';
    }
    unawaited(refreshKitchen());
    _notify();
    return message;
  }

  /// "2 kg", "3" -> quantity + unit. Samajh na aaye to 1 aur poora text unit.
  static _Qty _parseQty(String text) {
    final m = RegExp(r'^(\d+(?:\.\d+)?)\s*(.*)$').firstMatch(text.trim());
    if (m != null) {
      final q = double.tryParse(m.group(1)!) ?? 0;
      if (q > 0) {
        final u = m.group(2)!.trim();
        return _Qty(q, u.isEmpty ? 'item' : u);
      }
    }
    final t = text.trim();
    return _Qty(1, t.isEmpty ? 'item' : t);
  }

  Future<String?> addGroceryItem(String name, String qty, String category) async {
    final lid = listId;
    if (lid == null) return 'Your shopping list is not ready yet.';
    final alive = _mine();
    final q = _parseQty(qty);
    try {
      final list = await _grocery.add(lid, {
        'name': name.trim(),
        'quantity': q.quantity,
        'unit': q.unit,
        'category': category,
      });
      if (alive()) {
        _applyList(list);
        _notify();
      }
      return null;
    } catch (e) {
      return e is ApiException ? e.message : 'Could not add this item.';
    }
  }

  /* ======================= Cook from my kitchen ======================= */

  String meal = 'lunch';
  int timeIndex = 2; // 30m
  bool extras = false; // false = only what I have, true = up to 2 extras

  List<KitchenRecipe> recipes = const [];
  int recipeTotal = 0;
  List<String> recipeNotes = const [];
  bool hasResults = false;
  bool recipesLoading = false;
  String? recipeMessage;
  String resultsMeal = 'lunch';
  _Query? _lastQuery;
  int _runId = 0;

  void setMeal(String v) {
    meal = v;
    _notify();
  }

  void setTimeIndex(int v) {
    timeIndex = v;
    _notify();
  }

  void setExtras(bool v) {
    extras = v;
    _notify();
  }

  bool get canShowMore => hasResults && recipes.length < recipeTotal;

  Future<void> findRecipes({bool more = false}) async {
    if (recipesLoading) return;
    if (!more && !extras && linkedAvailable == 0) {
      recipeMessage = availableCount > 0
          ? "Your own added items can't be matched to recipes. Tick ingredients from the lists."
          : 'Tick a few ingredients first.';
      _notify();
      return;
    }
    final q = more && _lastQuery != null
        ? _lastQuery!
        : _Query(meal, kitchenTimeOptions[timeIndex].minutes, extras ? 2 : 0);
    final mine = ++_runId;
    final alive = _mine();
    recipesLoading = true;
    recipeMessage = null;
    _notify();
    try {
      final r = await _kitchen.preview(
        mealType: q.meal,
        maxMinutes: q.minutes,
        maxMissing: q.missing,
        offset: more ? recipes.length : 0,
      );
      if (mine != _runId || !alive()) return;
      recipes = more ? [...recipes, ...r.items] : r.items;
      recipeTotal = r.total;
      recipeNotes = r.notes;
      resultsMeal = q.meal;
      hasResults = true;
      _lastQuery = q;
    } catch (e) {
      if (mine != _runId || !alive()) return;
      recipeMessage = kitchenErrorMessage(e);
    } finally {
      if (mine == _runId && alive()) {
        recipesLoading = false;
        _notify();
      }
    }
  }

  Future<Map<String, dynamic>> recipeDetail(String recipeId) => _kitchen.recipeDetail(recipeId);

  Future<Map<String, dynamic>> startCooking(String recipeId) => _kitchen.startCooking(recipeId);

  /* ======================= Add to today's plan ======================= */

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Confirm se pehle: kya aaj ke plan mein is meal ki jagah ye recipe lag sakti hai?
  Future<TodaySlotResult> checkTodaySlot(String recipeId, String mealType) async {
    final alive = _mine();
    final label = mealLabel(mealType).toLowerCase();
    try {
      final plan = await _plans.loadForDate(_today) ?? await _plans.createForDate(_today);
      final logged = await _plans.loadLoggedItemIds(plan.mealPlanId);
      if (!alive()) return const TodaySlotResult.blocked('Your account changed. Please try again.');

      for (final m in plan.meals) {
        if (m.recipeId == recipeId) {
          return TodaySlotResult.blocked("This recipe is already in today's ${mealLabel(m.mealType).toLowerCase()}.");
        }
      }
      final ofType = [...plan.meals.where((m) => m.mealType == mealType)]..sort((a, b) => a.position.compareTo(b.position));
      if (ofType.isEmpty) return TodaySlotResult.blocked("Today's plan has no $label.");
      for (final m in ofType) {
        if (!logged.contains(m.id)) {
          return TodaySlotResult.ok(TodaySlot(
            planId: plan.mealPlanId,
            itemId: m.id,
            slotLabel: mealLabel(mealType),
            currentName: m.recipeName,
          ));
        }
      }
      return TodaySlotResult.blocked("You've already logged today's $label, so it can't be replaced.");
    } catch (e) {
      return TodaySlotResult.blocked(
          e is ApiException && e.isNetwork ? e.message : "Couldn't load today's plan. Please try again.");
    }
  }

  /// Aaj ke us meal ki jagah ye recipe (backend swap + recipe_id). Wapas: error message ya null.
  Future<String?> replaceTodayMeal(TodaySlot slot, String recipeId) async {
    try {
      await _plans.swapMeal(slot.planId, slot.itemId, recipeId);
      return null;
    } catch (e) {
      final code = e is ApiException ? e.code : null;
      switch (code) {
        case 'NO_SWAP_CANDIDATE':
          return "This recipe doesn't fit today's plan for that meal (diet, time or nutrition rules).";
        case 'MEAL_PLAN_ITEM_ALREADY_LOGGED':
          return "That meal is already logged, so it can't be replaced.";
        case 'MEAL_PLAN_ARCHIVED':
        case 'MEAL_PLAN_ITEM_NOT_FOUND':
          return "Today's plan changed. Please try again.";
        case 'MEAL_PLAN_INPUTS_CHANGED':
        case 'MEAL_SOLVER_TIME_LIMIT_EXCEEDED':
          return 'Your plan is busy updating. Try again in a moment.';
      }
      if (e is ApiException && e.isNetwork) {
        return "Couldn't reach the server. Check today's plan before trying again.";
      }
      return "Couldn't add this recipe to your plan. Please try again.";
    }
  }
}
