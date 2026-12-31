import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/progress_line.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Leaves a page that fills the screen. Stands at the upper corner of its column.
class LeaveButton extends StatelessWidget {
  const LeaveButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: Space.x2, top: Space.x1, bottom: Space.x1),
    child: IconButton(onPressed: onPressed, tooltip: label, icon: const Icon(Icons.close_rounded)),
  );
}

/// The top of a page that fills the screen: the way out, and how far the reader is.
class TaskBar extends StatelessWidget {
  const TaskBar({
    super.key,
    required this.leaveLabel,
    required this.onLeave,
    required this.progress,
    required this.marker,
    required this.progressLabel,
    this.position,
  });

  final String leaveLabel;
  final VoidCallback onLeave;

  /// From 0 to 1.
  final double progress;
  final MarkerColor marker;

  /// How far that is, for a screen reader.
  final String progressLabel;

  /// Written after the line.
  final String? position;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(end: context.gutter),
    child: Row(
      children: [
        LeaveButton(label: leaveLabel, onPressed: onLeave),
        const SizedBox(width: Space.x2),
        Expanded(
          child: ProgressLine(value: progress, marker: marker, semanticLabel: progressLabel),
        ),
        if (position case final position?) ...[
          const SizedBox(width: Space.x4),
          ExcludeSemantics(
            child: Text(position, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
          ),
        ],
      ],
    ),
  );
}
