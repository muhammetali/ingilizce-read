import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:design_system/design_system.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  test('what the reader chose is known before the first picture, and the server was not asked', () async {
    final server = FakeContent();
    final database = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    await database.into(database.settings).insert(SettingsCompanion.insert(key: 'theme', value: 'night'));
    final container = appContainer(server, open: () => database);
    await prepare(container);
    expect(container.read(preferencesProvider).theme, PaperTheme.night);
    expect(server.asked, isEmpty);
  });

  test('a database that cannot be opened does not keep the app closed', () async {
    final container = appContainer(
      FakeContent(),
      open: () => AppDatabase(NativeDatabase.memory(setup: (_) => throw StateError('no room on the phone'))),
    );
    await prepare(container);
    expect(container.read(preferencesProvider), const Preferences());
    expect(container.read(remoteConfigProvider).toJson(), const RemoteConfig().toJson());
  });

  test('then the server is asked for the settings once', () async {
    final server = FakeContent();
    final container = appContainer(server);
    await prepare(container);
    askServer(container);
    askServer(container);
    await container.read(remoteConfigSyncProvider.future);
    expect(server.asked, [configPath]);
  });
}
