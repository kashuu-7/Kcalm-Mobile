import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kcalm color tokens. White ground, soft pastels, one deep green for action.
class KColors {
  static const ground = Color(0xFFF8FAF8);
  static const white = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFF2F5F2);
  static const ink = Color(0xFF1D2A22);
  static const ink2 = Color(0xFF4A564E);
  static const ink3 = Color(0xFF5E6B62);
  static const line = Color(0x141D2A22);
  static const line2 = Color(0x241D2A22);

  static const action = Color(0xFF2E6B3E);
  static const green = Color(0xFF4E9E5C);
  static const greenSoft = Color(0xFFE9F6EC);
  static const greenSoft2 = Color(0xFFD5EEDA);

  static const protein = Color(0xFF4E9E5C);
  static const carbs = Color(0xFF3F8FC4);
  static const fat = Color(0xFFE8895F);

  static const peach = Color(0xFFFFEFE7);
  static const peachInk = Color(0xFFA4502B);
  static const sky = Color(0xFFE7F3FC);
  static const skyInk = Color(0xFF2B6A93);
  static const butter = Color(0xFFFFF3CF);
  static const butterInk = Color(0xFF7A5B10);
  static const lavender = Color(0xFFF0EDFD);
  static const lavenderInk = Color(0xFF5A4DA6);
  static const blush = Color(0xFFFCE4EA);
  static const rose = Color(0xFFD0566B);
  static const roseInk = Color(0xFFA3263D);
}

TextStyle _font(String family, TextStyle base) {
  try {
    return GoogleFonts.getFont(family, textStyle: base);
  } catch (_) {
    return base; // Falls back to the platform font if the family is unavailable.
  }
}

/// Typography helpers: Bricolage Grotesque for display, Instrument Serif italic
/// for accents, Geist for body and Geist Mono for labels and numbers.
class KText {
  static TextStyle display(double size, {Color color = KColors.ink, FontWeight weight = FontWeight.w600}) =>
      _font('Bricolage Grotesque', TextStyle(fontSize: size, fontWeight: weight, color: color, letterSpacing: -size * 0.035, height: 1.05));

  static TextStyle serif(double size, {Color color = KColors.action}) =>
      _font('Instrument Serif', TextStyle(fontSize: size, fontStyle: FontStyle.italic, color: color, height: 1.05));

  static TextStyle body(double size, {Color color = KColors.ink, FontWeight weight = FontWeight.w400, double height = 1.45}) =>
      _font('Geist', TextStyle(fontSize: size, color: color, fontWeight: weight, height: height));

  static TextStyle mono(double size, {Color color = KColors.ink3, double spacing = 0.8}) =>
      _font('Geist Mono', TextStyle(fontSize: size, color: color, letterSpacing: spacing));
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: KColors.action, primary: KColors.action, surface: KColors.white),
    scaffoldBackgroundColor: KColors.ground,
    splashFactory: InkSparkle.splashFactory,
  );
  return base.copyWith(
    textTheme: _textTheme(base.textTheme),
    appBarTheme: const AppBarTheme(backgroundColor: KColors.ground, elevation: 0, scrolledUnderElevation: 0, foregroundColor: KColors.ink),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: KColors.ink,
      contentTextStyle: KText.body(14, color: KColors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    sliderTheme: const SliderThemeData(activeTrackColor: KColors.action, thumbColor: KColors.action, inactiveTrackColor: KColors.greenSoft2),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: KColors.white, showDragHandle: true),
  );
}

TextTheme _textTheme(TextTheme t) {
  try {
    return GoogleFonts.getTextTheme('Geist', t).apply(bodyColor: KColors.ink, displayColor: KColors.ink);
  } catch (_) {
    return t.apply(bodyColor: KColors.ink, displayColor: KColors.ink);
  }
}
