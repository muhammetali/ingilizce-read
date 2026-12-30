import 'dart:convert';
import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Size, colour type and top left pixel of a PNG.
({int width, int height, int colorType, List<int> corner}) readPng(String path) {
  final bytes = File(path).readAsBytesSync();
  final header = ByteData.sublistView(bytes, 16, 26);
  final data = <int>[];
  for (var at = 8; at < bytes.length;) {
    final length = ByteData.sublistView(bytes, at, at + 4).getUint32(0);
    if (String.fromCharCodes(bytes, at + 4, at + 8) == 'IDAT') data.addAll(bytes.sublist(at + 8, at + 8 + length));
    at += length + 12;
  }
  // The first pixel of the first row is stored as it is, whatever the row filter.
  return (
    width: header.getUint32(0),
    height: header.getUint32(4),
    colorType: header.getUint8(9),
    corner: zlib.decode(data).sublist(1, 4),
  );
}

String hex(Color color) => '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

final brandNavy = RegExp(r'<rect[^>]*fill="(#[0-9A-Fa-f]{6})"')
    .firstMatch(File('../packages/design_system/brand/icon.svg').readAsStringSync())!
    .group(1)!;

void main() {
  final navy = [for (var i = 1; i < 6; i += 2) int.parse(brandNavy.substring(i, i + 2), radix: 16)];

  test('every iOS icon is the brand icon, at its size and without transparency', () {
    const folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final images = (jsonDecode(File('$folder/Contents.json').readAsStringSync()) as Map)['images'] as List;
    var checked = 0;
    for (final entry in images.cast<Map<String, dynamic>>()) {
      if (entry.containsKey('appearances') || entry['filename'] == null) continue;
      final side = double.parse((entry['size'] as String).split('x').first);
      final scale = int.parse((entry['scale'] as String? ?? '1x').replaceAll('x', ''));
      final png = readPng('$folder/${entry['filename']}');
      expect((png.width, png.height), ((side * scale).round(), (side * scale).round()), reason: '${entry['filename']}');
      expect(png.colorType, 2, reason: '${entry['filename']} must be plain RGB');
      for (var i = 0; i < 3; i++) {
        expect(png.corner[i], closeTo(navy[i], 2), reason: '${entry['filename']}');
      }
      checked++;
    }
    expect(checked, greaterThan(0));
  });

  test('Android has an adaptive icon in the brand colour, with a monochrome layer', () {
    const res = 'android/app/src/main/res';
    final adaptive = File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
    expect(adaptive, contains('ic_launcher_foreground'));
    expect(adaptive, contains('<monochrome'));
    expect(File('$res/values/colors.xml').readAsStringSync().toUpperCase(), contains(brandNavy.toUpperCase()));
    expect(readPng('$res/mipmap-xxxhdpi/ic_launcher.png').width, 192);
  });

  test('Android finds the icon of the reminder, as a shape without a colour, and keeps it in a release', () {
    const res = 'android/app/src/main/res';
    const icon = 'ic_notification';
    for (final (density, size) in [('mdpi', 24), ('hdpi', 36), ('xhdpi', 48), ('xxhdpi', 72), ('xxxhdpi', 96)]) {
      final png = readPng('$res/drawable-$density/$icon.png');
      expect((png.width, png.height, png.colorType), (size, size, 6), reason: density);
    }
    expect(File('lib/core/device/phone_notifications.dart').readAsStringSync(), contains("'$icon'"));
    expect(File('$res/raw/keep.xml').readAsStringSync(), contains('@drawable/$icon"'));
  });

  test('Android lets the reminder come, also after the phone was switched off', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    for (final name in ['ScheduledNotificationReceiver', 'ScheduledNotificationBootReceiver']) {
      expect(manifest, contains('com.dexterous.flutterlocalnotifications.$name"'));
    }
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    // Exact alarms need a reason that the shop accepts; a reminder to read has none.
    expect(manifest, isNot(contains('EXACT_ALARM')));
  });

  test('generating the icons leaves the Xcode build settings alone', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(project, isNot(contains('ASSET_SYMBOL_EXTENSIONS = AppIcon')));
    expect(project, isNot(contains('DEVELOPMENT_TEAM =')));
  });

  test('the app is called Litline on both platforms', () {
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(RegExp(r'<key>CFBundleDisplayName</key>\s*<string>Litline</string>')),
    );
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), contains('android:label="Litline"'));
  });

  test('the app has the same identity on both platforms', () {
    String all(RegExp pattern, String path) =>
        {for (final match in pattern.allMatches(File(path).readAsStringSync())) match.group(1)!}.single;
    final ios = all(
      RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([\w.]+?)(?:\.RunnerTests)?;'),
      'ios/Runner.xcodeproj/project.pbxproj',
    );
    const gradle = 'android/app/build.gradle.kts';
    expect(ios, 'com.fixmob.litline');
    expect(all(RegExp('applicationId = "(.+)"'), gradle), ios);
    expect(all(RegExp('namespace = "(.+)"'), gradle), ios);
  });

  test('the icon and launch settings use the colours of the drawing and the themes', () {
    expect(File('flutter_launcher_icons.yaml').readAsStringSync(), contains('"$brandNavy"'));
    final splash = File('flutter_native_splash.yaml').readAsStringSync();
    expect(splash, contains('color: "${hex(AppColors.white.paper)}"'));
    expect(splash, contains('color_dark: "${hex(AppColors.night.paper)}"'));
  });

  testWidgets('the wordmark takes its place before its image is there, so that nothing below it moves', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: const Center(child: Wordmark()),
      ),
    );
    final image = readPng('../packages/design_system/assets/brand/wordmark.png');
    expect(tester.getSize(find.byType(Wordmark)), Size(image.width.toDouble(), image.height.toDouble()));
  });

  testWidgets('the wordmark follows the theme and both of its images are bundled', (tester) async {
    for (final (colors, file) in [(AppColors.white, 'wordmark.png'), (AppColors.night, 'wordmark_night.png')]) {
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme(colors), home: const Wordmark()));
      await tester.pumpAndSettle();
      final image = tester.widget<Image>(find.byType(Image)).image as AssetImage;
      expect(image.assetName, 'assets/brand/$file');
      expect(image.package, 'design_system');
      expect((await rootBundle.load('packages/design_system/assets/brand/$file')).lengthInBytes, greaterThan(0));
      expect(find.bySemanticsLabel('Litline'), findsOneWidget);
    }
  });
}
