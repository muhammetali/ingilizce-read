import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/daily_goal.dart';
import 'package:litline/core/progress/progress_event.dart';

/// What the reader said about themselves last: it follows from the events.
@immutable
class ReaderProfile {
  const ReaderProfile({this.level, this.dailyGoalMinutes = DailyGoal.standard});

  /// The code of a level; null as long as the reader has not been through the welcome.
  final String? level;
  final int dailyGoalMinutes;

  bool get isWelcomed => level != null;

  ReaderProfile _after(ProgressEvent event) => switch (event) {
    OnboardingCompleted(:final level, :final dailyGoalMinutes) => ReaderProfile(
      level: level,
      dailyGoalMinutes: dailyGoalMinutes,
    ),
    LevelChanged(:final to) => ReaderProfile(level: to, dailyGoalMinutes: dailyGoalMinutes),
    DailyGoalChanged(:final minutes) => ReaderProfile(level: level, dailyGoalMinutes: minutes),
    _ => this,
  };

  @override
  bool operator ==(Object other) =>
      other is ReaderProfile && other.level == level && other.dailyGoalMinutes == dailyGoalMinutes;

  @override
  int get hashCode => Object.hash(level, dailyGoalMinutes);
}

/// What this phone knows of it. Screens read [readerProfileProvider].
final savedReaderProfileProvider = queryProvider<ReaderProfile>((ref) {
  final database = ref.watch(databaseProvider);
  final query = database.select(database.events)
    ..where(
      (event) =>
          event.type.isInValues([EventType.onboardingCompleted, EventType.levelChanged, EventType.dailyGoalChanged]) &
          event.course.equals(ref.watch(envProvider).course),
    )
    ..orderBy([(event) => OrderingTerm(expression: event.id)]);
  return query.watch().map(
    (events) => events.fold(
      const ReaderProfile(),
      (profile, event) => profile._after(ProgressEvent.read(event.type, payload: event.payload)),
    ),
  );
});

final readerProfileProvider = Provider<ReaderProfile>(
  (ref) => ref.watch(savedReaderProfileProvider).value ?? const ReaderProfile(),
);
