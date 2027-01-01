import 'package:design_system/src/palette.dart';
import 'package:material_ui/material_ui.dart';

/// The three sheets of paper the app can be read on.
enum PaperTheme { white, straw, night }

/// The highlighter pens a reader can choose from.
enum MarkerColor {
  yellow(Palette.highlighterYellow),
  green(Palette.highlighterGreen),
  pink(Palette.highlighterPink),
  orange(Palette.highlighterOrange),
  blue(Palette.highlighterBlue);

  const MarkerColor(this.color);
  final Color color;
}

/// How strongly a touch shows on what is touched, as a share of the ink.
abstract final class StateLayer {
  static const pressed = 0.08;
  static const focused = 0.08;
  static const hovered = 0.04;
}

/// What a colour does on a paper. Screens and components know only these names; each paper binds them to its own
/// colours of the [Palette].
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
    required this.action,
    required this.onAction,
    required this.rule,
    required this.correct,
    required this.wrong,
    required this.notice,
    required this.scrim,
    required this.shadow,
    required this.pressed,
    required this.onMarker,
    required this.markerOpacity,
    required this.liveMarkerOpacity,
  });

  final Brightness brightness;

  /// The ground of a page.
  final Color paper;

  /// What lies on the page: a sheet, a bubble, the chosen part of a set.
  final Color paperRaised;

  /// What is let into the page: a field, the bed of a line.
  final Color paperSunken;

  /// The language being learned, and titles.
  final Color ink;

  /// What matters less: the sentences that are not being read, remarks.
  final Color pencil;

  /// Help in the reader's own language, and what can be touched or is chosen: a link, a frame, a tick.
  final Color pen;

  /// The ground of a filled control: the one thing to do on a page, the play button.
  final Color action;

  /// What is written on [action].
  final Color onAction;

  /// Lines between things, and frames.
  final Color rule;
  final Color correct;
  final Color wrong;
  final Color notice;

  /// Over the page behind a sheet.
  final Color scrim;

  /// Under what floats above the page.
  final Color shadow;

  /// Over a filled control while it is pressed: light on a dark one, dark on a light one.
  final Color pressed;

  /// The letters on the mark of the word that is being read or touched.
  final Color onMarker;

  /// How strong the highlighter is behind words that stay marked on this paper.
  final double markerOpacity;

  /// How strong it is behind the word that is being read or touched.
  final double liveMarkerOpacity;

  static const white = AppColors(
    brightness: Brightness.light,
    paper: Palette.chalk50,
    paperRaised: Palette.white,
    paperSunken: Palette.chalk100,
    ink: Palette.slate900,
    pencil: Palette.slate600,
    pen: Palette.blue600,
    action: Palette.blue900,
    onAction: Palette.white,
    rule: Palette.slate100,
    correct: Palette.green700,
    wrong: Palette.red600,
    notice: Palette.amber700,
    scrim: Palette.shade40,
    shadow: Palette.shade14,
    pressed: Palette.glow16,
    onMarker: Palette.slate900,
    markerOpacity: 1,
    liveMarkerOpacity: 1,
  );

  static const straw = AppColors(
    brightness: Brightness.light,
    paper: Palette.straw100,
    paperRaised: Palette.straw50,
    paperSunken: Palette.straw200,
    ink: Palette.straw950,
    pencil: Palette.straw700,
    pen: Palette.blue700,
    action: Palette.blue900,
    onAction: Palette.white,
    rule: Palette.straw300,
    correct: Palette.green800,
    wrong: Palette.red700,
    notice: Palette.amber800,
    scrim: Palette.shade40,
    shadow: Palette.shade14,
    pressed: Palette.glow16,
    onMarker: Palette.straw950,
    markerOpacity: 0.85,
    liveMarkerOpacity: 0.85,
  );

  static const night = AppColors(
    brightness: Brightness.dark,
    paper: Palette.slate950,
    paperRaised: Palette.slate850,
    paperSunken: Palette.slate1000,
    ink: Palette.slate50,
    pencil: Palette.slate300,
    pen: Palette.blue200,
    action: Palette.blue200,
    onAction: Palette.blue950,
    rule: Palette.slate800,
    correct: Palette.green300,
    wrong: Palette.red300,
    notice: Palette.amber300,
    scrim: Palette.shade60,
    shadow: Palette.shade14,
    pressed: Palette.shade8,
    onMarker: Palette.slate950,
    markerOpacity: 0.26,
    liveMarkerOpacity: 1,
  );

  static AppColors forPaper(PaperTheme theme) => switch (theme) {
    PaperTheme.white => white,
    PaperTheme.straw => straw,
    PaperTheme.night => night,
  };

  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>() ?? white;

  /// The highlighter behind words that stay marked; they keep the colour of the text and have to stay readable.
  Color markerFill(MarkerColor marker) => marker.color.withValues(alpha: markerOpacity);

  /// The highlighter behind the word that is being read or touched. The letters on it are [onMarker].
  Color markerLive(MarkerColor marker) => marker.color.withValues(alpha: liveMarkerOpacity);

  /// The highlighter as a line with nothing written on it.
  Color markerLine(MarkerColor marker) => marker.color;

  /// The bed of a line that is being filled. At night what is let into the page cannot be told from the page.
  Color get track => brightness == Brightness.dark ? rule : paperSunken;

  /// Over a surface that is not filled, while it is pressed, has the focus, or is under a pointer.
  Color get pressedInk => ink.withValues(alpha: StateLayer.pressed);
  Color get focusedInk => ink.withValues(alpha: StateLayer.focused);
  Color get hoveredInk => ink.withValues(alpha: StateLayer.hovered);

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => other is AppColors && t >= 0.5 ? other : this;
}
