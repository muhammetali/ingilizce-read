import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/progress/local_day.dart';

/// What the reader did on which day, and which day it is. The clock of the phone may have been wrong for a while:
/// there can be days after today.
typedef Days = ({LocalDay today, Map<LocalDay, DailyActivityRow> done});

final daysProvider = queryProvider<Days>((ref) {
  // Another day may have begun while the app was in the background.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  final database = ref.watch(databaseProvider);
  return database
      .select(database.dailyActivity)
      .watch()
      .map((rows) => (today: LocalDay.of(clock.now()), done: {for (final row in rows) row.localDay: row}));
});

/// What the reader has done today.
final todayProvider = Provider<AsyncValue<DailyActivityRow>>(
  (ref) => ref
      .watch(daysProvider)
      .whenData(
        (days) =>
            days.done[days.today] ??
            DailyActivityRow(localDay: days.today, activeSeconds: 0, storiesCompleted: 0, reviewsDone: 0),
      ),
);
