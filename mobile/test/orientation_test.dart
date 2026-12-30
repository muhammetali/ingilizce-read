import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A phone is held upright. A tablet may lie either way: Apple asks for it, and Android does not follow the app there.
void main() {
  test('an iPhone stays upright, an iPad turns with the hand', () {
    final settings = File('ios/Runner/Info.plist').readAsStringSync();
    List<String> orientations(String key) {
      final list = RegExp('<key>$key</key>\\s*<array>(.*?)</array>', dotAll: true).firstMatch(settings)!.group(1)!;
      return [for (final match in RegExp('UIInterfaceOrientation(\\w+)').allMatches(list)) match.group(1)!];
    }

    expect(orientations('UISupportedInterfaceOrientations'), ['Portrait']);
    expect(
      orientations('UISupportedInterfaceOrientations~ipad'),
      unorderedEquals(['Portrait', 'PortraitUpsideDown', 'LandscapeLeft', 'LandscapeRight']),
    );
    // It would keep the app out of the windows of an iPad; it is deprecated.
    expect(settings, isNot(contains('UIRequiresFullScreen')));
  });

  test('an Android phone stays upright', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:screenOrientation="portrait"'));
    expect(manifest, isNot(contains('resizeableActivity')));
  });
}
