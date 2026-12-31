import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/learned_text.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/components/progress_line.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The name of a unit above its stories, with how much of it is read.
class UnitHeader extends StatelessWidget {
  const UnitHeader({
    super.key,
    required this.title,
    required this.titleSupport,
    required this.progress,
    required this.progressLabel,
    required this.marker,
  });

  final String title;
  final String titleSupport;

  /// From 0 to 1.
  final double progress;
  final String progressLabel;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: LearnedText(title, style: AppText.unitTitle.copyWith(color: colors.ink)),
          ),
          Text(titleSupport, style: AppText.body.copyWith(color: colors.pen)),
          const SizedBox(height: Space.x3),
          ProgressLine(value: progress, marker: marker, semanticLabel: progressLabel),
        ],
      ),
    );
  }
}
