import 'package:flutter/widgets.dart';

abstract final class Space {
  static const s1 = 4.0;
  static const s2 = 8.0;
  static const s3 = 12.0;
  static const s4 = 16.0;
  static const s5 = 20.0;
  static const s6 = 24.0;
  static const s7 = 32.0;
  static const s8 = 40.0;
  static const s9 = 56.0;

  static const screen = s6;
  static const betweenSentences = s5;
  static const betweenParagraphs = 36.0;
  static const beforeTranslation = 6.0;
  static const tapTarget = 48.0;
  static const readingColumn = 640.0;
}

abstract final class Radii {
  static const marker = 4.0;
  static const control = 12.0;
  static const bubble = 14.0;
  static const sheet = 22.0;
}

abstract final class Motion {
  static const quick = Duration(milliseconds: 120);
  static const standard = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 320);
  static const curve = Curves.easeOutCubic;

  /// Zero when the device asks for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : duration;
}

/// The only shadow in the app: for things that float above the page.
const shadowFloat = BoxShadow(color: Color(0x24000000), offset: Offset(0, 6), blurRadius: 24);
