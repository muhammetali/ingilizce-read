import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/connection.dart';
import 'package:litline/core/settings/preferences.dart';

/// Brings one story ahead of the reader, so that the next one opens without waiting. Never more than one, and never
/// over a connection that costs money.
class StoryAhead {
  StoryAhead(this._ref);

  final Ref _ref;

  /// Ends when the story after [read] is on the phone, or has no need to be. Throws like [StoryOpener.bring].
  Future<void> bringAfter(StoryRow read) async {
    final next = await _ref.read(catalogStoreProvider).nextStory(read);
    if (next == null || !await _ref.read(freeConnectionProvider)()) return;
    await _ref.read(storyOpenerProvider).bring(next.id, wantedVoice: _ref.read(preferencesProvider).voice);
  }
}

final storyAheadProvider = Provider<StoryAhead>(StoryAhead.new);
