import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/asked_again.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';

/// Keeps what the server said last, for the times without a network.
class RemoteConfigStore {
  RemoteConfigStore(this._database);

  final AppDatabase _database;

  Stream<RemoteConfig> watch() => _database.select(_database.remoteConfigState).watchSingleOrNull().map((row) {
    if (row == null) return const RemoteConfig();
    try {
      return RemoteConfig.fromJson(jsonDecode(row.body) as Json);
    } on Object {
      // An older version of the app wrote it and this one reads it differently.
      return const RemoteConfig();
    }
  });

  Future<void> save(RemoteConfig config) => _database
      .into(_database.remoteConfigState)
      .insertOnConflictUpdate(
        RemoteConfigStateCompanion.insert(
          id: const Value(1),
          body: jsonEncode(config.toJson()),
          fetchedAt: clock.now(),
        ),
      );
}

extension HighlightLead on RemoteConfig {
  /// How far the marker runs ahead of the sound on this kind of phone.
  Duration get highlightLead =>
      Duration(milliseconds: defaultTargetPlatform == TargetPlatform.iOS ? highlightLeadMsIos : highlightLeadMsAndroid);
}

final remoteConfigStoreProvider = Provider<RemoteConfigStore>((ref) => RemoteConfigStore(ref.watch(databaseProvider)));

/// What this phone knows of it. The app reads [remoteConfigProvider].
final savedRemoteConfigProvider = queryProvider<RemoteConfig>((ref) => ref.watch(remoteConfigStoreProvider).watch());

/// The settings that can change without a new version of the app: what the server said last, and the first values of
/// the contract until it has said something.
final remoteConfigProvider = Provider<RemoteConfig>(
  (ref) => ref.watch(savedRemoteConfigProvider).value ?? const RemoteConfig(),
);

/// Asks the server for the settings. Its value is why that was not possible, or null.
class RemoteConfigSync extends AsyncNotifier<Failure?> with AskedAgain {
  @override
  Future<Failure?> build() async {
    askAgainOnReturn();
    final server = Server(ref.watch(dioProvider), ref.watch(envProvider).apiBase);
    final store = ref.watch(remoteConfigStoreProvider);
    try {
      await store.save(readJson(configPath, await server.get(configPath), RemoteConfig.fromJson));
      return null;
    } on Failure catch (failure) {
      return failure;
    }
  }
}

/// Asked once for each start of the app, and again when the reader comes back to it ([AskedAgain]).
final remoteConfigSyncProvider = AsyncNotifierProvider<RemoteConfigSync, Failure?>(
  RemoteConfigSync.new,
  retry: (_, _) => null,
);
