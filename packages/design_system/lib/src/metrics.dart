import 'package:design_system/src/colors.dart';
import 'package:flutter/widgets.dart';

/// The room between things, on a grid of four. The number in a name says how many times [unit] it is.
abstract final class Space {
  static const unit = 4.0;
  static const x1 = 1 * unit;
  static const x2 = 2 * unit;
  static const x3 = 3 * unit;
  static const x4 = 4 * unit;
  static const x5 = 5 * unit;
  static const x6 = 6 * unit;
  static const x8 = 8 * unit;
  static const x10 = 10 * unit;
  static const x12 = 12 * unit;
  static const x14 = 14 * unit;
  static const x16 = 16 * unit;

  static const betweenSentences = x5;

  /// Twice what is between two sentences.
  static const betweenParagraphs = x10;
  static const beforeTranslation = x1;
}

/// How large the parts of a component are.
abstract final class Sizes {
  /// The least that a finger needs, on either side.
  static const tapTarget = 48.0;

  /// As high as a button, an answer, a line of a sheet; as wide as the play button.
  static const control = 56.0;

  /// The least height of a row of a list, and of the bar at the bottom.
  static const listRow = 64.0;

  /// The width of the bar of tabs at the side of a wide window.
  static const rail = 80.0;

  static const icon = 24.0;
  static const iconSmall = 20.0;
  static const iconLarge = 32.0;
  static const spinner = 20.0;
  static const chip = 24.0;
  static const progressLine = 6.0;
  static const grip = Size(32, 4);
  static const bubbleTip = 12.0;
  static const bubbleMax = 280.0;

  /// How far the highlighter reaches past the letters: at their sides (more where its slant needs more), and above
  /// and below.
  static const markerBeside = 4.0;
  static const markerAbove = 1.0;

  /// How high the highlighter is where it lies under the letters, as a part of the line: what the line keeps free below
  /// the letters for those like g.
  static const markerUnder = 0.18;

  /// How far the ends of the highlighter lean, as a part of its height: as the stroke in the sign of the app does.
  static const markerSlant = 0.25;

  /// The size of the image of the name. It is needed before the image has been read, or what is below would move.
  static const wordmark = Size(120, 36);
}

/// How round a corner is. A component uses a role; the roles take their value from the scale.
abstract final class Radii {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 28.0;

  /// Rounder than any side is long: the ends become half circles.
  static const full = 999.0;

  static const chip = sm;
  static const control = md;
  static const bubble = lg;
  static const sheet = xl;
  static const pill = full;
}

/// How thick a line is.
abstract final class Strokes {
  /// One pixel of the screen, however dense it is.
  static const hairline = 0.0;
  static const thin = 1.0;
  static const thick = 2.0;
}

abstract final class Motion {
  static const quick = Duration(milliseconds: 120);
  static const standard = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 320);

  /// A stroke of the highlighter being drawn.
  static const stroke = Duration(milliseconds: 640);

  /// How long a short message stays.
  static const toast = Duration(seconds: 3);
  static const curve = Curves.easeOutCubic;

  /// Zero when the device asks for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : duration;
}

/// The paper of a sheet or a bubble, with the only shadow in the app: for things that float above the page. At night
/// a thin frame takes the place of the shadow, which would not be seen.
BoxDecoration floatingPaper(AppColors colors, BorderRadius corners) {
  final night = colors.brightness == Brightness.dark;
  return BoxDecoration(
    color: colors.paperRaised,
    borderRadius: corners,
    border: night ? Border.all(color: colors.rule, width: Strokes.thin) : null,
    boxShadow: night
        ? null
        : [BoxShadow(color: colors.shadow, offset: const Offset(0, Space.x2), blurRadius: Space.x6)],
  );
}
