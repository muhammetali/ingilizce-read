import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

enum AppButtonKind { primary, secondary, text }

/// The app's button. A screen has at most one primary button.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;

  /// Set while the work of the button is going on: a turning ring takes the place of the text, and a screen reader
  /// says this instead. The button keeps its size and does nothing.
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final foreground = switch (kind) {
      AppButtonKind.primary => colors.onAction,
      AppButtonKind.secondary => colors.ink,
      AppButtonKind.text => colors.pen,
    };
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(Sizes.tapTarget, Sizes.control)),
      textStyle: WidgetStatePropertyAll(AppText.label),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control))),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (kind != AppButtonKind.primary) return Colors.transparent;
        return states.contains(WidgetState.disabled) ? colors.paperSunken : colors.action;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? colors.pencil : foreground,
      ),
      // The primary button answers a press on every paper: it gets lighter where it is dark, and darker where it is
      // light.
      overlayColor: kind == AppButtonKind.primary ? WidgetStatePropertyAll(colors.pressed) : null,
      side: kind == AppButtonKind.secondary
          ? WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(WidgetState.disabled) ? colors.rule : colors.ink,
                width: Strokes.thin,
              ),
            )
          : null,
    );
    final text = Text(label, textAlign: TextAlign.center);
    if (busyLabel == null) return TextButton(onPressed: onPressed, style: style, child: text);
    return TextButton(
      onPressed: () {},
      style: style,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ExcludeSemantics(child: Opacity(opacity: 0, child: text)),
          SizedBox.square(
            dimension: Sizes.spinner,
            child: CircularProgressIndicator(strokeWidth: Strokes.thick, color: foreground, semanticsLabel: busyLabel),
          ),
        ],
      ),
    );
  }
}
