import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed_installer.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/server.dart';

import 'fake_content.dart';
import 'phone.dart';

/// The app's providers with [content] as the server and an empty database in memory, or one made by [open]. The folder
/// for the stories is [files], and [seed] is what travels inside the app: normally nothing.
ProviderContainer appContainer(
  FakeContent content, {
  AppDatabase Function()? open,
  MemoryFiles? files,
  SeedBundle? seed,
}) {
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

/// Starts the app and waits until nothing moves any more, unless the server holds its answer back.
Future<ProviderContainer> openApp(WidgetTester tester, FakeContent content) async {
  final container = appContainer(content);
  await tester.pumpWidget(appIn(container));
  content.hold == null ? await tester.pumpAndSettle() : await tester.pump();
  return container;
}
