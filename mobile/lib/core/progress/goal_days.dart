import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/daily_goal.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/progress/today.dart';

/// On which days the reader reached the daily goal. Each day is measured by the goal that stood at its end.
@immutable
class GoalDays {
  const GoalDays({required this.today, required this.read, required this.chosen});

  final LocalDay today;

  /// How long the reader was active on a day.
  final Map<LocalDay, Duration> read;

  /// The minutes that were chosen last on a day.
  final Map<LocalDay, int> chosen;

  Duration get readToday => read[today] ?? Duration.zero;

  int goalOn(LocalDay day) {
    LocalDay? latest;
    for (final candidate in chosen.keys) {
      if (!candidate.isAfter(day) && (latest == null || candidate.isAfter(latest))) latest = candidate;
    }
    return chosen[latest] ?? DailyGoal.standard;
  }

  bool isReached(LocalDay day) => (read[day] ?? Duration.zero) >= Duration(minutes: goalOn(day));

  /// How much of the goal of a day was reached, from 0 to 1.
  double partOn(LocalDay day) =>
      ((read[day] ?? Duration.zero).inSeconds / Duration(minutes: goalOn(day)).inSeconds).clamp(0, 1);

  /// How many days in a row it was reached. While today is still open, up to yesterday.
  int get streak {
    var day = isReached(today) ? today : today.plus(-1);
    var days = 0;
    for (; isReached(day); day = day.plus(-1)) {
      days++;
    }
    return days;
  }

  /// The last seven days; today is the last of them.
  List<LocalDay> get week => [for (var ago = 6; ago >= 0; ago--) today.plus(-ago)];

  /// Whether the reader has reached the goal of today by reading since [before], not by choosing a lower one.
  bool isReachedSince(GoalDays before) =>
      isReached(today) && !before.isReached(today) && before.goalOn(today) == goalOn(today);
}

final _chosenGoalsProvider = queryProvider<Map<LocalDay, int>>((ref) {
  final database = ref.watch(databaseProvider);
  final query = database.select(database.events)
    ..where(
      (event) =>
          event.type.isInValues([EventType.onboardingCompleted, EventType.dailyGoalChanged]) &
          event.course.equals(ref.watch(envProvider).course),
    )
    ..orderBy([(event) => OrderingTerm(expression: event.id)]);
  return query.watch().map(
    (events) => {
      for (final event in events)
        event.localDay: ?switch (ProgressEvent.read(event.type, payload: event.payload)) {
          OnboardingCompleted(:final dailyGoalMinutes) => dailyGoalMinutes,
          DailyGoalChanged(:final minutes) => minutes,
          _ => null,
        },
    },
  );
});

final goalDaysProvider = Provider<AsyncValue<GoalDays>>((ref) {
  final goal = ref.watch(readerProfileProvider.select((profile) => profile.dailyGoalMinutes));
  return fromBoth(
    ref.watch(daysProvider),
    ref.watch(_chosenGoalsProvider),
    (days, chosen) => GoalDays(
      today: days.today,
      read: {for (final day in days.done.values) day.localDay: Duration(seconds: day.activeSeconds)},
      // What was chosen last counts now, whatever the clock of the phone said then.
      chosen: {...chosen, days.today: goal},
    ),
  );
});

/// Asks the phone again, after it could not say.
void readGoalDaysAgain(WidgetRef ref) => ref
  ..invalidate(daysProvider)
  ..invalidate(_chosenGoalsProvider);

/// Whether the goal of the day has just been reached and the reader has not been told.
class GoalNews extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(goalDaysProvider, (before, now) {
      if ((before?.value, now.value) case (final before?, final now?) when now.isReachedSince(before)) state = true;
    });
    return false;
  }

  /// For whoever tells it now: true only once.
  bool take() {
    final isNew = state;
    state = false;
    return isNew;
  }
}

final goalNewsProvider = NotifierProvider<GoalNews, bool>(GoalNews.new);
