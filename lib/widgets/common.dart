import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

final _num = NumberFormat.decimalPattern('en_US');
String fmt(num n) => _num.format(n.round());

/// Seconds → "mm:ss" (timers ke liye)
String mmss(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// A white rounded surface with a hairline border.
class KCard extends StatelessWidget {
  const KCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color = KColors.white, this.radius = 24, this.borderColor = KColors.line});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: const [BoxShadow(color: Color(0x141D2A22), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -18)],
      ),
      child: child,
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg = KColors.surface2, this.fg = KColors.ink2, this.icon, this.mono = false});
  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Text(text, style: mono ? KText.mono(11, color: fg, spacing: 0) : KText.body(12, color: fg, weight: FontWeight.w500)),
      ]),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onPressed, this.icon, this.height = 56, this.expand = true});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final btn = FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: KColors.action,
        foregroundColor: KColors.white,
        minimumSize: Size(expand ? double.infinity : 0, height),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: const StadiumBorder(),
        textStyle: KText.body(16, weight: FontWeight.w500),
        elevation: 0,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ]),
    );
    return btn;
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, {super.key, required this.onPressed, this.icon, this.height = 52, this.expand = true});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: KColors.ink,
        backgroundColor: KColors.white,
        minimumSize: Size(expand ? double.infinity : 0, height),
        side: const BorderSide(color: KColors.line2),
        shape: const StadiumBorder(),
        textStyle: KText.body(15),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 8)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

class SoftButton extends StatelessWidget {
  const SoftButton(this.label, {super.key, required this.onPressed, this.icon, this.bg = KColors.greenSoft, this.fg = KColors.action});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: KText.body(14, weight: FontWeight.w500),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 8)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

/// A 44px circular icon button with an accessible label.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton(this.icon, {super.key, required this.onTap, required this.tooltip, this.bg = KColors.white, this.fg = KColors.ink, this.size = 44, this.border = true});
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final Color bg;
  final Color fg;
  final double size;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: CircleBorder(side: border ? const BorderSide(color: KColors.line2) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: Icon(icon, size: size * 0.42, color: fg)),
        ),
      ),
    );
  }
}

class BackCircle extends StatelessWidget {
  const BackCircle({super.key, this.onTap, this.close = false});
  final VoidCallback? onTap;
  final bool close;
  @override
  Widget build(BuildContext context) => RoundIconButton(
        close ? Icons.close_rounded : Icons.chevron_left_rounded,
        tooltip: close ? 'Close' : 'Back',
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
      );
}

/// Animated circular progress ring with content in the middle.
class RingProgress extends StatelessWidget {
  const RingProgress({super.key, required this.value, this.size = 160, this.stroke = 12, this.color = KColors.green, this.track = KColors.greenSoft, this.child, this.semanticLabel});
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color track;
  final Widget? child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
          duration: const Duration(milliseconds: 1400),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => CustomPaint(
            painter: _RingPainter(v, stroke, color, track),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke, this.color, this.track);
  final double value;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// Thin rounded progress bar that animates to its value.
class MacroBar extends StatelessWidget {
  const MacroBar({super.key, required this.value, required this.color, this.height = 6, this.track = KColors.surface2});
  final double value;
  final Color color;
  final double height;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: track,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height))),
          ),
        ),
      ),
    );
  }
}

/// Illustrated plate: a white dish with soft blobs of food in the meal's palette.
class PlateArt extends StatelessWidget {
  const PlateArt({super.key, required this.palette, this.size = 64, this.shadow = true, this.label});
  final List<Color> palette;
  final double size;
  final bool shadow;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      image: label != null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: shadow ? const [BoxShadow(color: Color(0x331D2A22), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -12)] : null,
        ),
        child: CustomPaint(painter: _PlatePainter(palette)),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  _PlatePainter(this.palette);
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = KColors.white);
    canvas.drawCircle(c, r * 0.86, Paint()
      ..color = const Color(0xFFECEAE4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.05);
    void blob(Color col, double dx, double dy, double rr) {
      canvas.drawCircle(c + Offset(dx * r, dy * r), rr * r, Paint()..color = col);
    }

    final p = palette.length >= 3 ? palette : [...palette, ...List.filled(3 - palette.length, const Color(0xFFF3EFE7))];
    blob(p[0], -0.26, -0.14, 0.34);
    blob(p[1], 0.22, 0.12, 0.38);
    blob(p[2], 0.14, -0.38, 0.2);
    blob(p[2], -0.18, 0.34, 0.15);
    canvas.drawCircle(c + Offset(-r * 0.35, -r * 0.4), r * 0.35, Paint()..color = const Color(0x40FFFFFF));
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.palette != palette;
}

/// Selectable chip used across onboarding, filters and preferences.
class SelectChip extends StatelessWidget {
  const SelectChip({super.key, required this.label, required this.selected, required this.onTap, this.danger = false, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bd = selected ? (danger ? KColors.rose : KColors.green) : KColors.line2;
    final bg = selected ? (danger ? KColors.blush : KColors.greenSoft) : KColors.white;
    final fg = selected ? (danger ? KColors.roseInk : KColors.action) : KColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: bd, width: 1.5)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected) ...[Icon(Icons.check_rounded, size: 15, color: fg), const SizedBox(width: 6)] else if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 6)],
              Text(label, style: KText.body(14, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Large title with an Instrument Serif italic accent, as used on every key screen.
class AccentTitle extends StatelessWidget {
  const AccentTitle(this.plain, this.accent, {super.key, this.size = 32});
  final String plain;
  final String accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$plain ', style: KText.display(size)),
        TextSpan(text: accent, style: KText.serif(size * 1.06)),
      ])),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(child: Text(title, style: KText.display(20))),
      if (action != null) TextButton(onPressed: onAction, child: Text(action!, style: KText.body(14, color: KColors.action, weight: FontWeight.w500))),
    ]);
  }
}

class MonoLabel extends StatelessWidget {
  const MonoLabel(this.text, {super.key, this.color = KColors.ink3});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: KText.mono(11, color: color, spacing: 1.1));
}

/// Back button + 3-part progress used through onboarding.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({super.key, required this.step, this.partial = false});
  final int step;
  final bool partial;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      const BackCircle(),
      const SizedBox(width: 12),
      Expanded(
        child: Semantics(
          label: 'Step $step of 3',
          child: Row(children: List.generate(3, (i) {
            final Color c;
            if (i < step - (partial ? 1 : 0)) {
              c = KColors.green;
            } else if (partial && i == step - 1) {
              c = const Color(0xFFA9D7B2);
            } else {
              c = const Color(0xFFE3E8E3);
            }
            return Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                height: 6,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
              ),
            );
          })),
        ),
      ),
      const SizedBox(width: 12),
      Text('$step / 3', style: KText.mono(12, spacing: 0)),
    ]);
  }
}

/// iOS-style switch in the brand colors.
class KSwitch extends StatelessWidget {
  const KSwitch({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      toggled: value,
      child: Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeColor: KColors.white,
        activeTrackColor: KColors.green,
      ),
    );
  }
}

void showToast(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(message),
    action: actionLabel == null ? null : SnackBarAction(label: actionLabel, textColor: const Color(0xFFBFE6C6), onPressed: onAction ?? () {}),
  ));
}
