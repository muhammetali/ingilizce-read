import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/active_time.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/story_not_open.dart';
import 'package:litline/core/widgets/write_down.dart';
import 'package:litline/features/quiz/application/level_advice.dart';
import 'package:litline/features/quiz/application/quiz.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:litline/features/quiz/presentation/result_page.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The questions about a story, one after the other, and then how it went.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.storyId, required this.onClose, required this.onGoOn});

  final String storyId;
  final VoidCallback onClose;

  /// Called when the quiz is done, with the story to read next, or null for the library.
  final void Function(String? storyId) onGoOn;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  QuizNotifier get _notifier => ref.read(quizProvider(widget.storyId).notifier);

  /// Whether the result is on the screen and is not written down.
  static bool _showsUnwritten(AsyncValue<Quiz>? quiz) => switch (quiz?.value) {
    final quiz? => quiz.isOver && quiz.isUnwritten,
    null => false,
  };

  @override
  Widget build(BuildContext context) {
    ref.listen(quizProvider(widget.storyId), (before, now) {
      // Said where the reader can do something about it: beside the button that tries again.
      if (_showsUnwritten(now) && !_showsUnwritten(before)) {
        showAppToast(context, AppLocalizations.of(context).save_failed);
      }
    });
    return switch (ref.watch(quizProvider(widget.storyId))) {
      AsyncValue(value: final quiz?) => PopScope(
        canPop: !quiz.isUnderWay,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_askToLeave());
        },
        child: ActiveTimeScope(
          screen: ActiveScreen.quiz,
          storyId: widget.storyId,
          child: quiz.isOver
              ? ResultPage(
                  quiz: quiz,
                  marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
                  onClose: quiz.isUnderWay ? () => unawaited(_askToLeave()) : widget.onClose,
                  onGoOn: widget.onGoOn,
                  onAdvice: (advice, {required isTaken}) => unawaited(_answerAdvice(advice, isTaken: isTaken)),
                  onWriteAgain: _notifier.writeAgain,
                )
              : QuestionPage(
                  key: ValueKey(quiz.shown),
                  quiz: quiz,
                  onLeave: quiz.isUnderWay ? () => unawaited(_askToLeave()) : widget.onClose,
                  audible: _notifier.audible,
                  onListen: (question) => unawaited(_listen(question)),
                  onStop: _notifier.stopListening,
                  onAnswer: _notifier.answer,
                  onContinue: _notifier.goOn,
                ),
        ),
      ),
      AsyncError(isLoading: false, :final error) => _notOpen(error),
      _ => _notOpen(null),
    };
  }

  Future<void> _listen(ListeningQuestion question) async {
    final isHeard = await _notifier.listen(question);
    if (!isHeard && mounted) showAppToast(context, AppLocalizations.of(context).quiz_audio_failed);
  }

  Widget _notOpen(Object? error) =>
      StoryNotOpen(error: error, onRetry: () => ref.invalidate(quizProvider(widget.storyId)), onClose: widget.onClose);

  Future<void> _answerAdvice(LevelAdvice advice, {required bool isTaken}) async {
    final LevelAdvice(:from, :to) = advice;
    final isWritten = await writeDown(
      context,
      ref,
      isTaken
          ? LevelChanged(from: from, to: to, reason: LevelChangeReason.suggested)
          : LevelKept(level: from, offered: to),
    );
    if (!isWritten || !mounted) return;
    if (isTaken) showAppToast(context, AppLocalizations.of(context).level_taken(to));
    await _notifier.adviceAnswered(isTaken: isTaken);
  }

  Future<void> _askToLeave() async {
    final texts = AppLocalizations.of(context);
    final leaves = await askBeforeLosing(
      context,
      title: texts.quiz_leave_title,
      body: texts.quiz_leave_body,
      agree: texts.quiz_leave,
      keep: texts.quiz_stay,
    );
    if (leaves && mounted) widget.onClose();
  }
}
