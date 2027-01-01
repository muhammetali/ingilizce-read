import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/content/story_downloads.dart';
import 'package:litline/core/database/database.dart' show databaseProvider;
import 'package:litline/core/database/tables.dart' show EventType;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/widgets/daily_goal_line.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/progress/presentation/progress_screen.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/screens.dart';

const offline = 'Çevrimdışısın. İndirdiğin hikâyeleri okuyabilirsin.';
const update = 'Yeni hikâyeler için uygulamayı güncelle.';

/// Three stories of A1 that come in the wrong order, and one of A2.
Json twoLevels(FakeContent content) {
  final json = content.stories(4);
  final all = (json['stories']! as List<Object?>).cast<Json>();
  final unit = (json['units']! as List<Object?>).single! as Json;
  for (final (index, title) in ['First', 'Second', 'Third', 'Harder'].indexed) {
    all[index]['title'] = title;
  }
  all.last.addAll({'unit': 'unit-2', 'level': 'A2', 'order': 1});
  unit['stories'] = [for (final story in all.take(3)) story['id']];
  (json['units']! as List<Object?>).insert(0, {
    ...unit,
    'id': 'unit-2',
    'level': 'A2',
    'title': 'A New Job',
    'stories': [all.last['id']],
  });
  json['stories'] = all.reversed.toList();
  return json;
}

/// Seven stories of A1 in three units: three, three and one.
Json threeUnits(FakeContent content) {
  final json = content.stories(7);
  final all = (json['stories']! as List<Object?>).cast<Json>();
  final unit = (json['units']! as List<Object?>).single! as Json;
  json['units'] = [
    for (final (index, title) in ['Deniz in a New City', 'A Weekend by the Sea', 'The Corner Cafe'].indexed)
      {
        ...unit,
        'id': 'unit-${index + 1}',
        'order': index + 1,
        'title': title,
        'stories': [for (final story in all.skip(index * 3).take(3)) story['id']],
      },
  ];
  for (final (index, story) in all.indexed) {
    story.addAll({'unit': 'unit-${index ~/ 3 + 1}', 'order': index % 3 + 1, 'title': 'Story ${index + 1}'});
  }
  return json;
}

Future<void> pullDown(WidgetTester tester) async {
  await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
  await tester.pumpAndSettle();
}

/// The row of a story in its unit; the first one on the page is the story to go on with.
Finder rowOf(String title) => find.byWidgetPredicate((widget) => widget is StoryRow && widget.title == title).last;
StoryRow rowIn(WidgetTester tester, String title) => tester.widget(rowOf(title));

final levelButton = find.descendant(of: find.byType(TitledPage), matching: find.byType(LevelChip));

void main() {
  late FakeContent content;
  setUp(() => content = FakeContent());

  Future<void> write(WidgetTester tester, ProviderContainer container, ProgressEvent event) async {
    await container.read(eventLogProvider).append(event);
    await tester.pumpAndSettle();
  }

  group('the list', () {
    testWidgets('shows the stories with their Turkish names and how long they are', (tester) async {
      await openApp(tester, content..publish(catalog()));
      final story = CatalogManifest.fromJson(catalog()).stories.single;
      final row = rowIn(tester, story.title);
      expect((row.order, row.titleSupport), (story.order, story.titleSupport));
      expect(row.info, matches(RegExp(r'^[1-9]\d* dakika, \d+ kelime$')));
      expect(find.byType(UnitHeader), findsOneWidget);
    });

    testWidgets('has the stories of the level of the reader, in the order of the course', (tester) async {
      useLongPhone(tester);
      await openApp(tester, content..publish(twoLevels(content)));
      expect(
        [for (final row in tester.widgetList<StoryRow>(find.byType(StoryRow)).skip(1)) row.title],
        ['First', 'Second', 'Third'],
      );
      expect(tester.widget<UnitHeader>(find.byType(UnitHeader)).title, 'Deniz in a New City');
    });

    testWidgets('says what is read, and how much of the unit that is', (tester) async {
      useLongPhone(tester);
      final container = await openApp(tester, content..publish(twoLevels(content)));
      expect(rowIn(tester, 'First').read, isNull);
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      final header = tester.widget<UnitHeader>(find.byType(UnitHeader));
      expect((header.progress, header.progressLabel), (1 / 3, '3 hikâyeden 1 tanesi okundu'));
      expect(rowIn(tester, 'First').read, isNotNull);
      expect(rowIn(tester, 'Second').read, isNull);
    });

    testWidgets('brings what was published since when it is pulled down', (tester) async {
      await openApp(tester, content..publish(catalog()));
      content.publish(catalog((json) => storyOf(json)['title'] = 'The Right Bus'));
      await pullDown(tester);
      expect(find.text('The Right Bus'), findsWidgets);
      expect(find.text('The Wrong Bus'), findsNothing);
    });
  });

  group('in a window with room for two columns', () {
    Offset header(WidgetTester tester, String unit) =>
        tester.getTopLeft(find.byWidgetPredicate((widget) => widget is UnitHeader && widget.title == unit));

    testWidgets('the units stand two by two, each with its stories below it', (tester) async {
      useTabletOnItsSide(tester);
      await openApp(tester, content, seed: seedFrom(content, threeUnits(content)));
      final [first, second, third] = [
        for (final unit in ['Deniz in a New City', 'A Weekend by the Sea', 'The Corner Cafe']) header(tester, unit),
      ];
      expect(second.dy, first.dy);
      expect(second.dx, greaterThan(first.dx + 400));
      expect(third.dx, first.dx);
      expect(third.dy, greaterThan(tester.getBottomLeft(rowOf('Story 6')).dy));
      // The stories of a unit are in its column, in their order.
      expect(tester.getTopLeft(rowOf('Story 2')).dx, tester.getTopLeft(rowOf('Story 3')).dx);
      expect(tester.getTopLeft(rowOf('Story 3')).dy, greaterThan(tester.getTopLeft(rowOf('Story 2')).dy));
      expect(tester.getTopLeft(rowOf('Story 4')).dx, greaterThan(tester.getTopRight(rowOf('Story 3')).dx - 1));
      expect(tester.getTopLeft(rowOf('Story 4')).dy, tester.getTopLeft(rowOf('Story 1')).dy);
    });

    testWidgets('the story to go on with stands beside the goal of today', (tester) async {
      useTabletOnItsSide(tester);
      await openApp(tester, content, seed: seedFrom(content, threeUnits(content)));
      final goal = tester.getRect(find.byType(DailyGoalLine));
      final next = tester.getRect(find.byType(StoryRow).first);
      expect(find.text('Sıradaki'), findsOneWidget);
      expect(next.left, greaterThanOrEqualTo(goal.right));
      expect(tester.getTopLeft(find.text('Sıradaki')).dy, lessThan(goal.bottom));
      expect(header(tester, 'Deniz in a New City').dy, greaterThan(next.bottom));
    });

    testWidgets('a screen reader goes through one unit before it begins the next', (tester) async {
      useTabletOnItsSide(tester);
      final semantics = tester.ensureSemantics();
      await openApp(tester, content, seed: seedFrom(content, threeUnits(content)));
      final read = [for (final node in tester.semantics.simulatedAccessibilityTraversal()) node.label];
      int at(String text, {int from = 0}) => read.indexWhere((label) => label.contains(text), from);
      final firstUnit = at('Deniz in a New City');
      final secondUnit = at('A Weekend by the Sea');
      expect(at('Bugün'), inInclusiveRange(0, at('Sıradaki')));
      expect(at('Sıradaki'), lessThan(firstUnit));
      expect([
        for (final story in [1, 2, 3]) at('Story $story', from: firstUnit),
      ], everyElement(lessThan(secondUnit)));
      expect(at('Story 3', from: firstUnit), greaterThan(at('Story 2', from: firstUnit)));
      expect(at('Story 4'), greaterThan(secondUnit));
      expect(at('The Corner Cafe'), greaterThan(at('Story 6')));
      semantics.dispose();
    });

    testWidgets('on a phone the same parts lie one below the other, in the same order', (tester) async {
      useLongPhone(tester);
      await openApp(tester, content, seed: seedFrom(content, threeUnits(content)));
      final tops = [
        tester.getTopLeft(find.byType(DailyGoalLine)).dy,
        tester.getTopLeft(find.text('Sıradaki')).dy,
        header(tester, 'Deniz in a New City').dy,
        tester.getTopLeft(rowOf('Story 3')).dy,
        header(tester, 'A Weekend by the Sea').dy,
        tester.getTopLeft(rowOf('Story 6')).dy,
        header(tester, 'The Corner Cafe').dy,
      ];
      expect(tops, [...tops]..sort());
      expect({
        for (final unit in ['Deniz in a New City', 'A Weekend by the Sea']) header(tester, unit).dx,
      }, hasLength(1));
    });
  });

  group('the story to go on with', () {
    (String, String) shown(WidgetTester tester) => (
      find.text('Devam et').evaluate().isNotEmpty ? 'Devam et' : 'Sıradaki',
      tester.widget<StoryRow>(find.byType(StoryRow).first).title,
    );

    testWidgets('is the first one that is not read, until one is left half way', (tester) async {
      useLongPhone(tester);
      final container = await openApp(tester, content..publish(twoLevels(content)));
      expect(find.text('Sıradaki'), findsOneWidget);
      expect(shown(tester), ('Sıradaki', 'First'));
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      expect(shown(tester), ('Sıradaki', 'Second'));

      await write(tester, container, const StoryOpened('story-3'));
      expect(shown(tester), ('Sıradaki', 'Second'), reason: 'a look into a story is not reading');
      await write(tester, container, const SentenceFinished('story-3', sentence: 0, mode: ReadingMode.listen));
      expect(find.text('Sıradaki'), findsNothing);
      expect(shown(tester), ('Devam et', 'Third'));
      final status = tester.widget<StoryRow>(find.byType(StoryRow).first).status as StoryStarted;
      expect((status.position, status.label), ('1 / 2', '2 cümleden 1 tanesi okundu'));

      await write(tester, container, const StoryOpened('story-4'));
      await write(tester, container, const SentenceFinished('story-4', sentence: 0, mode: ReadingMode.listen));
      expect(shown(tester), ('Devam et', 'Harder'), reason: 'the last one counts, whatever its level is');
      await write(tester, container, const StoryCompleted('story-4', mode: ReadingMode.listen, seconds: 60));
      expect(shown(tester), ('Devam et', 'Third'));
    });

    testWidgets('is missing when everything is read', (tester) async {
      final container = await openApp(tester, content..publish(content.stories(1)));
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      expect(find.text('Sıradaki'), findsNothing);
      expect(find.text('Devam et'), findsNothing);
      expect(find.byType(StoryRow), findsOneWidget);
    });
  });

  group('the daily goal', () {
    double line(WidgetTester tester) => tester.widget<ProgressLine>(find.byType(ProgressLine).first).value;

    testWidgets('counts the minutes of today and leads to the progress', (tester) async {
      final container = await openApp(tester, content..publish(content.stories(1)));
      expect(find.text('Bugün 0 / 10 dakika'), findsOneWidget);
      await write(tester, container, const ActiveTime(seconds: 270, screen: ActiveScreen.reader));
      expect(find.text('Bugün 4 / 10 dakika'), findsOneWidget);
      expect(find.bySemanticsLabel('Bugünkü hedef 10 dakika, 4 dakikası tamam'), findsOneWidget);
      expect(line(tester), 0.45);
      await write(tester, container, const ActiveTime(seconds: 400, screen: ActiveScreen.quiz));
      final done = find.descendant(of: find.byType(DailyGoalLine), matching: find.text('Bugünkü hedef tamam'));
      expect(done, findsOneWidget);
      expect(line(tester), greaterThanOrEqualTo(1));
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(find.byType(ProgressScreen), findsOneWidget);
    });

    testWidgets('begins anew with the day, also when the app was only left', (tester) async {
      var now = DateTime(2027, 1, 5, 22);
      await withClock(Clock(() => now), () async {
        final container = await openApp(tester, content..publish(content.stories(1)));
        await write(tester, container, const ActiveTime(seconds: 270, screen: ActiveScreen.reader));
        expect(find.text('Bugün 4 / 10 dakika'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        now = DateTime(2027, 1, 6, 9);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text('Bugün 0 / 10 dakika'), findsOneWidget);
      });
    });
  });

  group('the level', () {
    Future<void> openLevels(WidgetTester tester) async {
      await tester.tap(levelButton);
      await tester.pumpAndSettle();
    }

    testWidgets('can be changed, and is written down as the choice of the reader', (tester) async {
      final container = await openApp(tester, content..publish(twoLevels(content)));
      await openLevels(tester);
      expect(find.byType(SelectBox), findsNWidgets(2));
      expect(find.text('Günlük olaylar.'), findsOneWidget);
      expect(tester.widget<SelectBox>(find.widgetWithText(SelectBox, 'Başlangıç')).selected, isTrue);
      await tester.tap(find.text('Temel'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectBox), findsNothing);
      expect(rowIn(tester, 'Harder').order, 1);
      expect(find.text('First'), findsNothing);
      final database = container.read(databaseProvider);
      final event = (await database.select(database.events).get()).last;
      expect(event.type, EventType.levelChanged);
      expect(event.payload, const LevelChanged(from: 'A1', to: 'A2', reason: LevelChangeReason.manual).payload);
    });

    testWidgets('is a button of its own beside the title for a screen reader', (tester) async {
      await openApp(tester, content..publish(twoLevels(content)));
      expect(
        tester.getSemantics(levelButton),
        isSemantics(label: 'Seviye A1, değiştir', isButton: true, isHeader: false, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.descendant(of: find.byType(TitledPage), matching: find.text('Kütüphane'))),
        isSemantics(label: 'Kütüphane', isHeader: true, isButton: false),
      );
    });

    testWidgets('stays without a trace when the same one is chosen', (tester) async {
      final container = await openApp(tester, content..publish(twoLevels(content)));
      await openLevels(tester);
      await tester.tap(find.text('Başlangıç'));
      await tester.pumpAndSettle();
      final database = container.read(databaseProvider);
      expect(await database.select(database.events).get(), hasLength(1), reason: 'only the welcome');
    });

    testWidgets('of which nothing is published says that stories are coming', (tester) async {
      final container = appContainer(content..publish(content.stories(1)));
      await welcome(container, level: 'B1');
      await prepare(container);
      await tester.pumpWidget(appIn(container));
      await tester.pumpAndSettle();
      expect(find.text('Bu seviyede henüz hikâye yok'), findsOneWidget);
      expect(find.text('Yakında eklenecek.'), findsOneWidget);
    });
  });

  group('a tap on a story', () {
    ReaderScreen? reader(WidgetTester tester) =>
        find.byType(ReaderScreen).evaluate().isEmpty ? null : tester.widget(find.byType(ReaderScreen));

    testWidgets('opens it at once when it is on the phone', (tester) async {
      final seed = seedFrom(content, content.stories(1));
      content.broken = DioExceptionType.connectionError;
      await openApp(tester, content, seed: seed);
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryReady>());
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect((reader(tester)?.storyId, reader(tester)?.fromStart), ('story-1', false));
      expect(tabs, findsNothing);
    });

    testWidgets('fetches it first when it is not, and shows that', (tester) async {
      await openApp(tester, content..publish(content.stories(1)));
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryNotDownloaded>());
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryDownloading>());
      expect(reader(tester), isNull);
      answer.complete();
      await tester.pumpAndSettle();
      expect(reader(tester)?.storyId, 'story-1');
    });

    testWidgets('opens the one that was tapped last', (tester) async {
      useLongPhone(tester);
      final container = await openApp(tester, content..publish(twoLevels(content)));
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(rowOf('First'));
      await tester.pump();
      await tester.tap(rowOf('Second'));
      await tester.pumpAndSettle();
      expect(container.read(storyDownloadsProvider).keys, {'story-1', 'story-2'});
      answer.complete();
      await tester.pumpAndSettle();
      expect(reader(tester)?.storyId, 'story-2');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(rowIn(tester, 'First').status, isA<StoryReady>(), reason: 'it has arrived all the same');
    });

    testWidgets('stops a story that is on its way, without a word', (tester) async {
      final semantics = tester.ensureSemantics();
      final container = await openApp(tester, content..publish(content.stories(1)));
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryDownloading>());
      expect(
        tester.getSemantics(rowOf('The Wrong Bus')).label,
        contains('İndiriliyor. Durdurmak için dokun.'),
        reason: 'a screen reader says what a tap does now',
      );
      // Not the second half of a double tap: the reader has looked at it for a while.
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryNotDownloaded>());
      expect(container.read(storyDownloadsProvider), isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      answer.complete();
      await tester.pumpAndSettle();
      expect(reader(tester), isNull);
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryNotDownloaded>(), reason: 'nothing came after all');
      // The next tap brings it as if nothing had been.
      content.hold = null;
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(reader(tester)?.storyId, 'story-1');
      semantics.dispose();
    });

    testWidgets('twice in a row is one tap: the second does not stop what the first began', (tester) async {
      await openApp(tester, content..publish(content.stories(1)));
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryDownloading>());
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryDownloading>());
      answer.complete();
      await tester.pumpAndSettle();
      expect(reader(tester)?.storyId, 'story-1');
    });

    for (final (name, leave) in [
      ('to another tab', (WidgetTester tester) => tester.tap(find.byIcon(Icons.insights_rounded))),
      ('to the levels', (WidgetTester tester) => tester.tap(levelButton)),
      ('to the options of a story', (WidgetTester tester) => tester.longPress(rowOf('The Wrong Bus'))),
    ]) {
      testWidgets('does not pull a reader back who has turned $name', (tester) async {
        await openApp(tester, content..publish(content.stories(1)));
        final answer = Completer<void>();
        content.hold = answer.future;
        await tester.tap(rowOf('The Wrong Bus'));
        await tester.pump();
        await leave(tester);
        await tester.pumpAndSettle();
        answer.complete();
        await tester.pumpAndSettle();
        expect(reader(tester), isNull);
      });
    }

    testWidgets('says why it cannot be fetched, and the story stays where it was', (tester) async {
      final files = MemoryFiles();
      final disk = Disk();
      await openApp(tester, content..publish(content.stories(1)), files: files, disk: disk);
      Future<void> expectReason(String reason) async {
        await tester.tap(rowOf('The Wrong Bus'));
        await tester.pumpAndSettle();
        expect(find.text(reason), findsOneWidget);
        expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryNotDownloaded>());
        expect(reader(tester), isNull);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      }

      content.broken = DioExceptionType.connectionError;
      await expectReason('Bu hikâyeyi okumak için internete bağlan.');
      content.broken = DioExceptionType.receiveTimeout;
      await expectReason('Hikâye indirilemedi. Yeniden dene.');
      content.broken = null;
      files.full = true;
      await expectReason('Hikâye indirilemedi. Telefonda yer aç.');
      files.full = false;
      disk.full = true;
      await expectReason('Hikâye indirilemedi. Telefonda yer aç.');
      disk.full = false;
      content.files.removeWhere((path, _) => path.contains('story-1'));
      await expectReason('Hikâye indirilemedi. Yeniden dene.');
    });

    testWidgets('finds out that there is a connection again', (tester) async {
      await openApp(tester, content..publish(content.stories(1)));
      content.broken = DioExceptionType.connectionError;
      await pullDown(tester);
      expect(find.text(offline), findsOneWidget);
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryUnavailable>());
      content.broken = null;
      await tester.tap(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
      expect(reader(tester)?.storyId, 'story-1');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(offline), findsNothing);
    });
  });

  group('the options of a story', () {
    Future<void> openOptions(WidgetTester tester) async {
      await tester.longPress(rowOf('The Wrong Bus'));
      await tester.pumpAndSettle();
    }

    testWidgets('begin it anew when it was left half way', (tester) async {
      final container = await openApp(tester, content..publish(content.stories(1)));
      await openOptions(tester);
      expect(find.text('Baştan başla'), findsNothing);
      await tester.binding.handlePopRoute();
      await write(tester, container, const SentenceFinished('story-1', sentence: 0, mode: ReadingMode.listen));
      await openOptions(tester);
      await tester.tap(find.text('Baştan başla'));
      await tester.pumpAndSettle();
      final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
      expect((reader.storyId, reader.fromStart), ('story-1', true));
    });

    testWidgets('remove it from the phone and keep what the reader did', (tester) async {
      final files = MemoryFiles();
      final seed = seedFrom(content, content.stories(1));
      final container = await openApp(tester, content, files: files, seed: seed);
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      expect(files.contents, isNotEmpty);
      await openOptions(tester);
      await tester.tap(find.text('İndirileni sil'));
      await tester.pumpAndSettle();
      expect(files.contents, isEmpty);
      final row = rowIn(tester, 'The Wrong Bus');
      expect(row.status, isA<StoryNotDownloaded>());
      expect(row.read, isNotNull);
      await openOptions(tester);
      expect(find.text('İndirileni sil'), findsNothing);
    });

    testWidgets('say that it was removed', (tester) async {
      await openApp(tester, content, seed: seedFrom(content, content.stories(1)));
      await openOptions(tester);
      await tester.tap(find.text('İndirileni sil'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SnackBar, 'İndirilen silindi.'), findsOneWidget);
    });

    testWidgets('say so when it cannot be removed, and the story stays on the phone', (tester) async {
      final files = MemoryFiles();
      final disk = Disk();
      await openApp(tester, content, files: files, disk: disk, seed: seedFrom(content, content.stories(1)));
      await openOptions(tester);
      disk.full = true;
      await tester.tap(find.text('İndirileni sil'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SnackBar, 'Hikâye silinemedi. Yeniden dene.'), findsOneWidget);
      expect(files.contents, isNotEmpty);
      expect(rowIn(tester, 'The Wrong Bus').status, isA<StoryReady>());
      // It can be tried again.
      disk.full = false;
      await openOptions(tester);
      await tester.tap(find.text('İndirileni sil'));
      await tester.pumpAndSettle();
      expect(files.contents, isEmpty);
    });

    testWidgets('show its new words, also when they have to be fetched', (tester) async {
      await openApp(tester, content..publish(content.stories(1)));
      await openOptions(tester);
      content.broken = DioExceptionType.connectionError;
      await tester.tap(find.text('Kelimeleri gör'));
      await tester.pumpAndSettle();
      expect(find.text('Kelimeler yüklenemedi'), findsOneWidget);
      content.broken = null;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni kelimeler'), findsOneWidget);
      for (final text in ['get', 'almak; ulaşmak', 'bus', 'otobüs']) {
        expect(find.text(text), findsOneWidget);
      }
    });
  });

  group('without a new catalog', () {
    testWidgets('and without a connection the list stays and says so, until there is one again', (tester) async {
      await openApp(tester, content..publish(catalog()));
      for (final type in [DioExceptionType.connectionError, DioExceptionType.receiveTimeout]) {
        content.broken = type;
        await pullDown(tester);
        expect(find.text(offline), findsOneWidget);
        expect(find.byType(StoryRow), findsWidgets);
        content.broken = null;
        await pullDown(tester);
        expect(find.text(offline), findsNothing);
      }
    });

    testWidgets('a broken file is no news for the reader', (tester) async {
      await openApp(tester, content..publish(catalog()));
      content.publish(catalog((json) => json['version'] = 9), sha: '0' * 64);
      await pullDown(tester);
      expect(find.byType(StoryRow), findsWidgets);
      expect(find.text(offline), findsNothing);
    });

    testWidgets('one that is too new asks for an update of the app', (tester) async {
      await openApp(tester, content..publish(catalog(), schema: publishedSchema + 1));
      expect(find.text(update), findsOneWidget);
      expect(find.text('Yeniden dene'), findsNothing);

      content.publish(catalog());
      await pullDown(tester);
      content.publish(catalog(), schema: publishedSchema + 1);
      await pullDown(tester);
      expect(find.text(update), findsOneWidget);
      expect(find.byType(StoryRow), findsWidgets);
    });

    testWidgets('the first one is waited for and then shown', (tester) async {
      final answer = Completer<void>();
      content
        ..publish(catalog())
        ..hold = answer.future;
      await openApp(tester, content);
      expect(find.bySemanticsLabel('Hikâyeler yükleniyor'), findsOneWidget);
      expect(find.byType(StateMessage), findsNothing);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(StoryRow), findsWidgets);
    });

    testWidgets('and without a connection there is a way to try again', (tester) async {
      content
        ..publish(catalog())
        ..broken = DioExceptionType.connectionError;
      await openApp(tester, content);
      expect(find.text('Hikâyeler yüklenemedi'), findsOneWidget);
      expect(find.text('İnternet bağlantını denetleyip yeniden dene.'), findsOneWidget);
      content.broken = null;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.byType(StoryRow), findsWidgets);
    });

    testWidgets('and without room on the phone it says what to do', (tester) async {
      final disk = Disk();
      content
        ..publish(catalog())
        ..broken = DioExceptionType.connectionError;
      await openApp(tester, content, disk: disk);
      content.broken = null;
      disk.full = true;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text('Telefonda yer açıp yeniden dene.'), findsOneWidget);
      disk.full = false;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.byType(StoryRow), findsWidgets);
    });
  });

  testWidgets('a database that cannot be read is said, not hidden', (tester) async {
    final container = appContainer(content..publish(catalog()));
    await welcome(container);
    await prepare(container);
    await container.read(databaseProvider).customStatement('DROP TABLE stories');
    await tester.pumpWidget(appIn(container));
    await tester.pumpAndSettle();
    expect(find.text('Uygulamayı kapatıp yeniden aç.'), findsOneWidget);
  });

  group('is a good screen', () {
    testOnPhones('with stories in every state', (tester) async {
      final files = MemoryFiles();
      final catalog = twoLevels(content);
      final container = await openApp(tester, content, files: files, seed: seedFrom(content, catalog));
      await write(tester, container, const ActiveTime(seconds: 270, screen: ActiveScreen.reader));
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      await write(tester, container, const StoryOpened('story-2'));
      await write(tester, container, const SentenceFinished('story-2', sentence: 0, mode: ReadingMode.listen));
      await expectGoodScreen(tester, container, 'library');
    }, isWide: true);

    testOnPhones('with more than one unit', (tester) async {
      final container = await openApp(tester, content, seed: seedFrom(content, threeUnits(content)));
      await write(tester, container, const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
      await write(tester, container, const StoryCompleted('story-2', mode: ReadingMode.listen, seconds: 60));
      await expectGoodScreen(tester, container, 'library_units');
    }, isWide: true);

    testOnPhones('without a connection', (tester) async {
      final container = await openApp(tester, content..publish(twoLevels(content)));
      content.broken = DioExceptionType.connectionError;
      await pullDown(tester);
      await expectGoodScreen(tester, container, 'library_offline');
    }, isWide: true);

    testOnPhones('with nothing to show', (tester) async {
      content.broken = DioExceptionType.connectionError;
      final container = await openApp(tester, content);
      await expectGoodScreen(tester, container, 'library_failed');
    }, isWide: true);

    testOnPhones('with its sheets', (tester) async {
      final container = await openApp(tester, content, seed: seedFrom(content, twoLevels(content)));
      await tester.tap(levelButton);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'library_levels');
      await tester.binding.handlePopRoute();
      await write(tester, container, const SentenceFinished('story-1', sentence: 0, mode: ReadingMode.listen));
      await tester.longPress(find.byType(StoryRow).first);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'library_options');
      await tester.tap(find.text('Kelimeleri gör'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'library_words');
    });
  });

  testWidgets('its first picture has no sign of waiting', (tester) async {
    final container = appContainer(content, seed: seedFrom(content, content.stories(1)));
    await welcome(container);
    await prepare(container);
    await tester.pumpWidget(appIn(container));
    for (var i = 0; i < 10; i++) {
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(StoryRow), findsWidgets);
    await tester.pumpAndSettle();
  });
}
