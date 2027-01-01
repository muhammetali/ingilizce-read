import 'package:design_system/design_system.dart';
import 'package:litline/core/widgets/share_line.dart';
import 'package:litline/features/quiz/application/level_advice.dart';
import 'package:litline/features/quiz/application/quiz.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:litline/features/quiz/presentation/explanation.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How the quiz went, and where to go from here. There is nothing to win.
class ResultPage extends StatelessWidget {
  const ResultPage({
    super.key,
    required this.quiz,
    required this.marker,
    required this.onClose,
    required this.onGoOn,
    required this.onAdvice,
    required this.onWriteAgain,
  });

  final Quiz quiz;
  final MarkerColor marker;
  final VoidCallback onClose;

  /// Called with whether the reader wants the other level.
  final void Function(LevelAdvice advice, {required bool isTaken}) onAdvice;

  /// Called with the story to read next, or null for the library.
  final void Function(String? storyId) onGoOn;

  /// Called by a reader whose answers could not be written down, to have that tried again.
  final VoidCallback onWriteAgain;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final missed = quiz.missed;
    final newWords = quiz.outcome?.newWords ?? const [];
    return TaskPage(
      bar: Align(
        alignment: AlignmentDirectional.centerStart,
        child: LeaveButton(label: texts.close, onPressed: onClose),
      ),
      footer: switch (quiz.outcome) {
        // Nothing leads on from answers that are not written down.
        null when quiz.isUnwritten => AppButton(label: texts.try_again, onPressed: onWriteAgain),
        null => null,
        QuizOutcome(:final nextStoryId) => _Ways(nextStoryId: nextStoryId, onGoOn: onGoOn),
      },
      children: [
        if (missed.isEmpty)
          _Title(texts.quiz_result_all, style: AppText.screenTitle)
        else
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Title(texts.position(quiz.rightAnswers, quiz.items.length), style: AppText.numeral),
                Text(texts.quiz_result_right, style: AppText.body.copyWith(color: colors.pencil)),
              ],
            ),
          ),
        const SizedBox(height: Space.x4),
        ShareLine(part: quiz.rightAnswers, of: quiz.items.length, marker: marker),
        // It stays, unlike the word about the attempt that failed.
        if (quiz.isUnwritten) ...[
          const SizedBox(height: Space.x4),
          Semantics(
            liveRegion: true,
            child: Text(texts.quiz_result_unwritten, style: AppText.body.copyWith(color: colors.ink)),
          ),
        ],
        // Above what may be long, so that it is seen.
        if (quiz.outcome?.advice case final advice?) ...[
          const SizedBox(height: Space.x8),
          _Advice(advice, onAnswer: ({required isTaken}) => onAdvice(advice, isTaken: isTaken)),
        ],
        if (missed.isNotEmpty) ...[
          const SizedBox(height: Space.x8),
          _Title(texts.quiz_result_missed, style: AppText.sectionTitle),
          for (final item in missed)
            Disclosure(title: _titleOf(texts, item), english: item is! ListeningQuestion, child: _Solution(item)),
        ],
        if (newWords.isNotEmpty) ...[
          const SizedBox(height: Space.x8),
          _Title(texts.quiz_result_words, style: AppText.sectionTitle),
          const SizedBox(height: Space.x2),
          LearnedText(newWords.join(', '), style: AppText.bodyEnglish.copyWith(color: colors.ink)),
        ],
      ],
    );
  }

  static String _titleOf(AppLocalizations texts, QuizItem item) => switch (item) {
    StoryQuestion(:final prompt) => prompt,
    WordQuestion(:final word) => word.word,
    ListeningQuestion() => texts.quiz_listening_question,
  };
}

/// Another level may suit the reader better. They decide.
class _Advice extends StatelessWidget {
  const _Advice(this.advice, {required this.onAnswer});

  final LevelAdvice advice;
  final void Function({required bool isTaken}) onAnswer;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final LevelAdvice(:to, :isHarder) = advice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isHarder ? texts.level_too_easy(to) : texts.level_too_hard(to),
          style: AppText.body.copyWith(color: AppColors.of(context).ink),
        ),
        const SizedBox(height: Space.x3),
        AppButton(label: texts.level_take(to), kind: AppButtonKind.secondary, onPressed: () => onAnswer(isTaken: true)),
        const SizedBox(height: Space.x2),
        AppButton(label: texts.level_keep, kind: AppButtonKind.text, onPressed: () => onAnswer(isTaken: false)),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: style.copyWith(color: AppColors.of(context).ink)),
  );
}

/// The right answer with its explanation.
class _Solution extends StatelessWidget {
  const _Solution(this.item);

  final QuizItem item;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // What was heard is the sentence itself.
        if (item is! ListeningQuestion) ...[
          MergeSemantics(
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: colors.correct,
                  semanticLabel: AppLocalizations.of(context).answer_right,
                ),
                const SizedBox(width: Space.x2),
                Expanded(
                  child: item is WordQuestion
                      ? Text(item.options[item.answer], style: AppText.body.copyWith(color: colors.ink))
                      : LearnedText(item.options[item.answer], style: AppText.bodyEnglish.copyWith(color: colors.ink)),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.x3),
        ],
        Explanation(item, withSentence: true),
      ],
    );
  }
}

class _Ways extends StatelessWidget {
  const _Ways({required this.nextStoryId, required this.onGoOn});

  final String? nextStoryId;
  final void Function(String? storyId) onGoOn;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final next = nextStoryId;
    if (next == null) return AppButton(label: texts.back_to_library, onPressed: () => onGoOn(null));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(label: texts.next_story, onPressed: () => onGoOn(next)),
        const SizedBox(height: Space.x2),
        AppButton(label: texts.back_to_library, kind: AppButtonKind.text, onPressed: () => onGoOn(null)),
      ],
    );
  }
}
