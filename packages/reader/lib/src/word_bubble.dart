import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// The small note that opens above a tapped word.
class WordBubble extends StatelessWidget {
  const WordBubble({
    super.key,
    required this.gloss,
    required this.lemma,
    required this.dictionaryLine,
    required this.speakLabel,
    required this.onSpeak,
    this.word,
    this.chunk,
    this.note,
    this.silentNote,
  });

  /// The word as it is written in the sentence. A screen reader says it before the meaning when the bubble opens: it
  /// cannot see which word is marked.
  final String? word;

  /// Null for a word that needs none, such as a name.
  final String? gloss;

  /// The words that carry one meaning together with this one, and that meaning.
  final ({String text, String gloss})? chunk;
  final String? note;
  final String lemma;

  /// Dictionary form and word type.
  final String Function(String lemma) dictionaryLine;
  final String speakLabel;
  final VoidCallback onSpeak;

  /// Says that the word could not be heard, while that is so. A message at the bottom of the page would lie under the
  /// sheet of a sentence, so the bubble says it itself.
  final String? silentNote;

  static const maxWidth = Sizes.bubbleMax;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final said = switch (word) {
      null => null,
      final word => learnedLabel(context, word, around: gloss == null ? null : (word) => '$word: $gloss'),
    };
    return Container(
      constraints: const BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsetsDirectional.fromSTEB(Space.x4, Space.x3, Space.x2, Space.x2),
      decoration: floatingPaper(colors, BorderRadius.circular(Radii.bubble)),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in [
              // Said by itself when the bubble opens, and again when it moves to another word.
              Semantics(
                liveRegion: true,
                attributedLabel: said,
                excludeSemantics: said != null,
                child: switch (gloss) {
                  final gloss? => Text(gloss, style: AppText.gloss.copyWith(color: colors.pen)),
                  null => LearnedText(lemma, style: AppText.gloss.copyWith(color: colors.pen)),
                },
              ),
              if (chunk case (:final text, :final gloss))
                LearnedText(
                  text,
                  around: (text) => '$text: $gloss',
                  style: AppText.bodySmall.copyWith(color: colors.pen),
                ),
              if (note case final note?) Text(note, style: AppText.bodySmall.copyWith(color: colors.pencil)),
              if (silentNote case final silentNote?)
                Semantics(
                  liveRegion: true,
                  child: Text(silentNote, style: AppText.caption.copyWith(color: colors.wrong)),
                ),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Space.x2),
                child: line,
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: LearnedText(
                    lemma,
                    around: dictionaryLine,
                    style: AppText.caption.copyWith(color: colors.pencil),
                  ),
                ),
                IconButton(
                  onPressed: onSpeak,
                  tooltip: speakLabel,
                  color: colors.pen,
                  icon: const Icon(Icons.volume_up_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
