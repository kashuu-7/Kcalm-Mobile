import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/models.dart';

/// Animated illustration for a cooking step. [t] loops from 0 to 1.
class KitchenScenePainter extends CustomPainter {
  KitchenScenePainter({required this.scene, required this.t, required this.playing, required this.palette}) : super();

  final SceneType scene;
  final double t;
  final bool playing;
  final List<Color> palette;

  double get _wave => playing ? math.sin(t * math.pi * 2) : 0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Tiled wall and wooden counter.
    canvas.drawRect(Offset.zero & size, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBF6EF), Color(0xFFF4EBDF)]).createShader(Offset.zero & size));
    final grid = Paint()
      ..color = const Color(0xB3FFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x < w; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, h * .68), grid);
    }
    for (double y = 0; y < h * .68; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    final counter = Rect.fromLTWH(0, h * .68, w, h * .32);
    canvas.drawRect(counter, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE9D8C3), Color(0xFFDCC7AE)]).createShader(counter));

    final cx = w / 2, base = h * .78;
    switch (scene) {
      case SceneType.chop:
        _board(canvas, cx, base);
        final bob = playing ? (math.sin(t * math.pi * 8)).abs() * 4 : 0.0;
        _circle(canvas, Offset(cx - 60, base - 30 - bob), 24, [const Color(0xFFFF8A7A), const Color(0xFFE0503E)]);
        _circle(canvas, Offset(cx, base - 32 + bob), 26, [const Color(0xFFB8E28D), const Color(0xFF6FAE45)]);
        canvas.save();
        canvas.translate(cx + 40, base - 52);
        canvas.rotate(playing ? -0.28 * (math.sin(t * math.pi * 8)).abs() : 0);
        canvas.drawRRect(RRect.fromRectAndCorners(const Rect.fromLTWH(0, -10, 86, 20), topRight: const Radius.circular(20), bottomRight: const Radius.circular(20)), Paint()..color = const Color(0xFFDDE2E5));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(84, -6, 46, 12), const Radius.circular(6)), Paint()..color = const Color(0xFF3B2F2A));
        canvas.restore();
        break;
      case SceneType.season:
        _board(canvas, cx, base);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, base - 30), width: 150, height: 44), Paint()..color = palette.first);
        canvas.save();
        canvas.translate(cx + 10, h * .22);
        canvas.rotate(-0.35 * (_wave.abs()));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -33, 40, 66), const Radius.circular(10)), Paint()..color = const Color(0xFFF4F2EC));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -33, 40, 15), const Radius.circular(10)), Paint()..color = const Color(0xFF8D9A92));
        canvas.restore();
        if (playing) {
          for (var i = 0; i < 6; i++) {
            final p = (t * 2 + i / 6) % 1;
            canvas.drawCircle(Offset(cx + 2 + (i % 3) * 7.0, h * .3 + p * (base - 40 - h * .3)), 2.6, Paint()..color = (i.isEven ? const Color(0xFF6B5A3E) : const Color(0xFF3C8A3F)).withAlpha(((1 - p) * 255).round()));
          }
        }
        break;
      case SceneType.cook:
        final pan = Path()
          ..moveTo(cx - 100, base - 50)
          ..lineTo(cx + 100, base - 50)
          ..quadraticBezierTo(cx + 96, base + 8, cx, base + 10)
          ..quadraticBezierTo(cx - 96, base + 8, cx - 100, base - 50)
          ..close();
        canvas.drawPath(pan, Paint()..color = const Color(0xFF2C3136));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + 95, base - 46, 80, 14), const Radius.circular(7)), Paint()..color = const Color(0xFF22262A));
        final sizzle = playing ? math.sin(t * math.pi * 16) * 2 : 0.0;
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, base - 50 + sizzle), width: 120, height: 34), Paint()..color = palette.first);
        if (playing) {
          for (var i = 0; i < 3; i++) {
            final p = (t * 1.5 + i / 3) % 1;
            final steam = Paint()
              ..color = Colors.white.withAlpha(((1 - p) * 200).round())
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
            canvas.drawOval(Rect.fromCenter(center: Offset(cx - 30 + i * 30.0, base - 80 - p * 70), width: 16, height: 40 + p * 20), steam);
          }
        }
        break;
      case SceneType.mix:
        final bowl = Path()
          ..moveTo(cx - 80, base - 60)
          ..lineTo(cx + 80, base - 60)
          ..quadraticBezierTo(cx + 76, base + 10, cx, base + 12)
          ..quadraticBezierTo(cx - 76, base + 10, cx - 80, base - 60)
          ..close();
        canvas.drawPath(bowl, Paint()..color = Colors.white);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, base - 60), width: 160, height: 30), Paint()..color = palette.length > 1 ? palette[1] : palette.first);
        canvas.save();
        canvas.translate(cx + 10, base - 60);
        canvas.rotate(0.3 * _wave);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -100, 10, 100), const Radius.circular(5)), Paint()..color = const Color(0xFFA7B1B6));
        canvas.restore();
        break;
      case SceneType.plate:
        final lift = playing ? math.sin(t * math.pi * 2) * 4 : 0.0;
        final c = Offset(cx, base - 30 + lift);
        canvas.drawOval(Rect.fromCenter(center: c, width: 230, height: 130), Paint()..color = Colors.white);
        canvas.drawOval(Rect.fromCenter(center: c, width: 200, height: 110), Paint()
          ..color = const Color(0xFFE8E4DC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
        for (var i = 0; i < palette.length && i < 3; i++) {
          canvas.drawOval(Rect.fromCenter(center: c + Offset(-40 + i * 40.0, (i.isEven ? -6 : 8)), width: 70, height: 40), Paint()..color = palette[i]);
        }
        if (playing) {
          for (var i = 0; i < 3; i++) {
            final s = (math.sin((t + i / 3) * math.pi * 2) + 1) / 2;
            _sparkle(canvas, Offset(cx - 110 + i * 110.0, h * .35 + i * 20), 4 + s * 6);
          }
        }
        break;
    }
  }

  void _board(Canvas canvas, double cx, double base) {
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, base - 6), width: 260, height: 70), const Radius.circular(20)), Paint()..color = const Color(0xFFD8AC7C));
  }

  void _circle(Canvas canvas, Offset c, double r, List<Color> cols) {
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(center: const Alignment(-.3, -.3), colors: cols).createShader(Rect.fromCircle(center: c, radius: r)));
  }

  void _sparkle(Canvas canvas, Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rr = i.isEven ? r : r * .35;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(KitchenScenePainter old) => old.t != t || old.scene != scene || old.playing != playing;
}
