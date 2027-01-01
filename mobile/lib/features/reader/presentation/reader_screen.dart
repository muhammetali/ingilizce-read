import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/story_downloads.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/active_time.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/story_round.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/reading_settings.dart';
import 'package:litline/core/widgets/story_failure_text.dart';
import 'package:litline/core/widgets/story_not_open.dart';
import 'package:litline/features/reader/application/reading.dart';
import 'package:litline/features/reader/presentation/reader_strings.dart';
import 'package:litline/features/reader/presentation/story_end.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.storyId,
    this.fromStart = false,
    required this.onClose,
    required this.onQuiz,
  });

  final String storyId;
  final bool fromStart;
  final VoidCallback onClose;

  /// Called when the reader goes on to the questions about the story.
  final VoidCallback onQuiz;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  /// Ends when the sheet with the settings is gone.
  Future<void> _settings = Future.value();

  StoryToRead get _which => (storyId: widget.storyId, fromStart: widget.fromStart);

  ReadingNotifier get _notifier => ref.read(readingProvider(_which).notifier);

  @override
  Widget build(BuildContext context) {
    // The round of a finished story is written anew when its end is kept later; the story ends once.
    ref.listen(readingProvider(_which).select((reading) => reading.value?.finished), (before, round) {
      if (before == null && round != null) unawaited(_end(round));
    });
    return switch (ref.watch(readingProvider(_which))) {
      AsyncValue(value: final reading?) => _reader(reading),
      AsyncError(isLoading: false, :final error) => _notOpen(error),
      _ => _notOpen(null),
    };
  }

  Widget _notOpen(Object? error) =>
      StoryNotOpen(error: error, onRetry: () => ref.invalidate(readingProvider(_which)), onClose: widget.onClose);

  Widget _reader(Reading reading) {
    final texts = AppLocalizations.of(context);
    final level = reading.opened.row.levelCode;
    final preferences = ref.watch(preferencesProvider);
    return ActiveTimeScope(
      screen: ActiveScreen.reader,
      storyId: widget.storyId,
      meter: reading.time,
      sound: reading.isPlaying,
      child: ReaderView(
        // Another round begins at the top, with nothing opened.
        key: ValueKey(reading.mode),
        controller: reading.controller,
        strings: readerStrings(texts),
        readingStep: preferences.readingStep,
        marker: preferences.marker,
        translationMode: reading.translation ?? preferences.translationFor(level),
        onTranslationModeChanged: _showTranslation,
        onClose: widget.onClose,
        onSettings: () => _settings = showReadingSettings(
          context,
          level: level,
          voiceNote: _VoiceNote(which: _which),
        ),
        onRetryAudio: () => unawaited(_fetchAnew()),
        onWordTapped: _notifier.lookUp,
        onTranslationRevealed: _notifier.revealTranslation,
        hint: reading.isFirst ? texts.reader_hint : null,
      ),
    );
  }

  Future<void> _showTranslation(TranslationMode mode) async {
    final isKept = await _notifier.showTranslation(mode);
    if (!isKept && mounted) showAppToast(context, AppLocalizations.of(context).save_failed);
  }

  Future<void> _fetchAnew() async {
    try {
      await _notifier.fetchAnew();
    } on Failure catch (failure) {
      if (mounted) showAppToast(context, storyFailureText(AppLocalizations.of(context), failure));
    }
  }

  Future<StoryRound?> _keepEnd() async {
    final isKept = await _notifier.keepEnd();
    return isKept && mounted ? ref.read(readingProvider(_which)).requireValue.finished : null;
  }

  Future<void> _end(StoryRound round) async {
    // The story may end behind the settings; they are not taken away from the reader.
    await _settings;
    if (!mounted) return;
    final reading = ref.read(readingProvider(_which)).requireValue;
    final next = await showStoryEnd(
      context,
      title: reading.opened.story.title,
      marker: ref.read(preferencesProvider).marker,
      round: round,
      offersReread: reading.mode == ReadingMode.listen,
      isKept: reading.isEndKept,
      onKeep: _keepEnd,
    );
    if (!mounted) return;
    switch (next) {
      case AfterStory.quiz:
        widget.onQuiz();
      case AfterStory.reread:
        await _notifier.reread();
      case AfterStory.library || null:
        widget.onClose();
    }
  }
}

/// Says when the chosen voice is not the one that is heard.
class _VoiceNote extends ConsumerWidget {
  const _VoiceNote({required this.which});

  final StoryToRead which;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final isOnItsWay = ref.watch(storyDownloadsProvider.select((downloads) => downloads.containsKey(which.storyId)));
    final note = isOnItsWay
        ? texts.reading_voice_loading
        : switch (ref.watch(readingProvider(which)).value?.opened.shortfall) {
            null => null,
            OfflineFailure() || TimeoutFailure() => texts.reading_voice_offline,
            _ => texts.reading_voice_failed,
          };
    if (note == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.x2),
      child: Semantics(
        liveRegion: true,
        child: Text(note, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
      ),
    );
  }
}
