import 'package:material_ui/material_ui.dart';

import '../colors.dart';
import '../metrics.dart';
import '../typography.dart';

/// The small note that opens above a tapped word.
class WordBubble extends StatelessWidget {
  const WordBubble({
    super.key,
    required this.gloss,
    required this.dictionaryLine,
    required this.speakLabel,
    required this.onSpeak,
    this.chunkLine,
    this.note,
  });

  final String gloss;
  final String? chunkLine;
  final String? note;
  final String dictionaryLine;
  final String speakLabel;
  final VoidCallback onSpeak;

  static const maxWidth = 280.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isNight = colors.brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s2, Space.s2),
      decoration: BoxDecoration(
        color: colors.paperRaised,
        borderRadius: BorderRadius.circular(Radii.bubble),
        border: isNight ? Border.all(color: colors.rule) : null,
        boxShadow: isNight ? null : const [shadowFloat],
      ),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: Space.s2),
              child: Text(gloss, style: AppText.gloss.copyWith(color: colors.pen)),
            ),
            if (chunkLine != null) Text(chunkLine!, style: AppText.bodySmall.copyWith(color: colors.pen)),
            if (note != null) Text(note!, style: AppText.bodySmall.copyWith(color: colors.pencil)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(dictionaryLine, style: AppText.caption.copyWith(color: colors.pencil)),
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
