import 'dart:io';

import 'package:design_system/design_system.dart' show SelectBox, StoryRow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/database/tables.dart';
import 'package:material_ui/material_ui.dart';

/// Runs on a phone or simulator that does not have the app yet, against the local server (`make up`, `make
/// demo-content`): the app starts with its values, the welcome leads to the stories, the tabs work, its database opens and the published stories are listed.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app starts', (tester) async {
    final container = ProviderContainer(overrides: [envProvider.overrideWithValue(Env.ofThisBuild())]);
    addTearDown(container.dispose);
    final watch = Stopwatch()..start();
    await prepare(container);
    debugPrint('ready after ${watch.elapsedMilliseconds} ms');
    // An app without stories inside has to fetch the catalog first.
    expect(await container.read(catalogSyncProvider.future), isNull);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const LitlineApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SelectBox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      await tester.pumpAndSettle();
      expect(find.text(name), findsNWidgets(2));
    }
    expect(container.read(envProvider).course, 'en-tr');
    final database = container.read(databaseProvider);
    expect((await database.select(database.events).getSingle()).type, EventType.onboardingCompleted);
    final stories = await database.select(database.stories).get();
    expect(stories, isNotEmpty);
    expect(find.byType(StoryRow), findsNWidgets(stories.length));
    for (final story in stories) {
      final opened = await container.read(storyOpenerProvider).open(story.id);
      expect(opened.story.title, story.title);
      expect(File(opened.audio.path).existsSync() && File(opened.words.path).existsSync(), isTrue);
    }
    expect(await container.read(contentFilesProvider).names(), hasLength(6 * stories.length));
  });
}
