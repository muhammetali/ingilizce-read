import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A line that the reader fills in.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.error,
    this.secret = false,
    this.inputFormatters,
    this.onSubmitted,
  });

  /// Stands in the empty field, and above it when it is filled.
  final String label;
  final TextEditingController controller;

  /// What is wrong with the text, said below it.
  final String? error;

  /// Shows dots, and keeps the text from the keyboard's memory.
  final bool secret;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    OutlineInputBorder border(Color color, {double width = Strokes.thin}) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.control),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      controller: controller,
      obscureText: secret,
      autocorrect: !secret,
      enableSuggestions: !secret,
      enableIMEPersonalizedLearning: !secret,
      inputFormatters: inputFormatters,
      onSubmitted: onSubmitted,
      style: AppText.body.copyWith(color: colors.ink),
      cursorColor: colors.action,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppText.body.copyWith(color: colors.pencil),
        floatingLabelStyle: AppText.body.copyWith(color: colors.pencil),
        errorText: error,
        errorStyle: AppText.caption.copyWith(color: colors.wrong),
        errorMaxLines: 3,
        enabledBorder: border(colors.pencil),
        focusedBorder: border(colors.action, width: Strokes.thick),
        errorBorder: border(colors.wrong),
        focusedErrorBorder: border(colors.wrong, width: Strokes.thick),
      ),
    );
  }
}
