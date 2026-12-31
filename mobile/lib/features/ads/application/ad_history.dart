import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/features/ads/application/ad_rules.dart';

/// Asked for once when the app starts, before anybody can go through the welcome; it holds until the app is closed.
final isFirstSessionProvider = Provider<bool>((ref) => !ref.read(readerProfileProvider).isWelcomed);

/// What the phone knows of the finished stories and of the ads between them.
class AdHistory {
  AdHistory(this._database);

  final AppDatabase _database;

  Stream<AdState> watch({required bool isFirstSession}) {
    final AppDatabase(:events, :lastInterstitial) = _database;
    final finished = events.id.count();
    final query = _database.selectOnly(events).join([
      leftOuterJoin(lastInterstitial, lastInterstitial.id.equals(1), useColumns: false),
    ])..addColumns([finished, lastInterstitial.shownAt, lastInterstitial.storiesFinished]);
    query.where(events.type.equalsValue(EventType.storyCompleted));
    return query.watchSingle().map((row) {
      final at = row.readWithConverter(lastInterstitial.shownAt);
      return AdState(
        isFirstSession: isFirstSession,
        finished: row.read(finished)!,
        last: at == null ? null : (at: at, finished: row.read(lastInterstitial.storiesFinished)!),
      );
    });
  }

  /// An ad is about to fill the screen, after [finished] stories.
  Future<void> interstitialShown({required int finished}) => _database
      .into(_database.lastInterstitial)
      .insertOnConflictUpdate(
        LastInterstitialCompanion.insert(id: const Value(1), shownAt: clock.now(), storiesFinished: finished),
      );
}

final adHistoryProvider = Provider<AdHistory>((ref) => AdHistory(ref.watch(databaseProvider)));

final adStateProvider = queryProvider<AdState>(
  (ref) => ref.watch(adHistoryProvider).watch(isFirstSession: ref.watch(isFirstSessionProvider)),
);
