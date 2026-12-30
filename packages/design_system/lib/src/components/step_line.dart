import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/progress_line.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// A progress line in as many parts as there are steps.
class StepLine extends StatelessWidget {
  const StepLine({super.key, required this.step, required this.steps, required this.semanticLabel});

  /// From 1 on.
  final int step;
  final int steps;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: ExcludeSemantics(
      child: Row(
        children: [
          for (var part = 1; part <= steps; part++) ...[
            if (part > 1) const SizedBox(width: Space.s1),
            Expanded(
              child: ProgressLine(
                value: part <= step ? 1 : 0,
                marker: MarkerColor.yellow,
                semanticLabel: semanticLabel,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
