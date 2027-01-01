import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import 'package:reader/src/controller.dart';
import 'package:reader/src/models.dart';
import 'package:reader/src/selected.dart';
import 'package:reader/src/sentence_text.dart';
import 'package:reader/src/strings.dart';
import 'package:reader/src/word_layer.dart';

/// One sentence on its own: meaning, grammar note and listening again.
class SentenceSheet extends StatelessWidget {
  const SentenceSheet({
    super.key,
    required this.controller,
    required this.strings,
    required this.sentence,
    required this.step,
    required this.marker,
    this.onWordTapped,
  });

  final ReaderController controller;
  final ReaderStrings strings;
  final ReaderSentence sentence;
  final ReadingStep step;
  final MarkerColor marker;
  final ValueChanged<TokenRef>? onWordTapped;

  static const slowSpeed = 0.75;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return WordLayer(
      controller: controller,
      strings: strings,
      onWordTapped: onWordTapped,
      builder: (context, words) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        // A screen reader would take the whole sheet for one button, named after the translation, and say it before
        // the sentence. A tap on the sentence closes the bubble for it.
        excludeFromSemantics: true,
        onTap: words.close,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SentenceText(
              sentence: sentence,
              style: AppText.english(step.englishSize, step.englishHeight, color: colors.ink),
              markerColor: colors.markerLive(marker),
              onMarkerColor: colors.onMarker,
              activeToken: controller.activeToken,
              selection: words.selection,
              onTokenTap: (token, rect) => words.show(TokenRef(sentence.index, token), rect),
              onBlankTap: words.close,
              // Here a screen reader goes through the words: this is where their meanings are reached.
              wordLabel: (token) {
                final ReaderToken(:start, :end, :gloss) = sentence.tokens[token];
                return learnedLabel(
                  context,
                  sentence.text.substring(start, end),
                  around: gloss == null ? null : (word) => '$word: $gloss',
                );
              },
            ),
            if (sentence.translation != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.beforeTranslation),
                child: Text(
                  sentence.translation!,
                  textScaler: TextScaler.noScaling,
                  style: AppText.ui(step.supportSize, step.supportHeight, color: colors.pen),
                ),
              ),
            if (sentence.note != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.x4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.edit_rounded, size: Sizes.iconSmall, color: colors.pencil),
                    const SizedBox(width: Space.x2),
                    Expanded(
                      child: Text(sentence.note!, style: AppText.bodySmall.copyWith(color: colors.ink)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Space.x6),
            // The page says it right above its controls, and this sheet lies over them.
            Selected(
              listenable: controller,
              select: () => controller.soundRefused,
              builder: (context, isRefused) => isRefused ? _soundRefused(colors) : const SizedBox.shrink(),
            ),
            AppButton(
              label: strings.listenSentence,
              onPressed: () {
                words.close();
                controller.playSentenceOnce(sentence.index);
              },
            ),
            const SizedBox(height: Space.x3),
            AppButton(
              label: strings.listenSlowly,
              kind: AppButtonKind.secondary,
              onPressed: () {
                words.close();
                controller.playSentenceOnce(sentence.index, speed: slowSpeed);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _soundRefused(AppColors colors) => Padding(
    padding: const EdgeInsets.only(bottom: Space.x3),
    child: Semantics(
      container: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.soundRefusedTitle, style: AppText.bodySmall.copyWith(color: colors.wrong)),
          Text(strings.soundRefusedBody, style: AppText.bodySmall.copyWith(color: colors.pencil)),
        ],
      ),
    ),
  );
}
