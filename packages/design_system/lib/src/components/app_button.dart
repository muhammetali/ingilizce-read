import 'package:material_ui/material_ui.dart';

import '../colors.dart';
import '../metrics.dart';
import '../typography.dart';

enum AppButtonKind { primary, secondary, text }

/// The app's button. A screen has at most one primary button.
class AppButton extends StatelessWidget {
  const AppButton({super.key, required this.label, required this.onPressed, this.kind = AppButtonKind.primary});

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(Space.tapTarget, 52)),
      textStyle: WidgetStatePropertyAll(AppText.label),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control))),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (kind != AppButtonKind.primary) return Colors.transparent;
        return states.contains(WidgetState.disabled) ? colors.paperSunken : colors.pen;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return colors.pencil;
        return switch (kind) {
          AppButtonKind.primary => colors.onPen,
          AppButtonKind.secondary => colors.ink,
          AppButtonKind.text => colors.pen,
        };
      }),
      side: kind == AppButtonKind.secondary ? WidgetStatePropertyAll(BorderSide(color: colors.ink)) : null,
    );
    return TextButton(onPressed: onPressed, style: style, child: Text(label));
  }
}
