import 'package:flutter/painting.dart';

/// English is set in Literata, Turkish and the interface in Figtree.
abstract final class AppFonts {
  static const english = 'Literata';
  static const ui = 'Figtree';
  static const package = 'design_system';
}

/// One of the five reading sizes. The device text scale is not applied to
/// reading text: the two would multiply and the page would overflow.
class ReadingStep {
  const ReadingStep(this.englishSize, this.englishHeight, this.supportSize, this.supportHeight);

  final double englishSize;
  final double englishHeight;
  final double supportSize;
  final double supportHeight;
}

abstract final class AppText {
  /// The interface follows the text size of the phone up to here. Every screen has to hold with it.
  static const largestScale = 1.6;

  static const readingSteps = [
    ReadingStep(17, 1.55, 13, 1.4),
    ReadingStep(19, 1.55, 14, 1.4),
    ReadingStep(21, 1.55, 15.5, 1.4),
    ReadingStep(23, 1.55, 17, 1.4),
    ReadingStep(26, 1.5, 19, 1.4),
  ];

  static const defaultReadingStep = 2;

  static TextStyle english(double size, double height, {int weight = 400, bool italic = false, Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.english,
        package: AppFonts.package,
        fontSize: size,
        height: height,
        color: color,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontWeight: _weight(weight),
        // Variable font: set the axes explicitly, including optical size.
        fontVariations: [FontVariation('wght', weight.toDouble()), FontVariation('opsz', size.clamp(7, 72).toDouble())],
      );

  static TextStyle ui(double size, double height, {int weight = 400, Color? color}) => TextStyle(
    fontFamily: AppFonts.ui,
    package: AppFonts.package,
    fontSize: size,
    height: height,
    color: color,
    fontWeight: _weight(weight),
    fontVariations: [FontVariation('wght', weight.toDouble())],
  );

  static FontWeight _weight(int weight) => FontWeight.values[(weight ~/ 100) - 1];

  static TextStyle get screenTitle => ui(24, 30 / 24, weight: 600);
  static TextStyle get sectionTitle => ui(17, 24 / 17, weight: 600);
  static TextStyle get body => ui(16, 24 / 16);
  static TextStyle get bodyEnglish => english(17, 24 / 17);
  static TextStyle get bodySmall => ui(14, 20 / 14);
  static TextStyle get label => ui(15, 20 / 15, weight: 600);
  static TextStyle get caption => ui(12.5, 16 / 12.5, weight: 500);
  static TextStyle get tabSelected => ui(12.5, 16 / 12.5, weight: 600);
  static TextStyle get gloss => ui(17, 23 / 17, weight: 500);
  static TextStyle get unitTitle => english(24, 30 / 24, weight: 600);
  static TextStyle get question => english(21, 29 / 21, weight: 500);
  static TextStyle get storyTitle => english(19, 25 / 19, weight: 500);
  static TextStyle get rowNumber => english(15, 20 / 15, weight: 500);
  static TextStyle get levelCode => english(13, 18 / 13, weight: 500);
  static TextStyle get readerTitle => english(27, 33 / 27, weight: 600);
  static TextStyle get numeral => english(34, 38 / 34, weight: 500);
  static TextStyle get numeralSmall => english(24, 30 / 24, weight: 500);
}
