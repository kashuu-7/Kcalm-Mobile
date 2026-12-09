import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/common.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 200,
              height: 200,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: KColors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFEEF1EE), width: 12),
                boxShadow: const [BoxShadow(color: Color(0x401D2A22), blurRadius: 50, offset: Offset(0, 24), spreadRadius: -26)],
              ),
              child: Text('404', style: KText.display(54, color: KColors.green)),
            ),
            const SizedBox(height: 28),
            const AccentTitle('This plate is', 'empty.'),
            const SizedBox(height: 10),
            Text("We couldn't find that screen. It may have moved, or the link is off by a letter.", textAlign: TextAlign.center, style: KText.body(15, color: KColors.ink2)),
            const SizedBox(height: 28),
            PrimaryButton('Back to today', onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/app', (_) => false)),
          ]),
        ),
      ),
    );
  }
}
