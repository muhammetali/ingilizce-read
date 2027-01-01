import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/answer_note.dart';
import 'package:litline/core/widgets/answer_options.dart';
import 'package:litline/core/widgets/appearing.dart';
import 'package:litline/core/widgets/marked_word.dart';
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
    required this.audible,
    required this.onListen,
    required this.onStop,
    required this.onAnswer,
    required this.onContinue,
  });

  final Quiz quiz;
  final VoidCallback onLeave;

  /// Whether the sentence of a question is being heard.
  final Stream<bool> audible;
  final void Function(ListeningQuestion question) onListen;
  final VoidCallback onStop;
  final void Function(int option) onAnswer;
  final VoidCallback onContinue;

  @override
  ConsumerState<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends ConsumerState<QuestionPage> {
  /// One for as long as the question is on the screen.
  late final _audible = widget.audible;

  @override
  void initState() {
    super.initState();
    // The sentence is heard once by itself.
    if (widget.quiz.item case final ListeningQuestion question) widget.onListen(question);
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
        position: texts.position(shown + 1, total),
      ),
      footer: answer == null
          ? null
          : Appearing(
              child: AppButton(label: texts.go_on, onPressed: widget.onContinue),
            ),
      children: [_question(quiz, preferences)],
    );
  }

  /// What is asked, its options and, once it is answered, why. A question that follows another one is seen coming; the
  /// first one comes with its page.
  Widget _question(Quiz quiz, Preferences preferences) {
    final Quiz(:item, :answer, :shown) = quiz;
    final question = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (item) {
          StoryQuestion(:final prompt, :final promptTranslation) => _Asked(
            english: prompt,
            translation: preferences.translationFor(quiz.opened.row.levelCode) == TranslationMode.shown
                ? promptTranslation
                : null,
          ),
          WordQuestion(:final word) => _AboutWord(word),
          final ListeningQuestion question => _Heard(
            audible: _audible,
            onListen: () => widget.onListen(question),
            onStop: widget.onStop,
          ),
        },
        const SizedBox(height: Space.x6),
        AnswerOptions(
          options: item.options,
          answer: item.answer,
          chosen: answer,
          english: item is! WordQuestion,
          onChosen: widget.onAnswer,
        ),
        if (answer != null)
          AnswerNote(
            isRight: answer == item.answer,
            // Of the other questions the sentence can be read above.
            child: Explanation(item, withSentence: item is StoryQuestion),
          ),
      ],
    );
    return shown == 0 ? question : Appearing(child: question);
  }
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

class _AboutWord extends StatelessWidget {
  const _AboutWord(this.word);

  final MetWord word;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Instruction(AppLocalizations.of(context).quiz_word_question),
      const SizedBox(height: Space.x4),
      MarkedWord(word),
    ],
  );
}

class _Heard extends StatelessWidget {
  const _Heard({required this.audible, required this.onListen, required this.onStop});

  final Stream<bool> audible;
  final VoidCallback onListen;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Instruction(texts.quiz_listening_question),
        const SizedBox(height: Space.x6),
        Center(
          child: StreamBuilder(
            stream: audible,
            builder: (context, heard) => (heard.data ?? false)
                ? PlayButton(label: texts.listen_stop, playing: true, onPressed: onStop)
                : PlayButton(label: texts.listen_sentence, onPressed: onListen),
          ),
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
