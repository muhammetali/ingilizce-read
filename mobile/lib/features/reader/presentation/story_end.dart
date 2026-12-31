import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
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

class _StoryEnd extends ConsumerStatefulWidget {
  const _StoryEnd({required this.title, required this.marker, required this.round});

  final String title;
  final MarkerColor marker;
  final StoryRound round;

  @override
  ConsumerState<_StoryEnd> createState() => _StoryEndState();
}

class _StoryEndState extends ConsumerState<_StoryEnd> {
  /// Whether this story has completed the goal of the day. A toast would lie under the sheet.
  bool _isGoalReached = false;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(goalNewsProvider)) {
      _isGoalReached = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(goalNewsProvider.notifier).take();
      });
    }
    final _StoryEnd(:title, :marker, :round) = widget;
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    // Each word once, however often it was touched; another meaning makes it another word.
    final words = <WordMeaning>{for (final met in round.words) (word: met.word, gloss: met.contextGloss)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Space.x4),
        Semantics(
          header: true,
          child: MarkerStroke(
            text: title,
            style: AppText.readerTitle.copyWith(color: colors.ink),
            marker: marker,
            drawIn: true,
          ),
        ),
        const SizedBox(height: Space.x2),
        Text(texts.story_end_finished, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        const SizedBox(height: Space.x4),
        Text(
          texts.story_end_summary(round.time.inMinutes, words.length),
          style: AppText.body.copyWith(color: colors.pencil),
        ),
        if (_isGoalReached) ...[
          const SizedBox(height: Space.x1),
          Semantics(
            liveRegion: true,
            child: Text(texts.daily_goal_done, style: AppText.body.copyWith(color: colors.ink)),
          ),
        ],
        if (words.isNotEmpty) ...[
          const SizedBox(height: Space.x8),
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
        const SizedBox(height: Space.x2),
        if (offersReread) ...[
          AppButton(
            label: texts.story_end_reread,
            kind: AppButtonKind.secondary,
            onPressed: () => Navigator.pop(context, AfterStory.reread),
          ),
          const SizedBox(height: Space.x2),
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
