import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/learned_text.dart';
import 'package:design_system/src/components/marker_stroke.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// What the end of the row says about a story. [label] says it to a screen reader.
sealed class StoryStatus {
  const StoryStatus({this.label});

  final String? label;
}

/// Can be read at once, and there is nothing else to say.
class StoryReady extends StoryStatus {
  const StoryReady();
}

class StoryNotDownloaded extends StoryStatus {
  const StoryNotDownloaded({required super.label});
}

/// Not downloaded, and there is no connection.
class StoryUnavailable extends StoryStatus {
  const StoryUnavailable({required super.label});
}

class StoryDownloading extends StoryStatus {
  const StoryDownloading({required super.label, this.progress});

  /// From 0 to 1, or null while the size is not known.
  final double? progress;
}

class StoryStarted extends StoryStatus {
  const StoryStarted({required super.label, required this.position});

  /// Such as "5 / 12".
  final String position;
}

/// The highlighter under the title of a story that has been read. [label] says it to a screen reader.
class ReadMark {
  const ReadMark({required this.label, required this.marker});

  final String label;
  final MarkerColor marker;
}

/// One story of a list. Lines between the rows are the list's.
class StoryRow extends StatelessWidget {
  const StoryRow({
    super.key,
    required this.order,
    required this.title,
    required this.titleSupport,
    required this.info,
    required this.status,
    this.read,
    this.onTap,
    this.onLongPress,
    this.longPressHint,
  });

  final int order;
  final String title;
  final String titleSupport;

  /// Such as "4 dakika, 86 kelime".
  final String info;
  final StoryStatus status;

  /// Null as long as the story has not been read to its end.
  final ReadMark? read;

  /// Without it the row is only read, not a button.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// What a long press leads to, for a screen reader.
  final String? longPressHint;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final status = this.status;
    final faded = status is StoryUnavailable;
    final titleStyle = AppText.storyTitle.copyWith(color: faded ? colors.pencil : colors.ink);
    final end = _end(colors);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        onLongPressHint: onLongPress == null ? null : longPressHint,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.listRow),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: Space.x3),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: Space.x6),
                          child: Text('$order', style: AppText.rowNumber.copyWith(color: colors.pencil)),
                        ),
                        const SizedBox(width: Space.x1),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (read case final read?)
                                MarkerStroke(
                                  text: title,
                                  style: titleStyle,
                                  marker: read.marker,
                                  form: MarkerForm.under,
                                )
                              else
                                LearnedText(title, style: titleStyle),
                              const SizedBox(height: Space.x1),
                              Text(
                                titleSupport,
                                style: AppText.bodySmall.copyWith(color: faded ? colors.pencil : colors.pen),
                              ),
                              const SizedBox(height: Space.x1),
                              Text(info, style: AppText.caption.copyWith(color: colors.pencil)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (end != null) ...[const SizedBox(width: Space.x4), ExcludeSemantics(child: end)],
                  for (final label in [?read?.label, ?status.label])
                    Semantics(label: label, child: const SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _end(AppColors colors) => switch (status) {
    StoryReady() => null,
    StoryNotDownloaded() || StoryUnavailable() => Icon(Icons.download_rounded, color: colors.pencil),
    // As large as the icon whose place it takes.
    StoryDownloading(:final progress) => SizedBox.square(
      dimension: Sizes.icon,
      child: Center(
        child: SizedBox.square(
          dimension: Sizes.spinner,
          child: CircularProgressIndicator(
            value: progress,
            strokeWidth: Strokes.thick,
            color: colors.action,
            backgroundColor: colors.track,
          ),
        ),
      ),
    ),
    StoryStarted(:final position) => Text(position, style: AppText.caption.copyWith(color: colors.pencil)),
  };
}
