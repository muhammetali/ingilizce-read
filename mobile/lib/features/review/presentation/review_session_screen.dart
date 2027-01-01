import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/active_time.dart';
import 'package:litline/core/progress/met_word.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/answer_note.dart';
import 'package:litline/core/widgets/answer_options.dart';
import 'package:litline/core/widgets/appearing.dart';
import 'package:litline/core/widgets/marked_word.dart';
import 'package:litline/core/widgets/meaning.dart';
import 'package:litline/core/widgets/share_line.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/features/review/application/review_session.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The words of today, one after the other.
class ReviewSessionScreen extends ConsumerWidget {
  const ReviewSessionScreen({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final leave = Align(
      alignment: AlignmentDirectional.centerStart,
      child: LeaveButton(label: texts.close, onPressed: onClose),
    );
    return switch (ref.watch(reviewSessionProvider)) {
      AsyncValue(value: final session?) => ActiveTimeScope(
        screen: ActiveScreen.review,
        child: session.isOver
            ? _End(session, bar: leave, onClose: onClose)
            : _CardPage(key: ValueKey(session.shown), session: session, onClose: onClose),
      ),
      AsyncError() => TaskPage(
        bar: leave,
        children: [
          StateMessage(
            title: texts.review_failed_title,
            body: texts.catalog_unreadable_body,
            actionLabel: texts.back,
            onAction: onClose,
          ),
        ],
      ),
      // The phone answers before the eye would see a sign of waiting.
      _ => TaskPage(bar: leave, children: const []),
    };
  }
}

class _CardPage extends ConsumerWidget {
  const _CardPage({super.key, required this.session, required this.onClose});

  final ReviewSession session;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final notifier = ref.read(reviewSessionProvider.notifier);
    final ReviewSession(:cards, :card, :shown, :chosen, :isShown, :answers) = session;
    return TaskPage(
      bar: TaskBar(
        leaveLabel: texts.close,
        onLeave: onClose,
        progress: answers.length / cards.length,
        marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
        progressLabel: texts.review_progress(shown + 1, cards.length),
        position: texts.position(shown + 1, cards.length),
      ),
      // What an answer brings is seen coming.
      footer: switch (card.options) {
        null when isShown => Appearing(
          child: _Judgement(onJudged: (known) => notifier.judge(known: known)),
        ),
        null => AppButton(label: texts.review_reveal, onPressed: notifier.showMeaning),
        _ when chosen != null => Appearing(
          child: AppButton(label: texts.go_on, onPressed: notifier.goOn),
        ),
        _ => null,
      },
      children: [_card(context, notifier)],
    );
  }

  /// The word in its sentence, what it may mean and, once that is answered, what it means. A card that follows another
  /// one is seen coming; the first one comes with its page.
  Widget _card(BuildContext context, ReviewSessionNotifier notifier) {
    final texts = AppLocalizations.of(context);
    final ReviewSession(:card, :shown, :chosen, :isShown) = session;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarkedWord(card.word),
        if (card.sound != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              onPressed: () => unawaited(_listen(context, notifier)),
              tooltip: texts.listen_sentence,
              color: AppColors.of(context).pen,
              // In line with the sentence above.
              padding: EdgeInsets.zero,
              alignment: AlignmentDirectional.centerStart,
              icon: const Icon(Icons.volume_up_rounded),
            ),
          ),
        const SizedBox(height: Space.x6),
        if (card.options case final options?)
          AnswerOptions(options: options, answer: card.answer, chosen: chosen, onChosen: notifier.choose),
        if (chosen != null)
          AnswerNote(isRight: chosen == card.answer, child: _InGeneral(card.word))
        else if (isShown)
          AnswerNote(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(card.word.contextGloss, style: AppText.gloss.copyWith(color: AppColors.of(context).ink)),
                const SizedBox(height: Space.x4),
                _InGeneral(card.word),
              ],
            ),
          ),
      ],
    );
    return shown == 0 ? content : Appearing(child: content);
  }

  Future<void> _listen(BuildContext context, ReviewSessionNotifier notifier) async {
    final couldBeHeard = await notifier.listen();
    if (!couldBeHeard && context.mounted) {
      showAppToast(context, AppLocalizations.of(context).review_audio_failed);
    }
  }
}

/// What the word means outside its sentence.
class _InGeneral extends StatelessWidget {
  const _InGeneral(this.word);

  final MetWord word;

  @override
  Widget build(BuildContext context) => Meaning(learned: lexemeParts(word.lexeme).lemma, meaning: word.lexemeGloss);
}

class _Judgement extends StatelessWidget {
  const _Judgement({required this.onJudged});

  final ValueChanged<bool> onJudged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(label: texts.review_knew, onPressed: () => onJudged(true)),
        const SizedBox(height: Space.x2),
        AppButton(label: texts.review_did_not_know, kind: AppButtonKind.secondary, onPressed: () => onJudged(false)),
      ],
    );
  }
}

class _End extends ConsumerWidget {
  const _End(this.session, {required this.bar, required this.onClose});

  final ReviewSession session;
  final Widget bar;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final ReviewSession(:known, cards: List(length: count)) = session;
    return TaskPage(
      bar: bar,
      footer: AppButton(label: texts.review_finish, onPressed: onClose),
      children: [
        Semantics(
          header: true,
          child: Text(
            count == 0 ? texts.review_done : texts.review_end(count),
            style: AppText.screenTitle.copyWith(color: colors.ink),
          ),
        ),
        if (count > 0) ...[
          if (known > 0) ...[
            const SizedBox(height: Space.x2),
            Text(
              known == count ? texts.review_end_all : texts.review_end_known(known),
              style: AppText.body.copyWith(color: colors.pencil),
            ),
          ],
          const SizedBox(height: Space.x4),
          ShareLine(
            part: known,
            of: count,
            marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
          ),
        ],
        if (session.missed case final missed when missed.isNotEmpty) ...[
          const SizedBox(height: Space.x8),
          WordList(
            title: texts.review_end_missed,
            words: [for (final word in missed) (word: lexemeParts(word.lexeme).lemma, gloss: word.lexemeGloss)],
          ),
        ],
      ],
    );
  }
}
