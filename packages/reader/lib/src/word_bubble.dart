import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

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
    return Container(
      constraints: const BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsetsDirectional.fromSTEB(Space.s4, Space.s3, Space.s2, Space.s2),
      decoration: floatingPaper(colors, BorderRadius.circular(Radii.bubble)),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (text, style) in [
              (gloss, AppText.gloss.copyWith(color: colors.pen)),
              if (chunkLine != null) (chunkLine!, AppText.bodySmall.copyWith(color: colors.pen)),
              if (note != null) (note!, AppText.bodySmall.copyWith(color: colors.pencil)),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Space.s2),
                child: Text(text, style: style),
              ),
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
