import 'package:material_ui/material_ui.dart';

/// The three sheets of paper the app can be read on.
enum PaperTheme { white, straw, night }

/// The highlighter pens a reader can choose from.
enum MarkerColor {
  yellow(Color(0xFFFFE94A)),
  green(Color(0xFFB4F06A)),
  pink(Color(0xFFFF9FCB)),
  orange(Color(0xFFFFBE5C)),
  blue(Color(0xFF8FD6FF));

  const MarkerColor(this.color);
  final Color color;
}

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.paper,
    required this.paperRaised,
    required this.paperSunken,
    required this.ink,
    required this.pencil,
    required this.pen,
    required this.onPen,
    required this.rule,
    required this.correct,
    required this.wrong,
    required this.notice,
    required this.scrim,
    required this.markerOpacity,
  });

  final Brightness brightness;
  final Color paper;
  final Color paperRaised;
  final Color paperSunken;
  final Color ink;
  final Color pencil;
  final Color pen;
  final Color onPen;
  final Color rule;
  final Color correct;
  final Color wrong;
  final Color notice;
  final Color scrim;

  /// How strong the highlighter is on this paper.
  final double markerOpacity;

  static const white = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFFBFBF8),
    paperRaised: Color(0xFFFFFFFF),
    paperSunken: Color(0xFFF0F1EC),
    ink: Color(0xFF17191D),
    pencil: Color(0xFF5A5F68),
    pen: Color(0xFF1F45B0),
    onPen: Color(0xFFFFFFFF),
    rule: Color(0xFFD5DBE6),
    correct: Color(0xFF1B7A4B),
    wrong: Color(0xFFC0342B),
    notice: Color(0xFF8A5A00),
    scrim: Color(0x66000000),
    markerOpacity: 1,
  );

  static const straw = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFF2E8D5),
    paperRaised: Color(0xFFF8F0E0),
    paperSunken: Color(0xFFE8DCC5),
    ink: Color(0xFF2A2218),
    pencil: Color(0xFF6B5D4A),
    pen: Color(0xFF27408F),
    onPen: Color(0xFFFFFFFF),
    rule: Color(0xFFD9CBB0),
    correct: Color(0xFF1B6E45),
    wrong: Color(0xFFB3312A),
    notice: Color(0xFF7A4F00),
    scrim: Color(0x66000000),
    markerOpacity: 0.85,
  );

  static const night = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF121417),
    paperRaised: Color(0xFF1B1E23),
    paperSunken: Color(0xFF0C0E10),
    ink: Color(0xFFE9EAEC),
    pencil: Color(0xFFA3A8B0),
    pen: Color(0xFF9DB6FF),
    onPen: Color(0xFF0F1A3D),
    rule: Color(0xFF2A2F37),
    correct: Color(0xFF6FCF9C),
    wrong: Color(0xFFFF8A7A),
    notice: Color(0xFFE7B655),
    scrim: Color(0x99000000),
    markerOpacity: 0.26,
  );

  static AppColors forPaper(PaperTheme theme) => switch (theme) {
    PaperTheme.white => white,
    PaperTheme.straw => straw,
    PaperTheme.night => night,
  };

  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>() ?? white;

  Color markerFill(MarkerColor marker) => marker.color.withValues(alpha: markerOpacity);

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => other is AppColors && t >= 0.5 ? other : this;
}
