import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/settings/preferences.dart';

/// Brings the story that the reader chose to the phone. Several can be on their way; the one chosen last counts.
class StoryChoice {
  StoryChoice(this._ref);

  final Ref _ref;
  Object? _last;

  /// Ends when [storyId] can be read, and says whether the reader still waits for it. Throws a [Failure].
  Future<bool> choose(String storyId) async {
    final choice = _last = Object();
    final wasThere = (await _ref.read(storedStoriesProvider).of(storyId)).voices.isNotEmpty;
    await _ref.read(storyOpenerProvider).bring(storyId, wantedVoice: _ref.read(preferencesProvider).voice);
    // Something could be fetched after all, so perhaps the catalog can be as well.
    if (!wasThere && _ref.read(catalogSyncProvider).value != null) {
      unawaited(_ref.read(catalogSyncProvider.notifier).again());
    }
    return identical(choice, _last);
  }

  /// The reader has turned to something else.
  void forget() => _last = null;
}

final storyChoiceProvider = Provider<StoryChoice>(StoryChoice.new);
