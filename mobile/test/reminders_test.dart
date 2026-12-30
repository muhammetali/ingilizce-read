import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/reminders/reminders.dart';
import 'package:litline/core/settings/preferences.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late FakeDevice device;
  late FakeNotifications phone;
  late ProviderContainer container;

  /// With the app open at noon on a day in March, for a reader with a goal of ten minutes.
  void testReminders(String description, Future<void> Function() body) => test(description, () async {
    now = DateTime(2027, 3, 2, 12);
    device = FakeDevice();
    phone = device.notifications;
    await withClock(Clock(() => now), () async {
      container = appContainer(FakeContent(), device: device);
      await welcome(container);
      await prepare(container);
      await body();
    });
  });

  Future<void> open() async {
    keepReminding(container);
    await pumpEventQueue();
  }

  Future<void> choose<T extends Object>(Choice<T> choice, T value) async {
    await container.read(preferencesStoreProvider).choose(choice, value);
    await pumpEventQueue();
  }

  Future<void> read({required int minutes}) async {
    await container
        .read(eventLogProvider)
        .append(ActiveTime(seconds: 60 * minutes, screen: ActiveScreen.reader, storyId: 'story'));
    await pumpEventQueue();
  }

  Future<void> leaveAndComeBack(DateTime later) async {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    now = later;
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await pumpEventQueue();
  }

  testReminders('nobody is reminded or asked without having wished for it', () async {
    phone.isAllowed = true;
    await open();
    expect(phone.times, isEmpty);
    expect(phone.timesAsked, 0);
  });

  testReminders('whoever wants it is reminded every evening, in the words of the plan', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    await open();
    expect(phone.times.take(2), [DateTime(2027, 3, 2, 20), DateTime(2027, 3, 3, 20)]);
    expect((phone.text, phone.name), ('Bugünkü hikâyen hazır.', 'Hatırlatma'));
  });

  testReminders('a change holds at once', () async {
    phone.isAllowed = true;
    await open();
    await choose(Choice.reminder, true);
    expect(phone.times.first, DateTime(2027, 3, 2, 20));
    await choose(Choice.reminderTime, ClockTime(hour: 8, minute: 30));
    expect(phone.times.first, DateTime(2027, 3, 3, 8, 30));
    await choose(Choice.reminder, false);
    expect(phone.times, isEmpty);
  });

  testReminders('the day on which the goal is reached stays quiet', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    await open();
    await read(minutes: 9);
    expect(phone.times.first, DateTime(2027, 3, 2, 20));
    await read(minutes: 1);
    expect(phone.times.first, DateTime(2027, 3, 3, 20));
  });

  testReminders('the next day is reminded again, for as long as the app is opened now and then', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    await open();
    await read(minutes: 10);
    final last = phone.times.last;
    await leaveAndComeBack(DateTime(2027, 3, 3, 9));
    expect(phone.times.first, DateTime(2027, 3, 3, 20));
    expect(phone.times.last.isAfter(last), isTrue);
  });

  testReminders('without the permission of the phone the wish stays, and holds once it is given', () async {
    await choose(Choice.reminder, true);
    await open();
    expect(phone.times, isEmpty);
    expect(container.read(reminderProvider), (time: '20:00', isOn: false, isBlocked: true));
    phone.isAllowed = true;
    await leaveAndComeBack(DateTime(2027, 3, 2, 13));
    expect(phone.times.first, DateTime(2027, 3, 2, 20));
    phone.isAllowed = false;
    await leaveAndComeBack(DateTime(2027, 3, 2, 14));
    expect(phone.times, isEmpty);
  });

  testReminders('what was arranged stays while the phone has not said what it allows', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    phone.answer = Completer();
    await open();
    expect(phone.arrangements, 0);
    phone.answer!.complete();
    await pumpEventQueue();
    expect(phone.times, isNotEmpty);
  });

  testReminders('a slow phone ends with the last wish', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    phone.work = Completer();
    await open();
    await choose(Choice.reminderTime, ClockTime(hour: 21, minute: 0));
    expect(phone.arrangements, 1);
    phone.work!.complete();
    await pumpEventQueue();
    expect(phone.arrangements, 2);
    expect(phone.times.first, DateTime(2027, 3, 2, 21));
  });

  testReminders('a phone that fails once is told again', () async {
    phone.isAllowed = true;
    await choose(Choice.reminder, true);
    phone.isBroken = true;
    await open();
    expect(phone.arrangements, 1);
    expect(phone.times, isEmpty);
    phone.isBroken = false;
    await leaveAndComeBack(DateTime(2027, 3, 2, 13));
    expect(phone.times.first, DateTime(2027, 3, 2, 20));
  });
}
