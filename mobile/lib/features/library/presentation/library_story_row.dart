import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/story_downloads.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/library/application/library.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

/// A story of the library with what the phone knows of it. Only this row is drawn again while the story arrives.
class LibraryStoryRow extends ConsumerWidget {
  const LibraryStoryRow(this.story, {super.key, required this.onTap, required this.onLongPress});

  final LibraryStory story;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final row = story.story;
    final marker = ref.watch(preferencesProvider.select((preferences) => preferences.marker));
    return StoryRow(
      order: row.sortOrder,
      title: row.title,
      titleSupport: row.titleSupport,
      info: texts.library_story_info((row.durationMs / Duration.millisecondsPerMinute).ceil(), row.wordCount),
      status: _status(texts, ref),
      read: story.isRead ? ReadMark(label: texts.library_story_read, marker: marker) : null,
      onTap: onTap,
      onLongPress: onLongPress,
      longPressHint: texts.library_story_options,
    );
  }

  /// There is room for one thing at the end of the row: the one that matters most when the reader taps it.
  StoryStatus _status(AppLocalizations texts, WidgetRef ref) {
    final arriving = ref.watch(storyDownloadsProvider.select((downloads) => downloads[story.story.id]));
    if (arriving != null) return StoryDownloading(label: texts.library_story_downloading, progress: arriving);
    final isOffline = ref.watch(
      catalogSyncProvider.select((sync) => sync.value is OfflineFailure || sync.value is TimeoutFailure),
    );
    if (!story.isOnPhone && isOffline) return StoryUnavailable(label: texts.library_story_unavailable);
    if (story.sentencesRead case final read when read > 0) {
      final total = story.story.sentenceCount;
      return StoryStarted(
        label: texts.library_story_position_label(read, total),
        position: texts.library_story_position(read, total),
      );
    }
    return story.isOnPhone ? const StoryReady() : StoryNotDownloaded(label: texts.library_story_not_downloaded);
  }
}
