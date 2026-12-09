import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';

import '../../data/sample_data.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'kitchen_scene.dart';

String mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

class RecipePlayerScreen extends StatefulWidget {
  const RecipePlayerScreen({super.key, required this.mealId});
  final String mealId;
  @override
  State<RecipePlayerScreen> createState() => _RecipePlayerScreenState();
}

class _RecipePlayerScreenState extends State<RecipePlayerScreen> with SingleTickerProviderStateMixin {
  late final Meal meal = meals[widget.mealId]!;
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  final FlutterTts _tts = FlutterTts();
  Timer? _timer;
  int _step = 0;
  late int _remaining = meal.steps.first.seconds;
  bool _playing = true;
  bool _voice = false;
  final Set<int> _done = {};

  RecipeStep get _current => meal.steps[_step];
  bool get _isLast => _step == meal.steps.length - 1;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _loop.dispose();
    _tts.stop();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_playing) return;
      setState(() {
        _remaining--;
        if (_remaining <= 0) {
          _done.add(_step);
          if (!_isLast) {
            _go(_step + 1, auto: true);
          } else {
            _remaining = 0;
            _playing = false;
          }
        }
      });
    });
  }

  void _go(int i, {bool auto = false}) {
    final n = i.clamp(0, meal.steps.length - 1).toInt();
    if (!auto && n > _step) {
      for (var j = _step; j < n; j++) {
        _done.add(j);
      }
    }
    _step = n;
    _remaining = meal.steps[n].seconds;
    _playing = true;
    _speak();
  }

  Future<void> _speak() async {
    if (!_voice) return;
    try {
      await _tts.stop();
      await _tts.speak('${_current.title}. ${_current.detail}');
    } catch (_) {/* Voice is a convenience; ignore platform errors. */}
  }

  void _finish() {
    context.read<AppState>().logMeal(meal.id);
    Navigator.of(context).pushReplacementNamed('/done', arguments: meal.id);
  }

  @override
  Widget build(BuildContext context) {
    final total = meal.steps.fold<int>(0, (a, s) => a + s.seconds);
    final elapsed = meal.steps.take(_step).fold<int>(0, (a, s) => a + s.seconds) + (_current.seconds - _remaining);
    final stepFrac = _current.seconds == 0 ? 1.0 : 1 - _remaining / _current.seconds;

    return Scaffold(
      backgroundColor: const Color(0xFFFBF6EF),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: Semantics(
                label: 'Animated step: ${_current.title}. Tap to go to the next step.',
                button: true,
                child: GestureDetector(
                  onTap: _isLast ? null : () => setState(() => _go(_step + 1)),
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -200) setState(() => _go(_step + 1));
                    if (v > 200) setState(() => _go(_step - 1));
                  },
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (_, __) => CustomPaint(painter: KitchenScenePainter(scene: _current.scene, t: _loop.value, playing: _playing, palette: meal.palette)),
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
                    child: Row(children: List.generate(meal.steps.length, (i) => Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: EdgeInsets.only(right: i < meal.steps.length - 1 ? 5 : 0),
                            height: 5,
                            decoration: BoxDecoration(
                              color: _done.contains(i) ? KColors.green : i == _step ? KColors.fat : const Color(0xD9FFFFFF),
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
                        backgroundColor: _voice ? KColors.action : const Color(0xEBFFFFFF),
                        foregroundColor: _voice ? KColors.white : KColors.ink,
                        minimumSize: const Size(0, 44),
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(_voice ? Icons.volume_up_rounded : Icons.volume_off_rounded, size: 18),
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
          padding: EdgeInsets.fromLTRB(22, 22, 22, 18 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: KColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [BoxShadow(color: Color(0x331D2A22), blurRadius: 40, offset: Offset(0, -20), spreadRadius: -30)],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: MonoLabel('Step ${_step + 1} of ${meal.steps.length} · ${meal.name}')),
              TextButton(onPressed: () => Navigator.of(context).pushNamed('/steps', arguments: meal.id), child: Text('All steps', style: KText.body(13, color: KColors.action, weight: FontWeight.w500))),
            ]),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .15), end: Offset.zero).animate(a), child: c)),
              child: Column(
                key: ValueKey(_step),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_current.title, style: KText.display(27)),
                  const SizedBox(height: 8),
                  Text(_current.detail, style: KText.body(15.5, color: const Color(0xFF33403A))),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: KColors.peach, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                RingProgress(value: stepFrac, size: 50, stroke: 6, color: KColors.fat, track: KColors.white),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(mmss(_remaining), style: KText.mono(22, color: KColors.ink, spacing: 0)),
                    Text(_playing ? 'Timer running · ${mmss(elapsed)} of ${mmss(total)}' : (_isLast && _remaining == 0 ? 'All steps done' : 'Paused'), style: KText.body(12, color: const Color(0xFF6E3A1E))),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIconButton(Icons.skip_previous_rounded, tooltip: 'Previous step', size: 56, onTap: _step == 0 ? null : () => setState(() => _go(_step - 1))),
              Semantics(
                button: true,
                label: _playing ? 'Pause' : 'Play',
                child: GestureDetector(
                  onTap: () => setState(() => _playing = !_playing),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(color: KColors.action, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x992E6B3E), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -12)]),
                    child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: KColors.white, size: 36),
                  ),
                ),
              ),
              RoundIconButton(Icons.skip_next_rounded, tooltip: 'Next step', size: 56, onTap: _isLast ? null : () => setState(() => _go(_step + 1))),
            ]),
            const SizedBox(height: 14),
            if (_isLast)
              PrimaryButton('Finish & log meal', icon: Icons.check_rounded, height: 50, onPressed: _finish)
            else
              Center(child: Text('Hands busy? Tap the scene or swipe for the next step.', style: KText.body(12.5, color: KColors.ink3))),
          ]),
        ),
      ]),
    );
  }
}
