import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Text field with a label above it, in the Kcalm style.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.unit,
    this.keyboard,
    this.obscure = false,
    this.validator,
    this.onChanged,
    this.suffix,
    this.textInputAction,
    this.autofill,
    this.numeric = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? unit;
  final TextInputType? keyboard;
  final bool obscure;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofill;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: 1.5));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: KText.body(13, weight: FontWeight.w500)),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        obscureText: obscure,
        validator: validator,
        onChanged: onChanged,
        textInputAction: textInputAction,
        autofillHints: autofill,
        keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : keyboard,
        inputFormatters: numeric ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
        style: KText.body(16, weight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: KText.body(15, color: KColors.ink3),
          filled: true,
          fillColor: KColors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          suffixIcon: suffix ?? (unit == null ? null : Padding(padding: const EdgeInsets.only(right: 14), child: Center(widthFactor: 1, child: Text(unit!, style: KText.mono(12, spacing: 0))))),
          enabledBorder: b(KColors.line2),
          focusedBorder: b(KColors.green),
          errorBorder: b(KColors.rose),
          focusedErrorBorder: b(KColors.rose),
          errorStyle: KText.body(12, color: KColors.roseInk),
        ),
      ),
    ]);
  }
}
