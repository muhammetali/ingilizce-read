import 'dart:async';
import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/asked_again.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/features/library/presentation/library_story_row.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const minute = Duration(minutes: 1);
  late DateTime now;
  late FakeContent server;
  late ProviderContainer container;

  /// The app is put behind another one, or the phone is locked, and the reader comes back [after] that long.
  void comeBack({required Duration after}) {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(after);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      binding.handleAppLifecycleStateChanged(state);
    }
  }

  void settings(Json json) => server.files[configPath] = utf8.encode(jsonEncode(json));

  group('what is asked of the server when the app starts', () {
    /// With the app open at noon.
    void testAsking(String description, Future<void> Function() body) => test(description, () async {
      now = DateTime(2027, 3, 2, 12);
      server = FakeContent()..publish(catalog());
      settings(const RemoteConfig().toJson());
      await withClock(Clock(() => now), () async {
        container = appContainer(server);
        await prepare(container);
        await body();
      });
    });

    /// As the app does when its first picture is there: the settings are asked for, and the library asks for the
    /// catalog.
    void start() {
      askServer(container);
      container.listen(catalogSyncProvider, (_, _) {});
    }

    /// Why each of the two had no answer the last time.
    Future<(Failure?, Failure?)> answers() async {
      await pumpEventQueue();
      return (await container.read(remoteConfigSyncProvider.future), await container.read(catalogSyncProvider.future));
    }

    /// How often each of the two got through to the server.
    (int, int) asked() => (
      server.asked.where((path) => path == configPath).length,
      server.asked.where((path) => path == catalogPointerPath(course)).length,
    );

    testAsking('is asked again when the reader comes back and the answer is an hour old', () async {
      start();
      expect(await answers(), (null, null));
      expect(asked(), (1, 1));

      comeBack(after: answerHolds - minute);
      expect(await answers(), (null, null));
      expect(asked(), (1, 1), reason: 'the answer still holds');

      settings({...const RemoteConfig().toJson(), 'review_daily_limit': 50});
      server.publish(catalog((json) => json['version'] = 2));
      comeBack(after: minute);
      expect(await answers(), (null, null));
      expect(asked(), (2, 2));
      // What the server says now holds at once.
      await pumpEventQueue();
      expect(container.read(remoteConfigProvider).reviewDailyLimit, 50);
      expect(server.manifestsRead, 2);
    });

    testAsking('is not asked while the app stays in front', () async {
      start();
      await answers();
      now = now.add(answerHolds * 5);
      expect(await answers(), (null, null));
      expect(asked(), (1, 1));
    });

    testAsking('is asked again at the next return when there was no answer, however soon that is', () async {
      server.broken = DioExceptionType.connectionError;
      start();
      final (noSettings, noCatalog) = await answers();
      expect(noSettings, isA<OfflineFailure>());
      expect(noCatalog, isA<OfflineFailure>());

      server.broken = null;
      comeBack(after: minute);
      expect(await answers(), (null, null));
      expect(asked(), (1, 1));

      // The hour counts from the answer on.
      comeBack(after: answerHolds - minute);
      expect(await answers(), (null, null));
      expect(asked(), (1, 1));
      comeBack(after: minute);
      expect(await answers(), (null, null));
      expect(asked(), (2, 2));
    });

    testAsking(
      'is asked again when the clock of the phone was set back: the answer is not from a time to come',
      () async {
        start();
        await answers();
        comeBack(after: -answerHolds * 3);
        expect(await answers(), (null, null));
        expect(asked(), (2, 2));
      },
    );

    testAsking('is not asked a second time while the first question has no answer yet', () async {
      final answer = Completer<void>();
      server.hold = answer.future;
      start();
      await pumpEventQueue();
      expect(server.waiting, 2);

      comeBack(after: answerHolds * 2);
      await pumpEventQueue();
      comeBack(after: answerHolds * 2);
      await pumpEventQueue();
      expect(server.waiting, 2);

      answer.complete();
      expect(await answers(), (null, null));
      expect(asked(), (1, 1));
    });
  });

  group('a reader who comes back after an hour', () {
    testWidgets('finds in the library what was published in between', (tester) async {
      now = DateTime(2027, 3, 2, 12);
      server = FakeContent();
      await withClock(Clock(() => now), () async {
        await openApp(tester, server..publish(server.stories(1)));
        final before = tester.widgetList(find.byType(LibraryStoryRow)).length;

        server.publish(server.stories(2));
        comeBack(after: answerHolds);
        await tester.pumpAndSettle();
        expect(tester.widgetList(find.byType(LibraryStoryRow)), hasLength(before + 1));
      });
    });

    testWidgets('goes on with the story that was open, also when it has left the catalog', (tester) async {
      now = DateTime(2027, 3, 2, 12);
      server = FakeContent();
      await withClock(Clock(() => now), () async {
        final container = await openApp(tester, server..publish(server.stories(2)));
        final brought = container.read(storyOpenerProvider).bring('story-1');
        await tester.pumpAndSettle();
        await brought;
        unawaited(container.read(routerProvider).push(Paths.toReader('story-1')));
        await tester.pumpAndSettle();
        expect(find.text('Deniz otobüse biner.'), findsOneWidget);

        // Only the second story is still offered.
        final offered = server.stories(2);
        (offered['stories']! as List<Object?>).removeWhere((story) => (story! as Json)['id'] == 'story-1');
        ((offered['units']! as List<Object?>).single! as Json)['stories'] = ['story-2'];
        server.publish(offered);
        comeBack(after: answerHolds);
        await tester.pumpAndSettle();
        expect(await container.read(catalogSyncProvider.future), isNull);
        expect(server.manifestsRead, 2);
        expect(tester.takeException(), isNull);
        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(find.text('Deniz otobüse biner.'), findsOneWidget);
      });
    });
  });
}
