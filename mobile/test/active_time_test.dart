import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/active_time.dart';
import 'package:litline/core/progress/progress_event.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  void meter(String name, void Function(ActiveTimeMeter meter, void Function(int seconds) wait) body) => test(
    name,
    () => fakeAsync((time) => body(ActiveTimeMeter(), (seconds) => time.elapse(Duration(seconds: seconds)))),
  );

  group('counts', () {
    meter('as long as there is sound', (meter, wait) {
      meter.sound(on: true);
      wait(300);
      expect(meter.take(), 300);
    });

    meter('for thirty seconds after the last touch', (meter, wait) {
      wait(20);
      meter.touch();
      wait(200);
      expect(meter.take(), 50);
      wait(200);
      expect(meter.take(), 0);
      meter.touch();
      wait(10);
      expect(meter.take(), 10);
    });

    meter('for thirty seconds after the sound', (meter, wait) {
      meter.sound(on: true);
      wait(100);
      meter.sound(on: false);
      wait(100);
      expect(meter.take(), 130);
    });

    meter('nothing while the app is away', (meter, wait) {
      wait(5);
      expect(meter.take(), 5);
      wait(1000);
      meter.resume();
      wait(7);
      expect(meter.take(), 7);
    });

    test('every part of a second in the end', () {
      fakeAsync((time) {
        final meter = ActiveTimeMeter();
        var seconds = 0;
        for (var i = 0; i < 10; i++) {
          time.elapse(const Duration(milliseconds: 1500));
          seconds += meter.take();
        }
        expect(seconds, 15);
      });
    });
  });

  meter('knows the time since its beginning, whatever was taken', (meter, wait) {
    meter.sound(on: true);
    wait(40);
    meter.take();
    wait(5);
    expect(meter.total, const Duration(seconds: 45));
    expect(meter.take(), 5);
    expect(meter.total, const Duration(seconds: 45));
  });

  group('a screen', () {
    late ProviderContainer container;
    late AppDatabase database;
    setUp(() {
      container = appContainer(FakeContent());
      database = container.read(databaseProvider);
    });

    Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Directionality(textDirection: TextDirection.ltr, child: child),
      ),
    );

    Future<List<Map<String, Object?>>> written() async => [
      for (final event in await database.select(database.events).get())
        if (event.type == EventType.activeTime) event.payload,
    ];

    testWidgets('writes its time down when it goes', (tester) async {
      final sound = ValueNotifier(true);
      addTearDown(sound.dispose);
      await show(tester, ActiveTimeScope(screen: ActiveScreen.reader, sound: sound, child: const SizedBox.expand()));
      await tester.pump(const Duration(seconds: 90));
      await show(tester, const SizedBox());
      await tester.pumpAndSettle();
      expect(await written(), [
        {'seconds': 90, 'screen': 'reader'},
      ]);
    });

    testWidgets('writes it when the app is left, and goes on when it is back', (tester) async {
      await show(tester, const ActiveTimeScope(screen: ActiveScreen.quiz, child: SizedBox.expand()));
      await tester.pump(const Duration(seconds: 10));
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 5));
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 20));
      await tester.tapAt(const Offset(100, 100));
      await tester.pump(const Duration(seconds: 100));
      await show(tester, const SizedBox());
      await tester.pumpAndSettle();
      expect(await written(), [
        {'seconds': 10, 'screen': 'quiz'},
        {'seconds': 50, 'screen': 'quiz'},
      ]);
    });
  });
}
