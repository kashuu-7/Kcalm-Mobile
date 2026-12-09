import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/auth_service.dart';
import '../../core/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../onboarding/form_fields.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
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
    try {
      final email = _email.text.trim();
      await context.read<AuthService>().forgotPassword(email);
      if (mounted) setState(() => _sentTo = email);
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
            const AccentTitle('Reset your', 'password.', size: 36),
            const SizedBox(height: 8),
            Text("Enter your email and we'll send you a link to set a new one.", style: KText.body(15, color: KColors.ink2)),
            const SizedBox(height: 28),
            if (_sentTo == null) ...[
              LabeledField(
                label: 'Email',
                controller: _email,
                hint: 'you@example.com',
                keyboard: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofill: const [AutofillHints.email],
                validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Enter an email like name@example.com.',
              ),
              const SizedBox(height: 20),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, textAlign: TextAlign.center, style: KText.body(13, color: KColors.roseInk)),
                ),
              PrimaryButton(_busy ? 'Sending…' : 'Send reset link', onPressed: _busy ? null : _submit),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: KColors.greenSoft, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  'If an account exists for $_sentTo, a reset link is on its way. Check your inbox (and spam). '
                  'The link opens in your browser, where you can set a new password.',
                  style: KText.body(14, color: KColors.action),
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton('Back to log in', onPressed: () => Navigator.of(context).pop()),
            ],
          ]),
        ),
      ),
    );
  }
}
