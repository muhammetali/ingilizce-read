import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';

/// A thin line filled with the highlighter. No percentage is written.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value, required this.marker, required this.semanticLabel});

  final double value;
  final MarkerColor marker;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: semanticLabel,
      child: Container(
        height: Sizes.progressLine,
        decoration: BoxDecoration(color: colors.paperSunken, borderRadius: BorderRadius.circular(Radii.pill)),
        alignment: AlignmentDirectional.centerStart,
        child: AnimatedFractionallySizedBox(
          duration: Motion.of(context, Motion.slow),
          curve: Motion.curve,
          widthFactor: value.clamp(0, 1),
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.markerLine(marker),
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
          ),
        ),
      ),
    );
  }
}
