import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show ApplyInterceptor, DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed_installer.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/device/phone_notifications.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/device/screen_light.dart';
import 'package:litline/core/device/web_pages.dart';
import 'package:litline/core/network/connection.dart';
import 'package:litline/core/network/server.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/features/ads/application/ad_stock.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/features/preview/application/preview_token.dart';

import 'device.dart';
import 'fake_content.dart';
import 'phone.dart';

/// The app's providers with [content] as the server and an empty database in memory, or one made by [open]. The folder
/// for the stories is [files], the database lies on [disk], [seed] is what travels inside the app, normally nothing, and
/// [device] plays the sounds and has the ads, unless they come from [adNetwork].
ProviderContainer appContainer(
  FakeContent content, {
  AppDatabase Function()? open,
  MemoryFiles? files,
  Disk? disk,
  SeedBundle? seed,
  FakeDevice? device,
  MemoryFiles? previewFiles,
  MemoryToken? token,
  AdNetwork? adNetwork,
  AppEnvironment environment = AppEnvironment.dev,
}) {
  final phone = device ?? FakeDevice();
  final tokens = token ?? MemoryToken();
  // Every test has a database of its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  var isPreview = false;
  final container = containerFrom((overrides) {
    final container = ProviderContainer(
      overrides: [
        envProvider.overrideWithValue(
          Env(
            environment: environment,
            apiBase: Uri.parse('http://server.test'),
            contentBase: Uri.parse('http://server.test/content'),
            siteBase: Uri.parse('http://site.test'),
            course: course,
            androidAds: (card: 'card', interstitial: 'interstitial'),
            iosAds: (card: 'card', interstitial: 'interstitial'),
          ),
        ),
        dioProvider.overrideWithValue(Dio()..httpClientAdapter = content),
        seedBundleProvider.overrideWithValue(seed ?? SeedBundle()),
        audioEngineProvider.overrideWithValue(phone.makeEngine),
        clipPlayerProvider.overrideWithValue(phone.makeClipPlayer),
        screenLightProvider.overrideWithValue(phone.light),
        phoneNotificationsProvider.overrideWithValue(phone.notifications),
        adNetworkProvider.overrideWithValue(adNetwork ?? phone.ads),
        openWebPageProvider.overrideWithValue(phone.openWebPage),
        freeConnectionProvider.overrideWithValue(() async => phone.isOnWifi),
        appVersionProvider.overrideWithValue(const AsyncData((name: '1.2.3', build: 7))),
        previewFilesProvider.overrideWithValue(previewFiles ?? MemoryFiles()),
        previewTokenProvider.overrideWithValue(tokens),
        // The preview brings its own.
        if (!isPreview) ...[
          contentFilesProvider.overrideWithValue(files ?? MemoryFiles()),
          databaseProvider.overrideWith((ref) {
            final database =
                open?.call() ??
                AppDatabase(
                  DatabaseConnection(
                    NativeDatabase.memory().interceptWith(disk ?? Disk()),
                    closeStreamsSynchronously: true,
                  ),
                );
            ref.onDispose(database.close);
            return database;
          }),
        ],
        ...overrides,
      ],
    );
    isPreview = true;
    return container;
  });
  addTearDown(container.dispose);
  return container;
}

Widget appIn(ProviderContainer container) => UncontrolledProviderScope(container: container, child: const AppRoot());

/// Makes a reader of level [level] who has been through the welcome.
Future<void> welcome(ProviderContainer container, {String level = 'A1', int dailyGoalMinutes = 10}) =>
    container.read(eventLogProvider).append(OnboardingCompleted(level: level, dailyGoalMinutes: dailyGoalMinutes));

/// Starts the app as main.dart does, for a reader who knows it, or a [newcomer]. Waits until nothing moves any more,
/// unless the server holds its answer back.
Future<ProviderContainer> openApp(
  WidgetTester tester,
  FakeContent content, {
  MemoryFiles? files,
  Disk? disk,
  SeedBundle? seed,
  FakeDevice? device,
  MemoryFiles? previewFiles,
  MemoryToken? token,
  AdNetwork? adNetwork,
  AppEnvironment environment = AppEnvironment.dev,
  bool newcomer = false,
}) async {
  final container = appContainer(
    content,
    files: files,
    disk: disk,
    seed: seed,
    device: device,
    previewFiles: previewFiles,
    token: token,
    adNetwork: adNetwork,
    environment: environment,
  );
  if (!newcomer) await welcome(container);
  await prepare(container);
  await tester.pumpWidget(appIn(container));
  keepReminding(container);
  watchForAds(container);
  content.hold == null ? await tester.pumpAndSettle() : await pumpAFewTimes(tester);
  return container;
}

/// Lets the database answer while something on the screen never comes to rest.
Future<void> pumpAFewTimes(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
