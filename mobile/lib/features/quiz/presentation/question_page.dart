import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/quiz/application/quiz.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:litline/features/quiz/presentation/explanation.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

/// One question with its options, and once it is answered, why.
class QuestionPage extends ConsumerStatefulWidget {
  const QuestionPage({
    super.key,
    required this.quiz,
    required this.onLeave,
    required this.onListen,
    required this.onAnswer,
    required this.onContinue,
  });

  final Quiz quiz;
  final VoidCallback onLeave;
  final void Function(ListeningQuestion question) onListen;
  final void Function(int option) onAnswer;
  final VoidCallback onContinue;

  @override
  ConsumerState<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends ConsumerState<QuestionPage> {
  final _explanation = GlobalKey();

  @override
  void initState() {
    super.initState();
    // The sentence is heard once by itself.
    if (widget.quiz.item case final ListeningQuestion question) widget.onListen(question);
  }

  @override
  void didUpdateWidget(QuestionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quiz.answer == null && widget.quiz.answer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showExplanation());
    }
  }

  /// On a small phone it comes below what can be seen.
  void _showExplanation() {
    final explanation = _explanation.currentContext;
    if (explanation == null) return;
    Scrollable.ensureVisible(
      explanation,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: Motion.of(context, Motion.standard),
      curve: Motion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final preferences = ref.watch(preferencesProvider);
    final quiz = widget.quiz;
    final Quiz(:item, :answer, :shown) = quiz;
    final total = quiz.items.length;
    return TaskPage(
      bar: TaskBar(
        leaveLabel: texts.close,
        onLeave: widget.onLeave,
        progress: quiz.answers.length / total,
        marker: preferences.marker,
        progressLabel: texts.quiz_progress(shown + 1, total),
        position: texts.quiz_position(shown + 1, total),
      ),
      footer: answer == null ? null : AppButton(label: texts.go_on, onPressed: widget.onContinue),
      children: [
        switch (item) {
          StoryQuestion(:final prompt, :final promptTranslation) => _Asked(
            english: prompt,
            translation: preferences.translationFor(quiz.opened.row.levelCode) == TranslationMode.shown
                ? promptTranslation
                : null,
          ),
          final WordQuestion question => _MarkedWord(question, marker: preferences.marker),
          final ListeningQuestion question => _Heard(onListen: () => widget.onListen(question)),
        },
        const SizedBox(height: Space.s6),
        for (final (option, text) in item.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s3),
            child: _option(texts, item, text, option, answer),
          ),
        if (answer != null)
          Semantics(
            key: _explanation,
            container: true,
            liveRegion: true,
            label: answer == item.answer ? texts.answer_right : texts.answer_wrong,
            child: Padding(
              padding: const EdgeInsets.only(top: Space.s3),
              // Of the other questions the sentence can be read above.
              child: Explanation(item, withSentence: item is StoryQuestion),
            ),
          ),
      ],
    );
  }

  Widget _option(AppLocalizations texts, QuizItem item, String text, int option, int? answer) => ChoiceOption(
    text: text,
    english: item is! WordQuestion,
    onPressed: answer == null ? () => widget.onAnswer(option) : null,
    state: switch (answer) {
      null => ChoiceState.open,
      _ when option == item.answer => ChoiceState.correct,
      _ when option == answer => ChoiceState.wrong,
      _ => ChoiceState.other,
    },
    stateLabel: switch (answer) {
      null => null,
      _ when option == item.answer => texts.answer_right,
      _ when option == answer => texts.answer_wrong,
      _ => null,
    },
  );
}

class _Asked extends StatelessWidget {
  const _Asked({required this.english, required this.translation});

  final String english;
  final String? translation;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: LearnedText(english, style: AppText.question.copyWith(color: colors.ink)),
        ),
        if (translation case final translation?) ...[
          const SizedBox(height: Space.beforeTranslation),
          Text(translation, style: AppText.body.copyWith(color: colors.pen)),
        ],
      ],
    );
  }
}

class _MarkedWord extends StatelessWidget {
  const _MarkedWord(this.question, {required this.marker});

  final WordQuestion question;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final word = question.word;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Instruction(texts.quiz_word_question),
        const SizedBox(height: Space.s4),
        // The mark cannot be heard.
        Semantics(
          attributedLabel:
              learnedLabel(context, word.sentenceText, around: (sentence) => '$sentence ') +
              learnedLabel(context, word.word, around: texts.quiz_marked_word),
          excludeSemantics: true,
          child: MarkerStroke(
            text: word.sentenceText,
            style: AppText.question.copyWith(color: colors.ink),
            marker: marker,
            range: TextRange(start: word.tokenStart, end: word.tokenEnd),
          ),
        ),
      ],
    );
  }
}

class _Heard extends StatelessWidget {
  const _Heard({required this.onListen});

  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Instruction(texts.quiz_listening_question),
        const SizedBox(height: Space.s6),
        Center(
          child: PlayButton(label: texts.listen_sentence, onPressed: onListen),
        ),
      ],
    );
  }
}

class _Instruction extends StatelessWidget {
  const _Instruction(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: AppText.sectionTitle.copyWith(color: AppColors.of(context).ink)),
  );
}
