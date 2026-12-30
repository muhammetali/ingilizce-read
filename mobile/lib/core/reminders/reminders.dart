import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/device/phone_notifications.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/reminders/reminder_times.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

/// Whether the phone lets the app remind. Only the phone knows it, and the reader can change it there at any time.
class ReminderPermission extends AsyncNotifier<bool> {
  @override
  Future<bool> build() {
    final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
    ref.onDispose(lifecycle.dispose);
    return ref.watch(phoneNotificationsProvider).areAllowed();
  }

  /// Lets the phone ask the reader for it, and ends when the answer is known here.
  Future<void> ask() async {
    await ref.read(phoneNotificationsProvider).ask();
    ref.invalidateSelf();
    await future;
  }
}

/// When the phone does not answer, it is asked again as soon as the reader comes back to the app.
final reminderPermissionProvider = AsyncNotifierProvider<ReminderPermission, bool>(
  ReminderPermission.new,
  retry: (_, _) => null,
);

/// The daily reminder: it is on when the reader wants it and the phone agrees. When only the phone does not, it is
/// blocked, and goes on by itself as soon as the reader allows it there.
typedef Reminder = ({ClockTime time, bool isOn, bool isBlocked});

final reminderProvider = Provider<Reminder>((ref) {
  final (isWanted, time) = ref.watch(
    preferencesProvider.select((preferences) => (preferences.wantsReminder, preferences.reminderTime)),
  );
  final isAllowed = ref.watch(reminderPermissionProvider).value;
  return (time: time, isOn: isWanted && isAllowed == true, isBlocked: isWanted && isAllowed == false);
});

/// Keeps what the phone will show as it has to be, for as long as anyone watches this.
final remindersProvider = Provider<void>((ref) {
  // The days that the phone knows begin anew with every opening of the app.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  final isDoneToday = ref.watch(goalDaysProvider.select((days) => days.value?.isReached(LocalDay.of(clock.now()))));
  final isKnown = ref.watch(reminderPermissionProvider.select((allowed) => allowed.hasValue));
  // Until everything is known, what was arranged before holds.
  if (isDoneToday == null || !isKnown) return;
  final (:time, :isOn, isBlocked: _) = ref.watch(reminderProvider);
  ref
      .watch(_arrangementsProvider)
      .make(isOn ? reminderTimes(time, now: clock.now(), isDoneToday: isDoneToday) : const []);
});

final _arrangementsProvider = Provider((ref) => _Arrangements(ref.watch(phoneNotificationsProvider)));

/// Tells the phone one thing after the other: each arrangement takes the place of the one before.
class _Arrangements {
  _Arrangements(this._phone);

  final PhoneNotifications _phone;
  Future<void> _last = Future.value();

  void make(List<DateTime> times) {
    final texts = _textsOutsideTheApp();
    _last = _last.then((_) => attempt(_phone.showAt(times, text: texts.reminder_text, name: texts.reminder_title)));
  }
}

/// In the language that the app chooses for its screens, too.
AppLocalizations _textsOutsideTheApp() => lookupAppLocalizations(
  basicLocaleListResolution(WidgetsBinding.instance.platformDispatcher.locales, AppLocalizations.supportedLocales),
);
