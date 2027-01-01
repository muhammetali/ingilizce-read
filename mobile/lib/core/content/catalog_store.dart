import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/story_files.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart' show StoryState;
import 'package:litline/core/network/failures.dart';

/// The catalog on this phone.
class CatalogStore {
  CatalogStore(this._database);

  final AppDatabase _database;

  /// Where the catalog of a course came from; null when there is none yet.
  Future<CatalogStateRow?> stateOf(String course) =>
      (_database.select(_database.catalogState)..where((row) => row.course.equals(course))).getSingleOrNull();

  /// Null when the course has no such story, or not any more.
  Future<StoryRow?> story(String id) =>
      (_database.select(_database.stories)..where((row) => row.id.equals(id))).getSingleOrNull();

  /// The story that a course begins with.
  Future<StoryRow?> firstStory(String course) async =>
      (await _inOrder(_database.stories.course.equals(course), limit: 1)).firstOrNull;

  /// The story after this one, in its unit or in the next one. Null after the last story of a level.
  Future<StoryRow?> nextStory(StoryRow story) async {
    final AppDatabase(:stories) = _database;
    final level = await _inOrder(stories.course.equals(story.course) & stories.levelCode.equals(story.levelCode));
    return level.skipWhile((row) => row.id != story.id).skip(1).firstOrNull;
  }

  /// The first story of a level that has not been read to its end. Null when there is none left.
  Future<StoryRow?> firstUnread({required String course, required String level}) async {
    final AppDatabase(:stories, :storyProgress) = _database;
    final isRead = existsQuery(
      _database.select(storyProgress)
        ..where((row) => row.storyId.equalsExp(stories.id) & row.state.equalsValue(StoryState.completed)),
    );
    return (await _inOrder(
      stories.course.equals(course) & stories.levelCode.equals(level) & isRead.not(),
      limit: 1,
    )).firstOrNull;
  }

  Future<List<StoryRow>> _inOrder(Expression<bool> which, {int? limit}) async {
    final AppDatabase(:stories, :units, :levels) = _database;
    final query =
        _database.select(stories).join([
            innerJoin(units, units.id.equalsExp(stories.unitId)),
            innerJoin(levels, levels.course.equalsExp(stories.course) & levels.code.equalsExp(stories.levelCode)),
          ])
          ..where(which)
          ..orderBy([
            for (final order in [levels.sortOrder, units.sortOrder, stories.sortOrder]) OrderingTerm(expression: order),
          ]);
    if (limit != null) query.limit(limit);
    return [for (final row in await query.get()) row.readTable(stories)];
  }

  /// The voice that reads the stories of a course to those who have not chosen one.
  Future<String?> standardVoice(String course) async {
    final query = _database.select(_database.voices)..where((row) => row.course.equals(course) & row.isDefault);
    return (await query.getSingleOrNull())?.code;
  }

  /// Puts a manifest in the place of what the course had. The reader's progress is not touched. A manifest that does
  /// not hold together is an [IntegrityFailure] and changes nothing.
  ///
  /// [file] is what the manifest was read from, as it came, and is kept for the next version of the app to read again.
  /// Null when it is no file that was published for good; such a catalog is forgotten by the next version.
  Future<void> replace(
    CatalogManifest catalog, {
    required String manifestSha256,
    required DateTime fetchedAt,
    required Uint8List? file,
  }) async {
    final course = catalog.course;
    final List<LevelsCompanion> levels;
    final List<VoicesCompanion> voices;
    final List<UnitsCompanion> units;
    final List<StoriesCompanion> stories;
    // Before anything is written, so that only the database can fail from here on.
    try {
      final standardVoice = catalog.standardVoice;
      final levelOfUnit = {for (final unit in catalog.units) unit.id: unit.level};
      levels = [
        for (final level in catalog.levels)
          LevelsCompanion.insert(
            course: course,
            code: level.code,
            sortOrder: level.order,
            title: level.title,
            description: level.description,
            sample: level.sample,
          ),
      ];
      voices = [
        for (final (index, voice) in catalog.voices.indexed)
          VoicesCompanion.insert(
            course: course,
            code: voice.code,
            sortOrder: index,
            name: voice.name,
            gender: voice.gender.toJson(),
            accent: voice.accent,
            isDefault: voice.isDefault,
          ),
      ];
      units = [
        for (final unit in catalog.units)
          UnitsCompanion.insert(
            id: unit.id,
            course: course,
            levelCode: unit.level,
            sortOrder: unit.order,
            title: unit.title,
            titleSupport: unit.titleSupport,
            summary: unit.summary,
          ),
      ];
      stories = [
        for (final story in catalog.stories)
          StoriesCompanion.insert(
            id: story.id,
            unitId: story.unit,
            course: course,
            levelCode: levelOfUnit[story.unit]!,
            sortOrder: story.order,
            title: story.title,
            titleSupport: story.titleSupport,
            wordCount: story.wordCount,
            sentenceCount: story.sentenceCount,
            durationMs: story.files.narrations[story.files.voiceFor(standard: standardVoice)]!.durationMs,
            newLexemes: story.newLexemes,
            files: story.files,
          ),
      ];
    } on Object {
      throw IntegrityFailure(manifestSha256);
    }
    await _database.transaction(() async {
      await (_database.delete(_database.stories)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.units)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.levels)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.voices)..where((row) => row.course.equals(course))).go();
      await _database.batch((batch) {
        batch
          ..insertAll(_database.levels, levels)
          ..insertAll(_database.voices, voices)
          ..insertAll(_database.units, units)
          ..insertAll(_database.stories, stories);
      });
      await _database
          .into(_database.catalogState)
          .insertOnConflictUpdate(
            CatalogStateCompanion.insert(
              course: course,
              version: catalog.version,
              learningLanguage: catalog.learningLanguage,
              manifestSha256: manifestSha256,
              fetchedAt: fetchedAt,
            ),
          );
      if (file == null) {
        await (_database.delete(_database.catalogFiles)..where((row) => row.course.equals(course))).go();
      } else {
        await _database
            .into(_database.catalogFiles)
            .insertOnConflictUpdate(CatalogFilesCompanion.insert(course: course, body: file));
      }
    });
  }
}

final catalogStoreProvider = Provider<CatalogStore>((ref) => CatalogStore(ref.watch(databaseProvider)));
