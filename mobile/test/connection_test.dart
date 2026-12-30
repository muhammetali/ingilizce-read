import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/network/connection.dart';

void main() {
  for (final (description, connections, free) in [
    ('at home', [ConnectivityResult.wifi], true),
    ('with a cable', [ConnectivityResult.ethernet], true),
    ('at home behind a VPN', [ConnectivityResult.vpn, ConnectivityResult.wifi], true),
    ('on mobile data', [ConnectivityResult.mobile], false),
    ('on mobile data behind a VPN', [ConnectivityResult.vpn, ConnectivityResult.mobile], false),
    ('on both at a time', [ConnectivityResult.wifi, ConnectivityResult.mobile], false),
    ('on something unknown', [ConnectivityResult.other], false),
    ('over a satellite', [ConnectivityResult.satellite], false),
    ('without a connection', [ConnectivityResult.none], false),
  ]) {
    test('$description a story ${free ? 'may' : 'must not'} be brought unasked', () {
      expect(isFree(connections), free);
    });
  }
}
