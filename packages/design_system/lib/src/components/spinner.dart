import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// The only thing in the app that turns: something is on its way.
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.value, this.color, required this.semanticLabel});

  /// How much of it has arrived, from 0 to 1; null when that is not known.
  final double? value;

  /// Null for the colour of a control.
  final Color? color;

  /// Null where what stands beside it says the same.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox.square(
      dimension: Sizes.spinner,
      child: CircularProgressIndicator(
        value: value,
        strokeWidth: Strokes.thick,
        strokeCap: StrokeCap.round,
        color: color ?? colors.action,
        backgroundColor: value == null ? null : colors.track,
        semanticsLabel: semanticLabel,
      ),
    );
  }
}
