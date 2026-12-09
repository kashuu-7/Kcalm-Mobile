import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'form_fields.dart';

class BasicsScreen extends StatefulWidget {
  const BasicsScreen({super.key});
  @override
  State<BasicsScreen> createState() => _BasicsScreenState();
}

class _BasicsScreenState extends State<BasicsScreen> {
  final _form = GlobalKey<FormState>();
  late final UserProfile _p = context.read<AppState>().profile;
  late Sex _sex = _p.sex;
  late double _weight = _p.weightKg.clamp(35, 200).toDouble();
  late final _age = TextEditingController(text: '${_p.age}');
  late final _height = TextEditingController(text: '${_p.heightCm}');
  late final _target = TextEditingController(text: _p.targetWeightKg.toStringAsFixed(0));

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _target.dispose();
    super.dispose();
  }

  String? _range(String? v, num min, num max, String what) {
    final n = num.tryParse(v ?? '');
    if (n == null || n < min || n > max) return '$what should be $min–$max.';
    return null;
  }

  void _next() {
    if (!(_form.currentState?.validate() ?? false)) return;
    context.read<AppState>().updateProfile((p) {
      p.sex = _sex;
      p.age = num.parse(_age.text).round();
      p.heightCm = num.parse(_height.text).round();
      p.weightKg = double.parse(_weight.toStringAsFixed(1));
      p.targetWeightKg = double.tryParse(_target.text) ?? p.weightKg;
    });
    Navigator.of(context).pushNamed('/lifestyle');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
            const OnboardingHeader(step: 1),
            const SizedBox(height: 26),
            const AccentTitle("Let's start with", 'the basics.'),
            const SizedBox(height: 8),
            Text('We use these for your resting metabolic rate (Mifflin–St Jeor).', style: KText.body(14, color: KColors.ink2)),
            const SizedBox(height: 22),
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sex', style: KText.body(13, weight: FontWeight.w500)),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<Sex>(
                    segments: const [ButtonSegment(value: Sex.male, label: Text('Male')), ButtonSegment(value: Sex.female, label: Text('Female'))],
                    selected: {_sex},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => _sex = s.first),
                    style: SegmentedButton.styleFrom(
                      backgroundColor: KColors.surface2,
                      selectedBackgroundColor: KColors.white,
                      selectedForegroundColor: KColors.ink,
                      foregroundColor: KColors.ink2,
                      minimumSize: const Size(0, 48),
                      side: const BorderSide(color: KColors.line),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: LabeledField(label: 'Age', controller: _age, unit: 'yrs', numeric: true, validator: (v) => _range(v, 14, 99, 'Age'))),
                  const SizedBox(width: 10),
                  Expanded(child: LabeledField(label: 'Height', controller: _height, unit: 'cm', numeric: true, validator: (v) => _range(v, 120, 230, 'Height'))),
                ]),
                const SizedBox(height: 18),
                Text('Current weight', style: KText.body(13, weight: FontWeight.w500)),
                Center(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: _weight.toStringAsFixed(1), style: KText.display(48)),
                    TextSpan(text: ' kg', style: KText.body(18, color: KColors.ink3)),
                  ])),
                ),
                Slider(
                  value: _weight,
                  min: 35,
                  max: 200,
                  divisions: 330,
                  label: '${_weight.toStringAsFixed(1)} kg',
                  onChanged: (v) => setState(() => _weight = v),
                ),
                const SizedBox(height: 8),
                LabeledField(label: 'Target weight (optional)', controller: _target, unit: 'kg', numeric: true, validator: (v) => (v == null || v.isEmpty) ? null : _range(v, 35, 250, 'Target weight')),
              ]),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.lock_outline_rounded, size: 14, color: KColors.ink3),
              const SizedBox(width: 6),
              Text('Encrypted and never sold', style: KText.body(12, color: KColors.ink3)),
            ]),
            const SizedBox(height: 10),
            PrimaryButton('Continue', onPressed: _next),
          ]),
        ),
      ),
    );
  }
}
