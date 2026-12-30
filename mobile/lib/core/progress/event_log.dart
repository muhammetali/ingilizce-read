import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/progress_projector.dart';
import 'package:uuid/uuid.dart';

/// Writes down what the reader does. What follows from it is worked out in the same step, so that neither is ever
/// there without the other.
class EventLog {
  EventLog(this._database, {required this._course, required this._version});

  final AppDatabase _database;
  final String _course;
  final Future<AppVersion> Function() _version;
  late final _projector = ProgressProjector(_database);

  Future<void> append(ProgressEvent event) => appendAll([event]);

  /// All of them or none, as if they happened at once.
  Future<void> appendAll(List<ProgressEvent> events) async {
    // Before anything is waited for.
    final now = clock.now();
    final build = (await _version()).build;
    await _database.transaction(() async {
      for (final event in events) {
        final row = await _database
            .into(_database.events)
            .insertReturning(
              EventsCompanion.insert(
                uuid: const Uuid().v4(),
                type: event.type,
                course: _course,
                storyId: Value(event.storyId),
                payload: event.payload,
                occurredAt: now,
                localDay: LocalDay.of(now),
                appBuild: build,
              ),
            );
        await _projector.apply(row);
      }
    });
  }
}

final eventLogProvider = Provider<EventLog>(
  (ref) => EventLog(
    ref.watch(databaseProvider),
    course: ref.watch(envProvider).course,
    version: () => ref.read(appVersionProvider.future),
  ),
);
