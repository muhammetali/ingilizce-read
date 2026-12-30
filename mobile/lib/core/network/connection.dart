import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether [connections], those that the phone uses now, cost the reader nothing by the megabyte.
bool isFree(List<ConnectivityResult> connections) =>
    const [ConnectivityResult.wifi, ConnectivityResult.ethernet].any(connections.contains) &&
    // A phone can use both at a time.
    !connections.contains(ConnectivityResult.mobile);

/// Asks the phone whether it is on such a connection. That does not say that the server can be reached.
final freeConnectionProvider = Provider<Future<bool> Function()>(
  (ref) =>
      () async => isFree(await Connectivity().checkConnectivity()),
);
