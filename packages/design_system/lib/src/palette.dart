import 'dart:ui';

/// Every colour the app has, by what it is and not by what it does. The number in a name is the place in its family:
/// the lower, the lighter.
///
/// Only [AppColors] and [MarkerColor] give these a job; a screen or a component asks those. The scripts that draw the
/// site, the launch screen and the pictures for the shops read this file through tools/design_tokens.py.
abstract final class Palette {
  static const white = Color(0xFFFFFFFF);

  // Chalk: the white paper.
  static const chalk50 = Color(0xFFFBFBF8);
  static const chalk100 = Color(0xFFF0F1EC);

  // Slate: the print on white paper, and the paper of the night.
  static const slate50 = Color(0xFFE9EAEC);
  static const slate100 = Color(0xFFD5DBE6);
  static const slate300 = Color(0xFFA3A8B0);
  static const slate600 = Color(0xFF5A5F68);
  static const slate800 = Color(0xFF2A2F37);
  static const slate850 = Color(0xFF1B1E23);
  static const slate900 = Color(0xFF17191D);
  static const slate950 = Color(0xFF121417);
  static const slate1000 = Color(0xFF0C0E10);

  // Straw: the straw paper and what is printed on it.
  static const straw50 = Color(0xFFF8F0E0);
  static const straw100 = Color(0xFFF2E8D5);
  static const straw200 = Color(0xFFE8DCC5);
  static const straw300 = Color(0xFFD9CBB0);
  static const straw700 = Color(0xFF6B5D4A);
  static const straw950 = Color(0xFF2A2218);

  // Blue: the ballpoint pen. 900 is the navy of the sign of the app.
  static const blue200 = Color(0xFF9DB6FF);
  static const blue600 = Color(0xFF1F45B0);
  static const blue700 = Color(0xFF27408F);
  static const blue900 = Color(0xFF132456);
  static const blue950 = Color(0xFF0F1A3D);

  // The teacher's pens.
  static const green300 = Color(0xFF6FCF9C);
  static const green700 = Color(0xFF1B7A4B);
  static const green800 = Color(0xFF1B6E45);
  static const red300 = Color(0xFFFF8A7A);
  static const red600 = Color(0xFFC0342B);
  static const red700 = Color(0xFFB3312A);
  static const amber300 = Color(0xFFE7B655);
  static const amber700 = Color(0xFF8A5A00);
  static const amber800 = Color(0xFF7A4F00);

  // The highlighters.
  static const highlighterYellow = Color(0xFFFFE94A);
  static const highlighterGreen = Color(0xFFB4F06A);
  static const highlighterPink = Color(0xFFFF9FCB);
  static const highlighterOrange = Color(0xFFFFBE5C);
  static const highlighterBlue = Color(0xFF8FD6FF);

  // Shade: black that lets the page through. The number is its strength in hundredths.
  static const shade8 = Color(0x14000000);
  static const shade14 = Color(0x24000000);
  static const shade40 = Color(0x66000000);
  static const shade60 = Color(0x99000000);

  // Glow: white that lets through what is under it.
  static const glow16 = Color(0x29FFFFFF);
}
