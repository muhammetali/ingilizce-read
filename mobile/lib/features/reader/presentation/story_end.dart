import 'package:design_system/design_system.dart';
import 'package:litline/core/progress/story_round.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What the reader wants when a story is finished.
enum AfterStory { quiz, reread, library }

/// The end of a story. Gives back null when the sheet is only pulled away.
Future<AfterStory?> showStoryEnd(
  BuildContext context, {
  required String title,
  required MarkerColor marker,
  required StoryRound round,
  required bool offersReread,
}) => showAppSheet<AfterStory>(
  context,
  builder: (_) => _StoryEnd(title: title, marker: marker, round: round),
  footer: (_) => _Ways(offersReread: offersReread),
);

class _StoryEnd extends StatelessWidget {
  const _StoryEnd({required this.title, required this.marker, required this.round});

  final String title;
  final MarkerColor marker;
  final StoryRound round;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    // Each word once, however often it was touched; another meaning makes it another word.
    final words = <WordMeaning>{for (final met in round.words) (word: met.word, gloss: met.contextGloss)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Space.s4),
        Semantics(
          header: true,
          child: MarkerStroke(
            text: title,
            style: AppText.readerTitle.copyWith(color: colors.ink),
            marker: marker,
            drawIn: true,
          ),
        ),
        const SizedBox(height: Space.s2),
        Text(texts.story_end_finished, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        const SizedBox(height: Space.s4),
        Text(
          texts.story_end_summary(round.time.inMinutes, words.length),
          style: AppText.body.copyWith(color: colors.pencil),
        ),
        if (words.isNotEmpty) ...[
          const SizedBox(height: Space.s7),
          WordList(title: texts.story_end_words, words: [...words]),
        ],
      ],
    );
  }
}

class _Ways extends StatelessWidget {
  const _Ways({required this.offersReread});

  final bool offersReread;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(label: texts.story_end_quiz, onPressed: () => Navigator.pop(context, AfterStory.quiz)),
        const SizedBox(height: Space.s2),
        if (offersReread) ...[
          AppButton(
            label: texts.story_end_reread,
            kind: AppButtonKind.secondary,
            onPressed: () => Navigator.pop(context, AfterStory.reread),
          ),
          const SizedBox(height: Space.s2),
        ],
        AppButton(
          label: texts.back_to_library,
          kind: AppButtonKind.text,
          onPressed: () => Navigator.pop(context, AfterStory.library),
        ),
      ],
    );
  }
}
