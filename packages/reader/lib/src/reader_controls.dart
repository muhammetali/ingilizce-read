import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// The bar under the story: translation, previous, play, next, settings.
class ReaderControls extends StatelessWidget {
  const ReaderControls({
    super.key,
    required this.translationName,
    this.translationNames = const [],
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

  /// Everything that the first button can be called. The bar keeps the room that the highest of them needs: it does not
  /// move under the finger that goes through them.
  final List<String> translationNames;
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
    return BottomBar(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.x2),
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
                    constraints: const BoxConstraints(minHeight: Sizes.tapTarget),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(translationIcon, color: colors.pen),
                        // The button is at the edge of the screen, and its name must not touch it.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Space.x1),
                          child: _ModeName(translationName, among: translationNames),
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
                child: PlayButton(
                  label: playing ? labels.pause : labels.play,
                  playing: playing,
                  onPressed: onPlayPause,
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
    );
  }
}

/// The name of the translation mode under its icon: the only text that tells it. It is as large as the text of the
/// phone, as far as its fifth of the bar lets the longest word of all the names be: a word is not broken in two. On the
/// narrowest phone that is a hair less than it is designed.
class _ModeName extends StatelessWidget {
  const _ModeName(this.name, {required this.among});

  final String name;
  final List<String> among;

  /// The smallest change of the size that is tried.
  static const _step = 0.01;

  /// Smaller than this part of the designed size it is not made: it would not be read, so it is broken instead.
  static const _smallest = 0.8;

  @override
  Widget build(BuildContext context) {
    // Measured as it is drawn: with what the text around it and the phone add to the letters.
    var style = DefaultTextStyle.of(context).style.merge(AppText.caption.copyWith(color: AppColors.of(context).pencil));
    if (MediaQuery.boldTextOf(context)) style = style.copyWith(fontWeight: FontWeight.bold);
    final size = style.fontSize!;
    final wanted = MediaQuery.textScalerOf(context).scale(size) / size;
    final names = {name, ...among};
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth;
        final scale = names.map((name) => _fitting(context, name, style, wanted, room)).reduce(math.min);
        return ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: names.map((name) => _height(context, name, style, scale, room)).reduce(math.max),
          ),
          child: Text(name, textAlign: TextAlign.center, textScaler: TextScaler.linear(scale), style: style),
        );
      },
    );
  }

  double _height(BuildContext context, String name, TextStyle style, double scale, double room) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: Directionality.of(context),
      textScaler: TextScaler.linear(scale),
    )..layout(maxWidth: room);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// How many times the designed size the letters are: [wanted], or less where a word would not be whole in [room].
  double _fitting(BuildContext context, String name, TextStyle style, double wanted, double room) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: Directionality.of(context),
    );
    double longestWord(double scale) {
      painter
        ..textScaler = TextScaler.linear(scale)
        ..layout();
      return painter.minIntrinsicWidth;
    }

    try {
      final grown = longestWord(wanted);
      if (grown <= room) return wanted;
      // Reckoned first: a word grows about evenly with its letters. Then measured and taken back until the word
      // fits, since letters may be laid out in whole steps.
      final designed = longestWord(1);
      final reckoned = wanted > 1 && designed < room
          ? 1 + (wanted - 1) * (room - designed) / (grown - designed)
          : room / designed;
      final least = math.min(_smallest, wanted);
      var fits = math.max(least, (math.min(reckoned, wanted) * 100).floorToDouble() / 100);
      while (fits > least && longestWord(fits) > room) {
        fits = math.max(least, fits - _step);
      }
      return fits;
    } finally {
      painter.dispose();
    }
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
