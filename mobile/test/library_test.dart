import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/database/database.dart' show StoryProgressCompanion, databaseProvider;
import 'package:litline/core/database/tables.dart' show StoryState;
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

const offline = 'Çevrimdışısın. İndirdiğin hikâyeleri okuyabilirsin.';
const update = 'Yeni hikâyeler için uygulamayı güncelle.';

/// The catalog of the contract with an easier level after it, whose unit has two stories in the wrong order.
Json twoLevels() => catalog((json) {
  final level = (json['levels']! as List<Object?>).first! as Json;
  final unit = (json['units']! as List<Object?>).single! as Json;
  final story = storyOf(json);
  (json['levels']! as List<Object?>).add({...level, 'code': 'A0', 'order': 0});
  (json['units']! as List<Object?>).add({
    ...unit,
    'id': 'unit-2',
    'level': 'A0',
    'title': 'First Words',
    'stories': ['b', 'a'],
  });
  json['stories'] = [
    story,
    for (final (id, order, title) in [('b', 2, 'Second'), ('a', 1, 'First')])
      {...story, 'id': id, 'unit': 'unit-2', 'level': 'A0', 'order': order, 'title': title},
  ];
});

Future<void> pullDown(WidgetTester tester) async {
  await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the stories with their Turkish names and how long they are', (tester) async {
    await openApp(tester, FakeContent()..publish(catalog()));
    final story = CatalogManifest.fromJson(catalog()).stories.single;
    final row = tester.widget<StoryRow>(find.byType(StoryRow));
    expect((row.order, row.title, row.titleSupport), (story.order, story.title, story.titleSupport));
    expect(row.info, matches(RegExp(r'^[1-9]\d* dakika, \d+ kelime$')));
    expect(find.byType(UnitHeader), findsOneWidget);
  });

  testWidgets('goes from the easiest level on, in the order of the course', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    await openApp(tester, FakeContent()..publish(twoLevels()));
    expect(
      [for (final row in tester.widgetList<StoryRow>(find.byType(StoryRow))) row.title],
      ['First', 'Second', 'The Wrong Bus'],
    );
    expect(tester.widgetList<UnitHeader>(find.byType(UnitHeader)).first.title, 'First Words');
  });

  testWidgets('says how much of a unit is read', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final container = await openApp(tester, FakeContent()..publish(twoLevels()));
    final database = container.read(databaseProvider);
    await database
        .into(database.storyProgress)
        .insert(StoryProgressCompanion.insert(storyId: 'a', state: StoryState.completed));
    await tester.pumpAndSettle();
    final header = tester.widgetList<UnitHeader>(find.byType(UnitHeader)).first;
    expect((header.progress, header.progressLabel), (0.5, '2 hikâyeden 1 tanesi okundu'));
  });

  testWidgets('pulling the list down brings what was published since', (tester) async {
    final content = FakeContent()..publish(catalog());
    await openApp(tester, content);
    content.publish(catalog((json) => storyOf(json)['title'] = 'The Right Bus'));
    await pullDown(tester);
    expect(find.text('The Right Bus'), findsOneWidget);
    expect(find.text('The Wrong Bus'), findsNothing);
  });

  testWidgets('without a connection the list stays and says so, until there is one again', (tester) async {
    final content = FakeContent()..publish(catalog());
    await openApp(tester, content);
    for (final type in [DioExceptionType.connectionError, DioExceptionType.receiveTimeout]) {
      content.broken = type;
      await pullDown(tester);
      expect(find.text(offline), findsOneWidget);
      expect(find.byType(StoryRow), findsOneWidget);
      content.broken = null;
      await pullDown(tester);
      expect(find.text(offline), findsNothing);
    }
  });

  testWidgets('a broken file is no news for the reader', (tester) async {
    final content = FakeContent()..publish(catalog());
    await openApp(tester, content);
    content.publish(catalog((json) => json['version'] = 9), sha: '0' * 64);
    await pullDown(tester);
    expect(find.byType(StoryRow), findsOneWidget);
    expect(find.text(offline), findsNothing);
  });

  testWidgets('a catalog that is too new asks for an update of the app', (tester) async {
    final content = FakeContent()..publish(catalog(), schema: publishedSchema + 1);
    await openApp(tester, content);
    expect(find.text(update), findsOneWidget);
    expect(find.text('Yeniden dene'), findsNothing);

    content.publish(catalog());
    await pullDown(tester);
    content.publish(catalog(), schema: publishedSchema + 1);
    await pullDown(tester);
    expect(find.text(update), findsOneWidget);
    expect(find.byType(StoryRow), findsOneWidget);
  });

  testWidgets('waits for the first catalog and then shows it', (tester) async {
    final answer = Completer<void>();
    await openApp(
      tester,
      FakeContent()
        ..publish(catalog())
        ..hold = answer.future,
    );
    expect(find.bySemanticsLabel('Hikâyeler yükleniyor'), findsOneWidget);
    expect(find.byType(StateMessage), findsNothing);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StoryRow), findsOneWidget);
  });

  testWidgets('without a catalog and a connection there is a way to try again', (tester) async {
    final content = FakeContent()
      ..publish(catalog())
      ..broken = DioExceptionType.connectionError;
    await openApp(tester, content);
    expect(find.text('Hikâyeler yüklenemedi'), findsOneWidget);
    expect(find.text('İnternet bağlantını denetleyip yeniden dene.'), findsOneWidget);
    content.broken = null;
    await tester.tap(find.text('Yeniden dene'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryRow), findsOneWidget);
  });

  testWidgets('a course without stories says that they are coming', (tester) async {
    await openApp(
      tester,
      FakeContent()..publish(
        catalog(
          (json) => json
            ..['units'] = <Object?>[]
            ..['stories'] = <Object?>[],
        ),
      ),
    );
    expect(find.text('Bu seviyede henüz hikâye yok'), findsOneWidget);
  });

  testWidgets('a database that cannot be read is said, not hidden', (tester) async {
    final content = FakeContent()..publish(catalog());
    final container = appContainer(content);
    await welcome(container);
    await prepare(container);
    await container.read(databaseProvider).customStatement('DROP TABLE stories');
    await tester.pumpWidget(appIn(container));
    await tester.pumpAndSettle();
    expect(find.text('Uygulamayı kapatıp yeniden aç.'), findsOneWidget);
  });
}
