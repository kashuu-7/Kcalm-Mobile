import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/api_client.dart';
import '../../models/meal_plan.dart';
import '../../models/models.dart' show SceneType;
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'kitchen_scene.dart';
import 'recipe_player_screen.dart' show mmss;

/// Boss ke design wala cooking player, lekin steps backend ke recipe session se aate hain.
class BackendRecipePlayerScreen extends StatefulWidget {
  const BackendRecipePlayerScreen(
      {super.key,
      required this.state,
      required this.meal,
      required this.snapshot,
      this.logOnFinish = true});

  final AppState state;
  final MealPlanMeal meal;
  final Map<String, dynamic> snapshot;

  /// false = plan ke bahar ki recipe (My Kitchen se): khatam hone par plan mein log nahi hoti
  final bool logOnFinish;

  @override
  State<BackendRecipePlayerScreen> createState() =>
      _BackendRecipePlayerScreenState();
}

class _PlayerStep {
  _PlayerStep(
      {required this.title,
      required this.detail,
      required this.scene,
      required this.seconds});

  final String title;
  final String detail;
  final SceneType scene;
  final int? seconds; // null = is step ka timer nahi

  factory _PlayerStep.fromJson(Map<String, dynamic> s) {
    final instruction = (s['instruction'] ?? '').toString().trim();
    final phase = (s['phase'] ?? '').toString();
    final secs = (s['timer_seconds'] as num?)?.toInt() ??
        (s['duration_seconds'] as num?)?.toInt();

    // Chhoti pehli jumle title banti hai, baqi detail. Warna phase ka naam title.
    var title = _phaseTitle(phase);
    var detail = instruction;
    final parts = instruction.split(RegExp(r'(?<=[.!?])\s+'));
    final first = parts.first.trim();
    if (parts.length > 1 && first.length <= 42) {
      title = first.replaceAll(RegExp(r'[.!?]+$'), '');
      detail = instruction.substring(first.length).trim();
    }

    return _PlayerStep(
      title: title,
      detail: detail,
      scene: _scene(
          phase, '${s['animation_key'] ?? ''} ${s['cue_action'] ?? ''} $instruction'),
      seconds: (secs != null && secs > 0) ? secs : null,
    );
  }

  static String _phaseTitle(String phase) {
    switch (phase) {
      case 'prep':
        return 'Prep';
      case 'cook':
        return 'Cook';
      case 'rest':
        return 'Rest';
      case 'assemble':
        return 'Assemble';
      case 'serve':
        return 'Serve';
      default:
        return 'Step';
    }
  }

  static SceneType _scene(String phase, String text) {
    final t = text.toLowerCase();
    if (phase == 'serve' || phase == 'assemble') return SceneType.plate;
    if (RegExp(r'mix|stir|whisk|combine|blend|fold|toss').hasMatch(t)) {
      return SceneType.mix;
    }
    if (RegExp(r'season|salt|pepper|spice|sprinkle').hasMatch(t)) {
      return SceneType.season;
    }
    if (phase == 'prep') return SceneType.chop;
    return SceneType.cook;
  }
}

class _BackendRecipePlayerScreenState extends State<BackendRecipePlayerScreen>
    with SingleTickerProviderStateMixin {
  static const _palette = [Color(0xFFCDE8B8), Color(0xFFFFE7A3), Color(0xFFE9D6B8)];

  late final List<_PlayerStep> _steps = _parseSteps(widget.snapshot);
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  final FlutterTts _tts = FlutterTts();
  Timer? _timer;

  int _step = 0;
  int _remaining = 0;
  bool _playing = true;
  bool _voice = false;
  bool _busy = false;
  final Set<int> _done = {};
  final Set<int> _synced = {}; // backend ko bataye ja chuke steps
  Future<void> _chain = Future.value();

  String get _sessionId => widget.snapshot['session_id']?.toString() ?? '';
  _PlayerStep get _current => _steps[_step];
  bool get _isLast => _step == _steps.length - 1;

  static List<_PlayerStep> _parseSteps(Map<String, dynamic> snapshot) {
    final raw = snapshot['steps'];
    final list = <Map<String, dynamic>>[
      if (raw is List)
        for (final s in raw)
          if (s is Map) Map<String, dynamic>.from(s),
    ];
    list.sort((a, b) => ((a['step_index'] as num?) ?? 0)
        .compareTo((b['step_index'] as num?) ?? 0));
    return [for (final s in list) _PlayerStep.fromJson(s)];
  }

  @override
  void initState() {
    super.initState();
    if (_steps.isEmpty) return;
    final raw = widget.snapshot['steps'];
    if (raw is List) {
      final sorted = [
        for (final s in raw)
          if (s is Map) Map<String, dynamic>.from(s),
      ]..sort((a, b) => ((a['step_index'] as num?) ?? 0)
          .compareTo((b['step_index'] as num?) ?? 0));
      for (var i = 0; i < sorted.length; i++) {
        if (sorted[i]['completed'] == true) {
          _done.add(i);
          _synced.add(i);
        }
      }
    }
    final start = (widget.snapshot['current_step_index'] as num?)?.toInt() ?? 0;
    _step = start.clamp(0, _steps.length - 1).toInt();
    _remaining = _current.seconds ?? 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _loop.dispose();
    _tts.stop();
    super.dispose();
  }

  void _tick() {
    if (!mounted || !_playing || _current.seconds == null) return;
    setState(() {
      _remaining--;
      if (_remaining <= 0) {
        _complete(_step);
        if (!_isLast) {
          _go(_step + 1, auto: true);
        } else {
          _remaining = 0;
          _playing = false;
        }
      }
    });
  }

  // Backend ko calls ek ke baad ek jati hain, errors par app nahi rukti
  void _queue(Future<void> Function() job) {
    _chain = _chain.then((_) => job()).catchError((Object _) {});
  }

  void _complete(int index) {
    _done.add(index);
    if (_sessionId.isEmpty || !_synced.add(index)) return;
    _queue(() async {
      await widget.state.completeBackendRecipeStep(_sessionId, index);
    });
  }

  void _go(int i, {bool auto = false}) {
    final n = i.clamp(0, _steps.length - 1).toInt();
    if (!auto && n > _step) {
      for (var j = _step; j < n; j++) {
        _complete(j);
      }
    }
    _step = n;
    _remaining = _steps[n].seconds ?? 0;
    _playing = true;
    if (_sessionId.isNotEmpty) {
      _queue(() async {
        await widget.state.updateBackendRecipeProgress(_sessionId, n);
      });
    }
    _speak();
  }

  Future<void> _speak() async {
    if (!_voice) return;
    try {
      await _tts.stop();
      await _tts.speak('${_current.title}. ${_current.detail}');
    } catch (_) {/* Voice sirf suhulat hai, platform error ignore */}
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      for (var i = 0; i < _steps.length; i++) {
        _complete(i);
      }
      await _chain;
      await widget.state.completeBackendRecipe(_sessionId);
      if (!widget.logOnFinish) {
        if (!mounted) return;
        showToast(context, 'Nice! You cooked ${widget.meal.recipeName}.');
        Navigator.of(context).pop();
        return;
      }
      if (!widget.state.backendLoggedMealIds.contains(widget.meal.id)) {
        await widget.state.toggleBackendMealLogged(widget.meal);
      }
      if (!mounted) return;
      showToast(
          context,
          widget.state.mealActionError == null
              ? 'Nice! ${widget.meal.recipeName} is logged.'
              : 'Cooking finished. Tap the tick on your plan to log the meal.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context,
          'Could not finish: ${error is ApiException ? error.message : error}');
    }
  }

  String _amount(Map ingredient) {
    final qty = ingredient['display_quantity']?.toString();
    final unit = ingredient['display_unit']?.toString();
    if (qty != null && qty.isNotEmpty) {
      return unit == null || unit.isEmpty ? qty : '$qty $unit';
    }
    final grams = ingredient['quantity_grams'];
    return grams is num ? '${grams.round()} g' : '';
  }

  void _showAllSteps() {
    final ingredients = widget.snapshot['ingredients'] is List
        ? widget.snapshot['ingredients'] as List
        : const [];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KColors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .78,
        minChildSize: .4,
        maxChildSize: .94,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            Text(widget.meal.recipeName, style: KText.display(21)),
            const SizedBox(height: 16),
            const MonoLabel('Ingredients'),
            const SizedBox(height: 4),
            for (final value in ingredients)
              if (value is Map)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: KColors.line))),
                  child: Row(children: [
                    Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: KColors.green)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(value['food_name']?.toString() ?? '',
                            style: KText.body(14.5))),
                    Text(_amount(value),
                        style: KText.mono(13,
                            color: const Color(0xFF33403A), spacing: 0)),
                  ]),
                ),
            const SizedBox(height: 22),
            MonoLabel('Steps · ${_done.length}/${_steps.length}'),
            const SizedBox(height: 8),
            for (var i = 0; i < _steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: i == _step ? KColors.greenSoft : KColors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                          color: i == _step ? KColors.green : KColors.line,
                          width: 1.5)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      setState(() => _go(i));
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _done.contains(i)
                                      ? KColors.green
                                      : KColors.white,
                                  border: Border.all(
                                      color: _done.contains(i) || i == _step
                                          ? KColors.green
                                          : KColors.line2,
                                      width: 1.5)),
                              child: _done.contains(i)
                                  ? const Icon(Icons.check_rounded,
                                      size: 18, color: KColors.white)
                                  : Text('${i + 1}',
                                      style: KText.mono(12,
                                          color: KColors.action, spacing: 0)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(_steps[i].title,
                                      style: KText.body(15,
                                          weight: FontWeight.w600)),
                                  if (_steps[i].detail.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(_steps[i].detail,
                                        style: KText.body(13,
                                            color: KColors.ink2)),
                                  ],
                                ])),
                            if (_steps[i].seconds != null)
                              Pill(mmss(_steps[i].seconds!),
                                  icon: Icons.schedule_rounded),
                          ]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_steps.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const BackCircle(),
              const SizedBox(height: 24),
              Text('No cooking steps yet', style: KText.display(24)),
              const SizedBox(height: 8),
              Text('This recipe does not have step-by-step instructions.',
                  style: KText.body(15, color: KColors.ink2)),
            ]),
          ),
        ),
      );
    }

    final timed = _current.seconds != null;
    final total = _steps.fold<int>(0, (a, s) => a + (s.seconds ?? 0));
    final elapsed = _steps.take(_step).fold<int>(0, (a, s) => a + (s.seconds ?? 0)) +
        (timed ? _current.seconds! - _remaining : 0);
    final stepFrac = timed ? 1 - _remaining / _current.seconds! : 1.0;

    return Scaffold(
      backgroundColor: const Color(0xFFFBF6EF),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: Semantics(
                label:
                    'Animated step: ${_current.title}. Tap to go to the next step.',
                button: true,
                child: GestureDetector(
                  onTap: _isLast ? null : () => setState(() => _go(_step + 1)),
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -200 && !_isLast) setState(() => _go(_step + 1));
                    if (v > 200) setState(() => _go(_step - 1));
                  },
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (_, __) => CustomPaint(
                        painter: KitchenScenePainter(
                            scene: _current.scene,
                            t: _loop.value,
                            playing: _playing,
                            palette: _palette)),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  const BackCircle(close: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                        children: List.generate(
                            _steps.length,
                            (i) => Expanded(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    margin: EdgeInsets.only(
                                        right: i < _steps.length - 1 ? 5 : 0),
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: _done.contains(i)
                                          ? KColors.green
                                          : i == _step
                                              ? KColors.fat
                                              : const Color(0xD9FFFFFF),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ))),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    toggled: _voice,
                    label: 'Voice guidance',
                    child: FilledButton.icon(
                      onPressed: () {
                        setState(() => _voice = !_voice);
                        if (_voice) {
                          _speak();
                        } else {
                          _tts.stop();
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            _voice ? KColors.action : const Color(0xEBFFFFFF),
                        foregroundColor: _voice ? KColors.white : KColors.ink,
                        minimumSize: const Size(0, 44),
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(
                          _voice
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          size: 18),
                      label: const Text('Voice'),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
              22, 22, 22, 18 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: KColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [
              BoxShadow(
                  color: Color(0x331D2A22),
                  blurRadius: 40,
                  offset: Offset(0, -20),
                  spreadRadius: -30)
            ],
          ),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(
                      child: MonoLabel(
                          'Step ${_step + 1} of ${_steps.length} · ${widget.meal.recipeName}')),
                  TextButton(
                      onPressed: _showAllSteps,
                      child: Text('All steps',
                          style: KText.body(13,
                              color: KColors.action,
                              weight: FontWeight.w500))),
                ]),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                          position: Tween(
                                  begin: const Offset(0, .15), end: Offset.zero)
                              .animate(a),
                          child: c)),
                  child: ConstrainedBox(
                    key: ValueKey(_step),
                    constraints: const BoxConstraints(maxHeight: 190),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_current.title, style: KText.display(27)),
                          if (_current.detail.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(_current.detail,
                                style: KText.body(15.5,
                                    color: const Color(0xFF33403A))),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                      color: KColors.peach,
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    RingProgress(
                        value: stepFrac,
                        size: 50,
                        stroke: 6,
                        color: KColors.fat,
                        track: KColors.white),
                    const SizedBox(width: 14),
                    Expanded(
                      child: timed
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Text(mmss(_remaining),
                                      style: KText.mono(22,
                                          color: KColors.ink, spacing: 0)),
                                  Text(
                                      _playing
                                          ? 'Timer running · ${mmss(elapsed)} of ${mmss(total)}'
                                          : (_isLast && _remaining == 0
                                              ? 'All steps done'
                                              : 'Paused'),
                                      style: KText.body(12,
                                          color: const Color(0xFF6E3A1E))),
                                ])
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Text('No timer',
                                      style: KText.display(18)),
                                  Text('Take your time, then go to the next step.',
                                      style: KText.body(12,
                                          color: const Color(0xFF6E3A1E))),
                                ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  RoundIconButton(Icons.skip_previous_rounded,
                      tooltip: 'Previous step',
                      size: 56,
                      onTap: _step == 0 ? null : () => setState(() => _go(_step - 1))),
                  Semantics(
                    button: true,
                    label: _playing ? 'Pause' : 'Play',
                    child: GestureDetector(
                      onTap: () => setState(() => _playing = !_playing),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 80,
                        height: 80,
                        decoration: const BoxDecoration(
                            color: KColors.action,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                  color: Color(0x992E6B3E),
                                  blurRadius: 30,
                                  offset: Offset(0, 14),
                                  spreadRadius: -12)
                            ]),
                        child: Icon(
                            _playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: KColors.white,
                            size: 36),
                      ),
                    ),
                  ),
                  RoundIconButton(Icons.skip_next_rounded,
                      tooltip: 'Next step',
                      size: 56,
                      onTap: _isLast ? null : () => setState(() => _go(_step + 1))),
                ]),
                const SizedBox(height: 14),
                if (_isLast)
                  PrimaryButton(_busy ? 'Finishing…' : 'Finish & log meal',
                      icon: Icons.check_rounded,
                      height: 50,
                      onPressed: _busy ? null : _finish)
                else
                  Center(
                      child: Text(
                          'Hands busy? Tap the scene or swipe for the next step.',
                          style: KText.body(12.5, color: KColors.ink3))),
              ]),
        ),
      ]),
    );
  }
}