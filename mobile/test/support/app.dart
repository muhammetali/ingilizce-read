import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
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
import 'package:litline/core/device/players.dart';
import 'package:litline/core/device/screen_light.dart';
import 'package:litline/core/network/server.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';

import 'device.dart';
import 'fake_content.dart';
import 'phone.dart';

/// The app's providers with [content] as the server and an empty database in memory, or one made by [open]. The folder
/// for the stories is [files], [seed] is what travels inside the app, normally nothing, and [device] plays the sounds.
ProviderContainer appContainer(
  FakeContent content, {
  AppDatabase Function()? open,
  MemoryFiles? files,
  SeedBundle? seed,
  FakeDevice? device,
}) {
  final phone = device ?? FakeDevice();
  // Every test has a database of its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final container = ProviderContainer(
    overrides: [
      envProvider.overrideWithValue(
        Env(
          environment: AppEnvironment.dev,
          apiBase: Uri.parse('http://server.test'),
          contentBase: Uri.parse('http://server.test/content'),
          course: course,
        ),
      ),
      dioProvider.overrideWithValue(Dio()..httpClientAdapter = content),
      contentFilesProvider.overrideWithValue(files ?? MemoryFiles()),
      seedBundleProvider.overrideWithValue(seed ?? SeedBundle()),
      audioEngineProvider.overrideWithValue(phone.makeEngine),
      clipPlayerProvider.overrideWithValue(phone.makeClipPlayer),
      screenLightProvider.overrideWithValue(phone.light),
      appVersionProvider.overrideWithValue(const AsyncData((name: '1.2.3', build: 7))),
      databaseProvider.overrideWith((ref) {
        // Otherwise a closed stream leaves a timer behind, which a widget test takes for a mistake.
        final database =
            open?.call() ?? AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
        ref.onDispose(database.close);
        return database;
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Widget appIn(ProviderContainer container) => UncontrolledProviderScope(container: container, child: const LitlineApp());

/// Makes a reader of level [level] who has been through the welcome.
Future<void> welcome(ProviderContainer container, {String level = 'A1', int dailyGoalMinutes = 10}) =>
    container.read(eventLogProvider).append(OnboardingCompleted(level: level, dailyGoalMinutes: dailyGoalMinutes));

/// Starts the app as main.dart does, for a reader who knows it, or a [newcomer]. Waits until nothing moves any more,
/// unless the server holds its answer back.
Future<ProviderContainer> openApp(
  WidgetTester tester,
  FakeContent content, {
  MemoryFiles? files,
  SeedBundle? seed,
  FakeDevice? device,
  bool newcomer = false,
}) async {
  final container = appContainer(content, files: files, seed: seed, device: device);
  if (!newcomer) await welcome(container);
  await prepare(container);
  await tester.pumpWidget(appIn(container));
  content.hold == null ? await tester.pumpAndSettle() : await pumpAFewTimes(tester);
  return container;
}

/// Lets the database answer while something on the screen never comes to rest.
Future<void> pumpAFewTimes(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
