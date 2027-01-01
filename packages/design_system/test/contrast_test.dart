import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final light = la > lb ? la : lb;
  final dark = la > lb ? lb : la;
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  for (final theme in PaperTheme.values) {
    final colors = AppColors.forPaper(theme);

    test('text is readable on ${theme.name} paper', () {
      final pairs = <String, (Color, Color)>{
        'ink on paper': (colors.ink, colors.paper),
        'ink on raised paper': (colors.ink, colors.paperRaised),
        'pencil on paper': (colors.pencil, colors.paper),
        'pencil on raised paper': (colors.pencil, colors.paperRaised),
        'pencil on sunken paper': (colors.pencil, colors.paperSunken),
        'pen on paper': (colors.pen, colors.paper),
        'pen on raised paper': (colors.pen, colors.paperRaised),
        'onAction on action': (colors.onAction, colors.action),
        'correct on paper': (colors.correct, colors.paper),
        'wrong on paper': (colors.wrong, colors.paper),
        'notice on paper': (colors.notice, colors.paper),
      };
      for (final MapEntry(key: name, value: (text, ground)) in pairs.entries) {
        expect(contrast(text, ground), greaterThanOrEqualTo(4.5), reason: name);
      }
      expect(contrast(colors.ink, colors.paper), greaterThanOrEqualTo(7), reason: 'reading text');
    });

    test('a highlighted word stays readable on ${theme.name} paper', () {
      for (final marker in MarkerColor.values) {
        final highlighted = Color.alphaBlend(colors.markerFill(marker), colors.paper);
        expect(contrast(colors.ink, highlighted), greaterThanOrEqualTo(7), reason: marker.name);
      }
    });

    test('the word that is being read stays readable on ${theme.name} paper', () {
      for (final marker in MarkerColor.values) {
        final highlighted = Color.alphaBlend(colors.markerLive(marker), colors.paper);
        expect(contrast(colors.onMarker, highlighted), greaterThanOrEqualTo(7), reason: marker.name);
      }
    });

    test('the bed of a line that is being filled is seen on ${theme.name} paper', () {
      expect(contrast(colors.track, colors.paper), greaterThanOrEqualTo(1.08));
    });

    test('a filled control and the edge of a chosen one are seen on ${theme.name} paper', () {
      for (final ground in [colors.paper, colors.paperRaised]) {
        expect(contrast(colors.action, ground), greaterThanOrEqualTo(3));
      }
      // What lies over it while it is pressed changes it, in either direction.
      final pressed = Color.alphaBlend(colors.pressed, colors.action);
      expect((pressed.computeLuminance() - colors.action.computeLuminance()).abs(), greaterThan(0.01));
      expect(contrast(colors.onAction, pressed), greaterThanOrEqualTo(4.5));
    });
  }

  String hex(Color color) => '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

  test('on the light papers a filled control has the navy of the sign of the app', () {
    final navy = RegExp(r'<rect[^>]*fill="(#[0-9A-Fa-f]{6})"')
        .firstMatch(File('brand/icon.svg').readAsStringSync())![1]!;
    expect([hex(AppColors.white.action), hex(AppColors.straw.action)], [navy.toUpperCase(), navy.toUpperCase()]);
    expect(AppColors.white.pen, isNot(AppColors.white.action), reason: 'the pen stays for what helps');
    // Navy would not be seen on the paper of the night.
    expect(AppColors.night.action.computeLuminance(), greaterThan(0.4));
  });

  test('the mark of the word that is being read is as strong at night as by day, with dark letters on it', () {
    for (final marker in MarkerColor.values) {
      expect(AppColors.night.markerLive(marker), marker.color);
      expect(AppColors.night.markerFill(marker).a, lessThan(0.3), reason: 'a mark that stays is a soft light');
      for (final day in [AppColors.white, AppColors.straw]) {
        expect(day.markerLive(marker), day.markerFill(marker));
      }
    }
    expect(AppColors.night.onMarker.computeLuminance(), lessThan(0.02));
    expect((AppColors.white.onMarker, AppColors.straw.onMarker), (AppColors.white.ink, AppColors.straw.ink));
  });
}
