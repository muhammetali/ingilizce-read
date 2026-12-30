import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  late ProviderContainer container;
  late AppDatabase database;
  var asked = 0;
  final settings = queryProvider((ref) {
    final database = ref.watch(databaseProvider);
    return database.customSelect('SELECT value FROM settings', readsFrom: {database.settings}).watch().map((rows) {
      asked++;
      return [for (final row in rows) row.read<String>('value')];
    });
  });

  /// A provider that follows another one lets go of it and takes it up again whenever it changes.
  final follower = Provider((ref) => ref.watch(settings));

  setUp(() {
    asked = 0;
    container = appContainer(FakeContent());
    database = container.read(databaseProvider);
  });

  test('follows the database', () async {
    final seen = <List<String>?>[];
    container.listen(follower, (_, next) => seen.add(next.value), fireImmediately: true);
    await container.read(settings.future);
    await database.into(database.settings).insert(SettingsCompanion.insert(key: 'a', value: '1'));
    await pumpEventQueue();
    expect(seen, [
      null,
      <String>[],
      ['1'],
    ]);
  });

  test('does not ask a broken database again and again', () async {
    await database.customStatement('DROP TABLE settings');
    var errors = 0;
    container.listen(follower, (_, next) {
      // Without an end this would never let go of the test.
      if (++errors > 5) container.dispose();
    });
    await pumpEventQueue(times: 200);
    expect((errors, asked), (1, 0));
    expect(container.read(follower), isA<AsyncError<List<String>>>());
  });
}
