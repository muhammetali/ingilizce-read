import 'package:material_ui/material_ui.dart';

import '../colors.dart';
import '../metrics.dart';
import '../typography.dart';

/// The bar under the story: translation, previous, play, next, settings.
class ReaderControls extends StatelessWidget {
  const ReaderControls({
    super.key,
    required this.translationName,
    required this.translationIcon,
    required this.playing,
    required this.labels,
    required this.onTranslation,
    required this.onPrevious,
    required this.onPlayPause,
    required this.onNext,
    required this.onSettings,
  });

  final String translationName;
  final IconData translationIcon;
  final bool playing;
  final ReaderControlLabels labels;
  final VoidCallback onTranslation;
  final VoidCallback onPrevious;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(top: BorderSide(color: colors.rule, width: 0)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: translationName,
                  excludeSemantics: true,
                  onTap: onTranslation,
                  child: InkWell(
                    onTap: onTranslation,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: Space.tapTarget),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(translationIcon, color: colors.pen),
                          Text(
                            translationName,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: AppText.caption.copyWith(color: colors.pencil),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: IconButton(
                  onPressed: onPrevious,
                  tooltip: labels.previous,
                  color: colors.ink,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
              ),
              Expanded(
                child: Center(
                  child: IconButton.filled(
                    onPressed: onPlayPause,
                    tooltip: playing ? labels.pause : labels.play,
                    iconSize: 32,
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(Space.s9),
                      backgroundColor: colors.pen,
                      foregroundColor: colors.onPen,
                    ),
                    icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                ),
              ),
              Expanded(
                child: IconButton(
                  onPressed: onNext,
                  tooltip: labels.next,
                  color: colors.ink,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ),
              Expanded(
                child: IconButton(
                  onPressed: onSettings,
                  tooltip: labels.settings,
                  color: colors.ink,
                  icon: const Icon(Icons.text_fields_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

@immutable
class ReaderControlLabels {
  const ReaderControlLabels({
    required this.previous,
    required this.play,
    required this.pause,
    required this.next,
    required this.settings,
  });

  final String previous;
  final String play;
  final String pause;
  final String next;
  final String settings;
}
