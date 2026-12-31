import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/failures.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  late FakeContent server;
  late ProviderContainer container;
  setUp(() async {
    server = FakeContent();
    container = appContainer(server);
    await prepare(container);
  });

  void answer(Json json) => server.files[configPath] = utf8.encode(jsonEncode(json));
  Future<Failure?> ask() => container.refresh(remoteConfigSyncProvider.future);

  /// The stream of the database needs a moment.
  Future<RemoteConfig> config() async {
    await pumpEventQueue();
    return container.read(remoteConfigProvider);
  }

  test('the first values are those of the server, with the same names', () {
    final entries = jsonDecode(File('../backend/apps/remote_config/defaults.json').readAsStringSync()) as List<Object?>;
    expect(const RemoteConfig().toJson(), {for (final entry in entries.cast<Json>()) entry['key']: entry['value']});
  });

  test('without an answer the first values hold', () async {
    server.broken = DioExceptionType.connectionError;
    expect(await ask(), isA<OfflineFailure>());
    expect((await config()).toJson(), const RemoteConfig().toJson());
  });

  test('an answer holds at once and after the next start without a network', () async {
    answer({...const RemoteConfig().toJson(), 'review_daily_limit': 50, 'min_supported_build': 7});
    expect(await ask(), isNull);
    expect((await config()).reviewDailyLimit, 50);

    server.broken = DioExceptionType.connectionError;
    final database = container.read(databaseProvider);
    final next = appContainer(server, open: () => database);
    await prepare(next);
    expect(next.read(remoteConfigProvider).minSupportedBuild, 7);
  });

  test('a setting that the server does not know has its first value', () async {
    answer({'review_daily_limit': 50});
    expect(await ask(), isNull);
    expect((await config()).toJson(), {...const RemoteConfig().toJson(), 'review_daily_limit': 50});
  });

  test('a setting that this version of the app does not know is in nobody\'s way', () async {
    // The server gets new settings while old versions of the app are still on phones.
    answer({...const RemoteConfig().toJson(), 'review_daily_limit': 50, 'a_setting_of_a_later_version': 3});
    expect(await ask(), isNull);
    final read = await config();
    expect((read.reviewDailyLimit, read.minSupportedBuild, read.adsEnabled), (50, 1, false));
  });

  test('a broken answer changes nothing', () async {
    answer({'review_daily_limit': 50});
    await ask();
    for (final text in ['', 'no json', '[]', '{"review_daily_limit": "many"}']) {
      server.files[configPath] = utf8.encode(text);
      expect(await ask(), isA<IntegrityFailure>(), reason: text);
      expect((await config()).reviewDailyLimit, 50, reason: text);
    }
  });

  test('what another version of the app left behind and this one cannot read counts as nothing', () async {
    final database = container.read(databaseProvider);
    await database
        .into(database.remoteConfigState)
        .insert(RemoteConfigStateCompanion.insert(body: '{"ads_enabled": 1}', fetchedAt: DateTime.utc(2027)));
    expect((await config()).toJson(), const RemoteConfig().toJson());
  });

  test('only the last answer is kept', () async {
    answer({'review_daily_limit': 50});
    await ask();
    answer({'review_daily_limit': 60});
    await ask();
    final database = container.read(databaseProvider);
    expect(await database.select(database.remoteConfigState).get(), hasLength(1));
    expect((await config()).reviewDailyLimit, 60);
  });
}
