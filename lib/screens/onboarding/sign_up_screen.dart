import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/auth_service.dart';
import '../../core/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'form_fields.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: context.read<AppState>().profile.name);
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pass.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  int get _strength {
    final p = _pass.text;
    var s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) s++;
    if (RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    return s;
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
    final name = _name.text.trim();
    final email = _email.text.trim();
    try {
      await auth.register(name: name, email: email, password: _pass.text);
      state.resetLocal(); // naya account: purana local data nahi
      state.updateProfile((p) {
        p.name = name;
        p.email = email;
      });
      if (!mounted) return;
      Navigator.of(context).pushNamed('/basics');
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
            const AccentTitle('Create your', 'account.', size: 36),
            const SizedBox(height: 8),
            Text('Save your plan and pick up on any device.', style: KText.body(15, color: KColors.ink2)),
            const SizedBox(height: 24),
            SecondaryButton('Continue with Apple', icon: Icons.apple, onPressed: () => showToast(context, 'Connect Sign in with Apple in your backend to enable this.')),
            const SizedBox(height: 10),
            SecondaryButton('Continue with Google', icon: Icons.g_mobiledata_rounded, onPressed: () => showToast(context, 'Connect Google sign-in in your backend to enable this.')),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Row(children: [
                const Expanded(child: Divider(color: KColors.line2)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('or with email', style: KText.body(12, color: KColors.ink3))),
                const Expanded(child: Divider(color: KColors.line2)),
              ]),
            ),
            LabeledField(
              label: 'Full name',
              controller: _name,
              textInputAction: TextInputAction.next,
              autofill: const [AutofillHints.name],
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name.' : null,
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Email',
              controller: _email,
              hint: 'you@example.com',
              keyboard: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofill: const [AutofillHints.email],
              validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter an email like name@example.com.',
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Password',
              controller: _pass,
              hint: 'At least 8 characters',
              obscure: _hide,
              autofill: const [AutofillHints.newPassword],
              suffix: IconButton(
                tooltip: _hide ? 'Show password' : 'Hide password',
                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20, color: KColors.ink3),
                onPressed: () => setState(() => _hide = !_hide),
              ),
              validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters.' : null,
            ),
            const SizedBox(height: 8),
            Row(children: List.generate(4, (i) => Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                    height: 4,
                    decoration: BoxDecoration(color: i < _strength ? KColors.green : KColors.surface2, borderRadius: BorderRadius.circular(4)),
                  ),
                ))),
            const SizedBox(height: 28),
            Text('By continuing you agree to the Terms and Privacy Policy. Kcalm is not a medical device.', textAlign: TextAlign.center, style: KText.body(12, color: KColors.ink3)),
            const SizedBox(height: 14),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, textAlign: TextAlign.center, style: KText.body(13, color: KColors.roseInk)),
              ),
            PrimaryButton(_busy ? 'Creating account…' : 'Create account', onPressed: _busy ? null : _submit),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pushNamed('/login'),
                child: Text('Already have an account? Log in', style: KText.body(14, color: KColors.action, weight: FontWeight.w500)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
