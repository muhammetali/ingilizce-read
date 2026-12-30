import 'package:drift/drift.dart';
import 'package:drift/native.dart' show SqliteException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:litline/core/network/failures.dart';

/// Turns the word of SQLite for a phone without room into the [StorageFailure] that the rest of the app knows. Every
/// other error stays what it is.
class FullPhone extends QueryInterceptor {
  FullPhone();

  /// SQLITE_FULL: https://www.sqlite.org/rescode.html#full
  static const _full = 13;

  /// The transactions that met a full phone.
  final _stopped = Expando<bool>();

  Future<T> _tell<T>(QueryExecutor executor, Future<T> Function() work) async {
    try {
      return await work();
    } on Exception catch (error, stack) {
      final cause = error is DriftRemoteException ? error.remoteCause : error;
      if (cause is! SqliteException || cause.resultCode != _full) rethrow;
      _stopped[executor] = true;
      Error.throwWithStackTrace(const StorageFailure(), stack);
    }
  }

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      _tell(executor, () => super.ensureOpen(executor, user));

  @override
  Future<void> commitTransaction(TransactionExecutor inner) => _tell(inner, () => super.commitTransaction(inner));

  @override
  Future<void> rollbackTransaction(TransactionExecutor inner) async {
    try {
      await super.rollbackTransaction(inner);
    } on Exception {
      // SQLite may have taken everything back by itself, and then there is nothing left to take back:
      // https://www.sqlite.org/lang_transaction.html#response_to_errors_within_a_transaction
      if (_stopped[inner] == null) rethrow;
    }
  }

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) =>
      _tell(executor, () => super.runBatched(executor, statements));

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) =>
      _tell(executor, () => super.runCustom(executor, statement, args));

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) =>
      _tell(executor, () => super.runInsert(executor, statement, args));

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) =>
      _tell(executor, () => super.runDelete(executor, statement, args));

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) =>
      _tell(executor, () => super.runUpdate(executor, statement, args));

  /// Some rows are written by a statement that gives them back.
  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) =>
      _tell(executor, () => super.runSelect(executor, statement, args));
}
