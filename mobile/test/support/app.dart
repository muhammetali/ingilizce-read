import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/content_client.dart';

import 'fake_content.dart';

/// The app's providers with [content] as the server and an empty database in memory.
ProviderContainer appContainer(FakeContent content) {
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
      databaseProvider.overrideWith((ref) {
        // Otherwise a closed stream leaves a timer behind, which a widget test takes for a mistake.
        final database = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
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
