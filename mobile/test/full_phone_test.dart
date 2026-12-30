import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/settings/preferences.dart';

/// What the database says when the phone has no room left. SQLite itself is brought to it, by a limit to its file.
void main() {
  final long = 'x' * 100000;
  final isFull = throwsA(isA<StorageFailure>());

  for (final (place, open) in <(String, QueryExecutor Function(File))>[
    ('in the isolate that asks', NativeDatabase.new),
    ('in an isolate of its own, as in the app', NativeDatabase.createInBackground),
  ]) {
    group('a full phone is told as such by a database $place,', () {
      late AppDatabase database;
      late PreferencesStore store;
      setUp(() async {
        final folder = Directory.systemTemp.createTempSync();
        addTearDown(() => folder.deleteSync(recursive: true));
        database = AppDatabase(open(File('${folder.path}/litline.sqlite')));
        addTearDown(database.close);
        store = PreferencesStore(database);
        await store.choose(Choice.voice, 'before');
        // As small as it can be: what it is now.
        await database.customSelect('PRAGMA max_page_count = 1').get();
      });

      Future<String?> chosen() async => (await store.watch().first).voice;

      test('when one thing is written, and there is room again', () async {
        await expectLater(store.choose(Choice.voice, long), isFull);
        expect(await chosen(), 'before');
        await database.customSelect('PRAGMA max_page_count = 100000').get();
        await store.choose(Choice.voice, long);
        expect(await chosen(), long);
      });

      test('when several things belong together, of which none is kept', () async {
        await expectLater(
          database.transaction(() async {
            await store.choose(Choice.voice, 'after');
            await store.choose(Choice.voice, long);
          }),
          isFull,
        );
        expect(await chosen(), 'before');
        // The next one is not disturbed by it.
        await database.transaction(() => store.choose(Choice.voice, 'after'));
        expect(await chosen(), 'after');
      });

      test('when many rows are written at once', () async {
        await expectLater(
          database.batch(
            (batch) => batch.insertAll(database.settings, [
              for (var i = 0; i < 3; i++) SettingsCompanion.insert(key: 'key-$i', value: long),
            ]),
          ),
          isFull,
        );
        expect(await database.select(database.settings).get(), hasLength(1));
      });

      test('and another error stays what it is', () async {
        await expectLater(
          database.customStatement('INSERT INTO nowhere VALUES (1)'),
          throwsA(isNot(isA<StorageFailure>())),
        );
        await expectLater(
          database.transaction(() => database.customStatement('INSERT INTO nowhere VALUES (1)')),
          throwsA(isNot(anyOf(isA<StorageFailure>(), isA<CouldNotRollBackException>()))),
        );
      });
    });
  }
}
