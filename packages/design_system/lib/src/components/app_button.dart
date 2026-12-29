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
      AppButtonKind.primary => colors.onPen,
      AppButtonKind.secondary => colors.ink,
      AppButtonKind.text => colors.pen,
    };
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(Space.tapTarget, Space.button)),
      textStyle: WidgetStatePropertyAll(AppText.label),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control))),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (kind != AppButtonKind.primary) return Colors.transparent;
        return states.contains(WidgetState.disabled) ? colors.paperSunken : colors.pen;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? colors.pencil : foreground,
      ),
      // The primary button gets darker on every paper, also where its colour is a light one.
      overlayColor: kind == AppButtonKind.primary ? const WidgetStatePropertyAll(pressedShade) : null,
      side: kind == AppButtonKind.secondary
          ? WidgetStateProperty.resolveWith(
              (states) => BorderSide(color: states.contains(WidgetState.disabled) ? colors.rule : colors.ink),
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
            dimension: Space.s5,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: foreground, semanticsLabel: busyLabel),
          ),
        ],
      ),
    );
  }
}
