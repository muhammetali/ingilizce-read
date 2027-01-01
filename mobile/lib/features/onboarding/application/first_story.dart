import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/settings/preferences.dart';

/// The story a new reader begins with: the first of the level they chose, once it can be opened without waiting. The
/// welcome gets it ready; the router takes it when the welcome is over.
class FirstStory extends Notifier<String?> {
  @override
  String? build() => null;

  /// Ends when the first story of [level] is on the phone. Ends without one when the level has none, or when it is not
  /// on the phone and cannot be fetched now: then the reader begins in the library, and nothing is said.
  Future<void> prepare(String level) async {
    state = null;
    final catalog = ref.read(catalogStoreProvider);
    final opener = ref.read(storyOpenerProvider);
    final course = ref.read(envProvider).course;
    final voice = ref.read(preferencesProvider).voice;
    try {
      final story = await catalog.firstUnread(course: course, level: level);
      if (story == null) return;
      await opener.bring(story.id, wantedVoice: voice);
      state = story.id;
    } on Failure {
      // The library shows what there is, and why a story cannot be read.
    } on Object catch (error, stack) {
      logError(error, stack);
    }
  }

  /// Gives it out, once.
  String? take() {
    final story = state;
    state = null;
    return story;
  }
}

final firstStoryProvider = NotifierProvider<FirstStory, String?>(FirstStory.new);
