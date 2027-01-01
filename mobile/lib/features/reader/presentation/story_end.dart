import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/progress/story_round.dart';
import 'package:litline/core/widgets/choices.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What the reader wants when a story is finished.
enum AfterStory { quiz, reread, library }

/// The end of a story. Gives back null when the sheet is only pulled away.
///
/// [round] is what the reader did. When its end could not be written down, [isKept] is false and [onKeep] tries once
/// more: it gives back the round as it is kept now, or null when it still is not.
Future<AfterStory?> showStoryEnd(
  BuildContext context, {
  required String title,
  required MarkerColor marker,
  required StoryRound round,
  required bool offersReread,
  bool isKept = true,
  Future<StoryRound?> Function()? onKeep,
}) => showAppSheet<AfterStory>(
  context,
  builder: (_) => _StoryEnd(title: title, marker: marker, round: round, isKept: isKept, onKeep: onKeep),
  footer: (_) => _Ways(offersReread: offersReread),
);

class _StoryEnd extends ConsumerStatefulWidget {
  const _StoryEnd({
    required this.title,
    required this.marker,
    required this.round,
    required this.isKept,
    required this.onKeep,
  });

  final String title;
  final MarkerColor marker;
  final StoryRound round;
  final bool isKept;
  final Future<StoryRound?> Function()? onKeep;

  @override
  ConsumerState<_StoryEnd> createState() => _StoryEndState();
}

class _StoryEndState extends ConsumerState<_StoryEnd> {
  /// Whether this story has completed the goal of the day. A toast would lie under the sheet.
  bool _isGoalReached = false;

  late StoryRound _round = widget.round;
  late bool _isKept = widget.isKept;
  bool _isKeeping = false;

  Future<void> _keep() async {
    setState(() => _isKeeping = true);
    final kept = await widget.onKeep?.call();
    if (!mounted) return;
    setState(() {
      _isKeeping = false;
      if (kept == null) return;
      _round = kept;
      _isKept = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(goalNewsProvider)) {
      _isGoalReached = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(goalNewsProvider.notifier).take();
      });
    }
    final _StoryEnd(:title, :marker) = widget;
    final round = _round;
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
            form: MarkerForm.under,
            drawIn: true,
          ),
        ),
        const SizedBox(height: Space.x2),
        Text(texts.story_end_finished, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        // Right under the word that it corrects, where the smallest phone shows it too. A toast would lie under the
        // sheet, and whoever is not told would think that the story counts.
        if (!_isKept) ...[
          const SizedBox(height: Space.x1),
          ChoiceWarning(texts.story_end_not_kept),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: texts.try_again,
              kind: AppButtonKind.text,
              busyLabel: _isKeeping ? texts.story_end_keeping : null,
              onPressed: _keep,
            ),
          ),
        ],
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
