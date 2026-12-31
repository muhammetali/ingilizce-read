import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the app tells Apple about itself in its own settings, so that nobody has to answer it again for every build.
void main() {
  test('the only encryption is the one of the system for https', () {
    final settings = File('ios/Runner/Info.plist').readAsStringSync();
    expect(settings, matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')));
  });

  // An answer above that has become untrue is worse than none: with one of these it has to be thought over again.
  test('no library brings an encryption of its own', () {
    final libraries = File('../pubspec.lock').readAsStringSync();
    for (final name in ['encrypt', 'pointycastle', 'cryptography']) {
      expect(libraries, isNot(contains(RegExp('^  $name:', multiLine: true))), reason: name);
    }
    // drift_flutter still names this one; since 0.7.0+eol there is no code in it.
    expect(
      libraries,
      matches(RegExp(r'^  sqlcipher_flutter_libs:\n(?:    .*\n)*?    version: "[\d.]+\+eol"', multiLine: true)),
    );
    // The database would be built with a cipher.
    for (final settings in ['../pubspec.yaml', 'pubspec.yaml']) {
      expect(File(settings).readAsStringSync(), isNot(contains('sqlite3mc')), reason: settings);
    }
  });
}
