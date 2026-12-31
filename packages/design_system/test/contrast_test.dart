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
        'onAction on pen': (colors.onAction, colors.pen),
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
  }
}
