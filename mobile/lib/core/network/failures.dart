/// What can go wrong on the way from the server to this phone. Screens know these and nothing of the network library.
sealed class Failure implements Exception {
  const Failure();
}

/// No way to the server.
class OfflineFailure extends Failure {
  const OfflineFailure();
}

class TimeoutFailure extends Failure {
  const TimeoutFailure();
}

/// It was called off here.
class CancelledFailure extends Failure {
  const CancelledFailure();
}

/// The phone could not keep the file, most likely because it is full.
class StorageFailure extends Failure {
  const StorageFailure();
}

/// The server answered, but not with what was asked for.
class ServerFailure extends Failure {
  const ServerFailure(this.status);

  final int? status;

  @override
  String toString() => 'ServerFailure($status)';
}

/// The file is not the one that was published, or cannot be read.
class IntegrityFailure extends Failure {
  const IntegrityFailure(this.path);

  final String path;

  @override
  String toString() => 'IntegrityFailure($path)';
}

/// The file has a newer form than this app can read.
class UnsupportedSchemaFailure extends Failure {
  const UnsupportedSchemaFailure(this.schema);

  final int schema;

  @override
  String toString() => 'UnsupportedSchemaFailure($schema)';
}
