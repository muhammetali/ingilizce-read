import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/progress_line.dart';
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
    padding: const EdgeInsetsDirectional.only(start: Space.s2, top: Space.s1, bottom: Space.s1),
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
    padding: const EdgeInsetsDirectional.only(end: Space.screen),
    child: Row(
      children: [
        LeaveButton(label: leaveLabel, onPressed: onLeave),
        const SizedBox(width: Space.s2),
        Expanded(
          child: ProgressLine(value: progress, marker: marker, semanticLabel: progressLabel),
        ),
        if (position case final position?) ...[
          const SizedBox(width: Space.s4),
          ExcludeSemantics(
            child: Text(position, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
          ),
        ],
      ],
    ),
  );
}
