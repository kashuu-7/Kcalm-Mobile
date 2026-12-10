import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/auth_service.dart';
import '../../auth/profile_sync.dart';
import '../../core/api_client.dart';
import '../../state/app_state.dart';
import '../../state/progress_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../onboarding/form_fields.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = s.profile;
    final t = s.targets;
    final progress = context.watch<ProgressState>();
    if (!progress.loaded && !progress.loading) {
      // "days logged" ke liye (Progress tab abhi tak nahi khula)
      WidgetsBinding.instance.addPostFrameCallback((_) => progress.loadProgress());
    }

    Widget group(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: KCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            radius: 22,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 10, bottom: 2), child: MonoLabel(title)),
              ...rows,
            ]),
          ),
        );

    Widget row(String label, {String? value, VoidCallback? onTap, Color? color}) => InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
            child: Row(children: [
              Expanded(child: Text(label, style: KText.body(14.5, color: color ?? KColors.ink))),
              if (value != null) Flexible(child: Text(value, textAlign: TextAlign.right, style: KText.body(13, color: KColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (onTap != null) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, color: KColors.ink3)),
            ]),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
          Row(children: [
            const BackCircle(),
            Expanded(child: Text('Profile', textAlign: TextAlign.center, style: KText.display(18))),
            RoundIconButton(Icons.edit_outlined, tooltip: 'Edit profile', onTap: () => _edit(context)),
          ]),
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 92,
              height: 92,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [Color(0xFFF7C9B4), Color(0xFFCFE9C8)]),
                border: Border.all(color: KColors.white, width: 4),
                boxShadow: const [BoxShadow(color: Color(0x401D2A22), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -18)],
              ),
              child: Text(p.initials, style: KText.display(30)),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text(p.name, style: KText.display(24))),
          const SizedBox(height: 4),
          Center(child: Text(p.email, style: KText.body(13, color: KColors.ink3))),
          const SizedBox(height: 18),
          Row(children: [
            _stat('${p.age}', 'Age'),
            _stat('${p.heightCm}', 'cm'),
            _stat(p.weightKg.toStringAsFixed(0), 'kg'),
            // Pichle 30 din mein jitne din khana log hua (backend /insights)
            _stat(progress.loggedDays30?.toString() ?? '—', 'days logged'),
          ]),
          const SizedBox(height: 14),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.of(context).pushNamed('/targets'),
              child: Ink(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: KColors.greenSoft2),
                  gradient: const LinearGradient(colors: [KColors.greenSoft, KColors.white]),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Goal · ${p.goal.label}', style: KText.body(12, color: KColors.action)),
                      Text('${fmt(t.kcal)} kcal · ${t.protein}P · ${t.carbs}C · ${t.fat}F', style: KText.display(18)),
                    ]),
                  ),
                  Text('Recalibrate', style: KText.body(13, color: KColors.action, weight: FontWeight.w500)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 14),
          group('Body & goal', [
            row('Activity', value: p.activity.label, onTap: () => Navigator.of(context).pushNamed('/lifestyle')),
            row('Goal', value: p.goal.label, onTap: () => Navigator.of(context).pushNamed('/lifestyle')),
          ]),
          group('Food', [
            row('Eating style', value: p.diets.isEmpty ? 'No preference' : p.diets.join(' · '), onTap: () => Navigator.of(context).pushNamed('/preferences')),
            row('Allergies', value: p.allergies.isEmpty ? 'None' : p.allergies.join(' · '), onTap: () => Navigator.of(context).pushNamed('/preferences')),
            row('Cooking time', value: '${p.cookMinutes} min · ${p.equipment.length} tools', onTap: () => Navigator.of(context).pushNamed('/preferences')),
          ]),
          group('Connected', [
            for (final d in s.devices.keys)
              Container(
                constraints: const BoxConstraints(minHeight: 56),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KColors.line))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(d, style: KText.body(14.5)),
                      Text(
                        {'Apple Health': 'Steps, workouts, weight', 'Google Fit': 'Steps and activity', 'Wearable': 'Coming soon · recovery-aware targets'}[d] ?? '',
                        style: KText.body(12, color: KColors.ink3),
                      ),
                    ]),
                  ),
                  KSwitch(
                    value: s.devices[d]!,
                    label: 'Connect $d',
                    onChanged: (_) {
                      s.toggleDevice(d);
                      showToast(context, s.devices[d]! ? '$d connected. Real syncing needs the platform health APIs.' : '$d disconnected.');
                    },
                  ),
                ]),
              ),
          ]),
          group('Account', [
            row('Notifications', onTap: () => Navigator.of(context).pushNamed('/notifications')),
            row('Membership', value: 'Premium', onTap: () => showToast(context, 'Hook up in-app purchases to manage plans.')),
            row('Privacy & data', onTap: () => _privacy(context)),
            row('Delete account', color: KColors.roseInk, onTap: () => _delete(context)),
          ]),
          SecondaryButton('Log out', onPressed: () async {
            await context.read<AuthService>().logout();
            s.logOut();
            if (!context.mounted) return;
            Navigator.of(context).pushNamedAndRemoveUntil('/welcome', (_) => false);
          }),
          const SizedBox(height: 10),
          Center(child: Text('Kcalm 1.0 · Not a medical device', style: KText.body(12, color: KColors.ink3))),
        ]),
      ),
    );
  }

  Widget _stat(String v, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: KColors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: KColors.line)),
          child: Column(children: [Text(v, style: KText.display(19)), Text(label, style: KText.body(11.5, color: KColors.ink2))]),
        ),
      );

  void _privacy(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Privacy & data', style: KText.display(22)),
          const SizedBox(height: 12),
          ...[
            (Icons.phone_iphone_rounded, 'Everything in this version is stored only on this device.'),
            (Icons.shield_outlined, 'Your health details are never sold or shared with advertisers.'),
            (Icons.delete_outline_rounded, 'Log out or delete your account to remove local data.'),
          ].map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [Icon(e.$1, color: KColors.action), const SizedBox(width: 12), Expanded(child: Text(e.$2, style: KText.body(14, color: KColors.ink2)))]),
              )),
        ]),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Delete account?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('This permanently deletes your account, plans, logs and profile. Type DELETE to confirm.'),
            const SizedBox(height: 12),
            TextField(controller: ctrl, onChanged: (_) => setLocal(() {}), decoration: const InputDecoration(hintText: 'DELETE')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: KColors.roseInk),
              onPressed: ctrl.text == 'DELETE' ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Delete account'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      try {
        await context.read<AuthService>().deleteAccount();
      } on ApiException catch (e) {
        if (context.mounted) showToast(context, e.message);
        return;
      }
      if (!context.mounted) return;
      context.read<AppState>().resetLocal();
      Navigator.of(context).pushNamedAndRemoveUntil('/welcome', (_) => false);
    }
  }

  void _edit(BuildContext context) {
    final s = context.read<AppState>();
    final p = s.profile;
    final name = TextEditingController(text: p.name);
    final email = TextEditingController(text: p.email);
    final weight = TextEditingController(text: p.weightKg.toStringAsFixed(1));
    final form = GlobalKey<FormState>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Edit profile', style: KText.display(22)),
            const SizedBox(height: 4),
            Text('Changes recalculate your targets everywhere.', style: KText.body(13, color: KColors.ink3)),
            const SizedBox(height: 16),
            LabeledField(label: 'Full name', controller: name, validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null),
            const SizedBox(height: 12),
            LabeledField(label: 'Email', controller: email, keyboard: TextInputType.emailAddress, validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter an email like name@example.com.'),
            const SizedBox(height: 12),
            LabeledField(label: 'Weight', controller: weight, unit: 'kg', numeric: true, validator: (v) {
              final n = double.tryParse(v ?? '');
              return (n == null || n < 35 || n > 250) ? 'Weight should be 35–250 kg.' : null;
            }),
            const SizedBox(height: 18),
            PrimaryButton('Save profile', onPressed: () async {
              if (!(form.currentState?.validate() ?? false)) return;
              final before = s.targets.kcal;
              s.updateProfile((x) {
                x.name = name.text.trim();
                x.weightKg = double.parse(weight.text);
              });
              // Naam aur wazan backend par save; email account ki pehchan hai, badalti nahi
              if (!await saveProfileEdits(ctx, newName: name.text.trim())) return;
              final after = s.targets.kcal;
              if (!context.mounted) return;
              showToast(context, after != before ? 'Saved. Daily target is now ${fmt(after)} kcal.' : 'Profile saved.');
              if (ctx.mounted) Navigator.of(ctx).pop();
            }),
          ]),
        ),
      ),
    );
  }
}
