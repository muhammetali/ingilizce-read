import 'package:api_client/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/default_voice.dart';
import 'package:litline/core/database/database.dart';

/// The catalog on this phone.
class CatalogStore {
  CatalogStore(this._database);

  final AppDatabase _database;

  /// Which manifest the catalog of a course came from; null when there is none yet.
  Future<String?> manifestOf(String course) async {
    final query = _database.select(_database.catalogState)..where((row) => row.course.equals(course));
    return (await query.getSingleOrNull())?.manifestSha256;
  }

  /// Puts a manifest in the place of what the course had. The reader's progress is not touched.
  Future<void> replace(CatalogManifest catalog, {required String manifestSha256, required DateTime fetchedAt}) {
    final course = catalog.course;
    final levelOfUnit = {for (final unit in catalog.units) unit.id: unit.level};
    return _database.transaction(() async {
      await (_database.delete(_database.stories)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.units)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.levels)..where((row) => row.course.equals(course))).go();
      await (_database.delete(_database.voices)..where((row) => row.course.equals(course))).go();
      await _database.batch((batch) {
        batch
          ..insertAll(_database.levels, [
            for (final level in catalog.levels)
              LevelsCompanion.insert(
                course: course,
                code: level.code,
                sortOrder: level.order,
                title: level.title,
                description: level.description,
                sample: level.sample,
              ),
          ])
          ..insertAll(_database.voices, [
            for (final (index, voice) in catalog.voices.indexed)
              VoicesCompanion.insert(
                course: course,
                code: voice.code,
                sortOrder: index,
                name: voice.name,
                gender: voice.gender,
                accent: voice.accent,
                isDefault: voice.isDefault,
              ),
          ])
          ..insertAll(_database.units, [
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
          ])
          ..insertAll(_database.stories, [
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
                durationMs: catalog.defaultNarration(story).durationMs,
                newLexemes: story.newLexemes,
                files: story.files,
              ),
          ]);
      });
      await _database
          .into(_database.catalogState)
          .insertOnConflictUpdate(
            CatalogStateCompanion.insert(
              course: course,
              version: catalog.version,
              manifestSha256: manifestSha256,
              fetchedAt: fetchedAt,
            ),
          );
    });
  }
}

final catalogStoreProvider = Provider<CatalogStore>((ref) => CatalogStore(ref.watch(databaseProvider)));
