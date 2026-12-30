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
import 'package:litline/features/reader/application/reading.dart';
import 'package:litline/features/reader/presentation/reader_strings.dart';
import 'package:litline/features/reader/presentation/story_end.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.storyId, this.fromStart = false, required this.onClose});

  final String storyId;
  final bool fromStart;
  final VoidCallback onClose;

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
    ref.listen(readingProvider(_which).select((reading) => reading.value?.finished), (_, round) {
      if (round != null) unawaited(_end(round));
    });
    return switch (ref.watch(readingProvider(_which))) {
      AsyncValue(value: final reading?) => _reader(reading),
      AsyncError(isLoading: false, :final error) => _BeforeStory(
        onClose: widget.onClose,
        child: _NotOpened(error: error, onRetry: () => ref.invalidate(readingProvider(_which))),
      ),
      _ => _BeforeStory(
        onClose: widget.onClose,
        child: Center(child: CircularProgressIndicator(semanticsLabel: AppLocalizations.of(context).reader_loading)),
      ),
    };
  }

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
        onTranslationModeChanged: _notifier.showTranslation,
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

  Future<void> _fetchAnew() async {
    try {
      await _notifier.fetchAnew();
    } on Failure catch (failure) {
      if (mounted) showAppToast(context, storyFailureText(AppLocalizations.of(context), failure));
    }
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
    );
    if (!mounted) return;
    switch (next) {
      case AfterStory.reread:
        await _notifier.reread();
      case AfterStory.library || null:
        widget.onClose();
    }
  }
}

/// The page while there is no story on it.
class _BeforeStory extends StatelessWidget {
  const _BeforeStory({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReaderCloseButton(label: AppLocalizations.of(context).reader_close, onPressed: onClose),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

class _NotOpened extends StatelessWidget {
  const _NotOpened({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return switch (error) {
      final Failure failure => StateMessage(
        title: texts.reader_failed_title,
        body: storyFailureText(texts, failure),
        actionLabel: texts.try_again,
        onAction: onRetry,
      ),
      // The database of the phone cannot be read; asking once more is no help then.
      _ => StateMessage(title: texts.reader_failed_title, body: texts.catalog_unreadable_body),
    };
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
      padding: const EdgeInsets.only(top: Space.s2),
      child: Semantics(
        liveRegion: true,
        child: Text(note, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
      ),
    );
  }
}
