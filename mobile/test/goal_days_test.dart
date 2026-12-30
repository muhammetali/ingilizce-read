import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/today.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the streak', () {
    const today = LocalDay.stored('2027-03-02');

    /// The minutes read on the days up to today, today last; the goal is ten minutes.
    int streak(List<int> minutes) => GoalDays(
      today: today,
      read: {
        for (final (index, read) in minutes.indexed) today.plus(index + 1 - minutes.length): Duration(minutes: read),
      },
      chosen: {today.plus(-100): 10},
    ).streak;

    for (final (description, minutes, days) in [
      ('is nothing at first', <int>[], 0),
      ('begins with the first day', [10], 1),
      ('is not begun by a day below the goal', [9], 0),
      ('counts the days in a row, over the end of a month', [10, 12, 30, 10], 4),
      ('ends with yesterday while the goal of today is open', [10, 10, 10, 3], 3),
      ('ends with yesterday when nothing was read today', [10, 10, 0], 2),
      ('begins anew after a day without reading', [10, 10, 0, 10], 1),
      ('begins anew after a day below the goal', [10, 10, 9, 10, 10], 2),
      ('is over when yesterday was missed and today is open', [10, 10, 0, 9], 0),
    ]) {
      test(description, () => expect(streak(minutes), days));
    }

    test('measures each day by the goal that stood then', () {
      final days = GoalDays(
        today: today,
        read: {
          today.plus(-3): const Duration(minutes: 5),
          today.plus(-2): const Duration(minutes: 5),
          today.plus(-1): const Duration(minutes: 20),
          today: const Duration(minutes: 19),
        },
        chosen: {today.plus(-9): 5, today.plus(-2): 10, today.plus(-1): 20},
      );
      expect([for (final day in days.week) days.isReached(day)], [false, false, false, true, false, true, false]);
      expect(days.streak, 1);
    });
  });

  group('the phone', () {
    late ProviderContainer container;
    late EventLog log;
    final now = clock.now();
    setUp(() {
      container = appContainer(FakeContent());
      log = container.read(eventLogProvider);
      container.listen(goalDaysProvider, (_, _) {});
    });

    Future<void> write(ProgressEvent event, {int daysAgo = 0}) => withClock(
      Clock.fixed(DateTime(now.year, now.month, now.day - daysAgo, now.hour, now.minute)),
      () => log.append(event),
    );
    Future<void> read(int minutes, {int daysAgo = 0}) => write(
      ActiveTime(seconds: minutes * 60, screen: ActiveScreen.reader),
      daysAgo: daysAgo,
    );
    Future<GoalDays> days() async {
      await pumpEventQueue();
      return container.read(goalDaysProvider).requireValue;
    }

    test('knows the days and the goals from the events', () async {
      await write(const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 5), daysAgo: 3);
      await read(5, daysAgo: 3);
      await read(4, daysAgo: 2);
      await read(1, daysAgo: 2);
      await write(const DailyGoalChanged(minutes: 20), daysAgo: 1);
      // Changed their mind on the same day.
      await write(const DailyGoalChanged(minutes: 10), daysAgo: 1);
      await read(10, daysAgo: 1);
      expect((await days()).streak, 3);
      await read(9);
      expect((await days()).streak, 3);
      await read(1);
      expect((await days()).streak, 4);
    });

    test('whose clock was wrong for a while still knows what was read today', () async {
      await write(const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 5), daysAgo: 1);
      await read(5, daysAgo: 1);
      await read(30, daysAgo: -40);
      await write(const DailyGoalChanged(minutes: 15), daysAgo: -40);
      await read(2);
      final seen = await days();
      expect(container.read(todayProvider).value?.activeSeconds, 120);
      expect(seen.readToday, const Duration(minutes: 2));
      expect(seen.streak, 1);
      // The choice itself was meant, whatever day the phone took it for.
      expect(seen.goalOn(seen.today), 15);
    });

    group('has news', () {
      Future<bool> news() async {
        await pumpEventQueue();
        return container.read(goalNewsProvider.notifier).take();
      }

      setUp(() async {
        container.listen(goalNewsProvider, (_, _) {});
        await write(const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10), daysAgo: 1);
      });

      test('once, when the goal is reached', () async {
        await read(9);
        expect(await news(), isFalse);
        await read(1);
        expect(await news(), isTrue);
        expect(await news(), isFalse);
        await read(5);
        expect(await news(), isFalse);
      });

      test('not of a goal that was made lower', () async {
        await read(6);
        expect(await news(), isFalse);
        await write(const DailyGoalChanged(minutes: 5));
        expect(await news(), isFalse);
      });

      test('not of what was read before the app was opened', () async {
        await read(12);
        container.invalidate(goalNewsProvider);
        container.invalidate(daysProvider);
        expect(await news(), isFalse);
      });
    });
  });
}
