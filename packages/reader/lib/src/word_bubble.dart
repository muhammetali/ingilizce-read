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
    this.chunk,
    this.note,
  });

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

  static const maxWidth = Sizes.bubbleMax;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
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
              if (gloss case final gloss?)
                Text(gloss, style: AppText.gloss.copyWith(color: colors.pen))
              else
                LearnedText(lemma, style: AppText.gloss.copyWith(color: colors.pen)),
              if (chunk case (:final text, :final gloss))
                LearnedText(
                  text,
                  around: (text) => '$text: $gloss',
                  style: AppText.bodySmall.copyWith(color: colors.pen),
                ),
              if (note case final note?) Text(note, style: AppText.bodySmall.copyWith(color: colors.pencil)),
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
