import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/auth_service.dart';
import '../../auth/profile_sync.dart';
import '../../core/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../onboarding/form_fields.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    final state = context.read<AppState>();
    final profileSync = context.read<ProfileSync>();
    try {
      await auth.login(_email.text, _pass.text);
      state.resetLocal(); // pichle account ka local data hatao
      final hasProfile = await auth.loadProfileInto(state);
      if (hasProfile) await profileSync.refreshTargets(state);
      if (hasProfile) state.loadMealPlanForDate(DateTime.now(), force: true);
      if (!mounted) return;
      if (hasProfile) {
        Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false);
      } else {
        Navigator.of(context).pushNamed('/basics'); // is account ki onboarding baqi hai
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.white,
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 12, 24, 24), children: [
            const Align(alignment: Alignment.centerLeft, child: BackCircle()),
            const SizedBox(height: 24),
            const AccentTitle('Welcome', 'back.', size: 36),
            const SizedBox(height: 8),
            Text('Log in to pick up your plan on this device.', style: KText.body(15, color: KColors.ink2)),
            const SizedBox(height: 28),
            LabeledField(
              label: 'Email',
              controller: _email,
              hint: 'you@example.com',
              keyboard: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofill: const [AutofillHints.email],
              validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter an email like name@example.com.',
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Password',
              controller: _pass,
              obscure: _hide,
              textInputAction: TextInputAction.done,
              autofill: const [AutofillHints.password],
              suffix: IconButton(
                tooltip: _hide ? 'Show password' : 'Hide password',
                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20, color: KColors.ink3),
                onPressed: () => setState(() => _hide = !_hide),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Enter your password.' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pushNamed('/forgot-password'),
                child: Text('Forgot password?', style: KText.body(14, color: KColors.action, weight: FontWeight.w500)),
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, textAlign: TextAlign.center, style: KText.body(13, color: KColors.roseInk)),
              ),
            PrimaryButton(_busy ? 'Logging in…' : 'Log in', onPressed: _busy ? null : _submit),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pushNamed('/sign-up'),
                child: Text('New here? Create an account', style: KText.body(14, color: KColors.action, weight: FontWeight.w500)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
