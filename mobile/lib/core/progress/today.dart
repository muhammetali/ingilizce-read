import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/progress/local_day.dart';

/// What the reader has done today.
final todayProvider = queryProvider<DailyActivityRow>((ref) {
  // Another day may have begun while the app was in the background.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  final database = ref.watch(databaseProvider);
  final latest = database.select(database.dailyActivity)
    ..orderBy([(day) => OrderingTerm(expression: day.localDay, mode: OrderingMode.desc)])
    ..limit(1);
  return latest.watchSingleOrNull().map((day) {
    final today = LocalDay.of(clock.now());
    if (day != null && day.localDay == today) return day;
    return DailyActivityRow(localDay: today, activeSeconds: 0, storiesCompleted: 0, reviewsDone: 0);
  });
});
