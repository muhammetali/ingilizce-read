import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';

extension StoryPlace on StoryProgressRow {
  /// How many sentences have been read of a story that is not finished: the first one to read now.
  int get sentencesRead => switch (lastSentence) {
    final last? => last + 1,
    null => 0,
  };
}

/// Where the reader is in the stories.
class StoryPlaces {
  StoryPlaces(this._database);

  final AppDatabase _database;

  /// Null when the story has never been opened.
  Future<StoryProgressRow?> of(String storyId) =>
      (_database.select(_database.storyProgress)..where((row) => row.storyId.equals(storyId))).getSingleOrNull();

  /// Whether no story has ever been opened.
  Future<bool> areEmpty() async =>
      await (_database.select(_database.storyProgress)..limit(1)).getSingleOrNull() == null;
}

final storyPlacesProvider = Provider<StoryPlaces>((ref) => StoryPlaces(ref.watch(databaseProvider)));
