import 'dart:math' as math;

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A small set of mutually exclusive settings, such as speed. In one row, or in several when a word would not fit.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.options, required this.value, required this.onChanged});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.paperSunken, borderRadius: BorderRadius.circular(Radii.control)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s1),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = _columns(context, constraints.maxWidth);
            return Column(
              children: [
                for (var first = 0; first < options.length; first += columns)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final option in options.skip(first).take(columns))
                          Expanded(child: _segment(colors, option)),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _segment(AppColors colors, (T, String) option) {
    final (choice, text) = option;
    final isSelected = choice == value;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(choice),
        // The edge of the bed belongs to the button: a finger does not aim that well.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s1),
          child: Container(
            constraints: const BoxConstraints(minHeight: Space.tapTarget - 2 * Space.s1),
            padding: const EdgeInsets.symmetric(horizontal: Space.s1),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? colors.paperRaised : null,
              borderRadius: BorderRadius.circular(Radii.control - Space.s1),
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: AppText.label.copyWith(color: isSelected ? colors.ink : colors.pencil),
            ),
          ),
        ),
      ),
    );
  }

  /// As many beside each other as leave room for the longest word, and no row with a gap at its end.
  int _columns(BuildContext context, double width) {
    final needed = options.map((option) => _widestWord(context, option.$2)).reduce(math.max) + 2 * Space.s1;
    for (var columns = options.length; columns > 1; columns--) {
      if (options.length % columns == 0 && width / columns >= needed) return columns;
    }
    return 1;
  }

  static double _widestWord(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(AppText.label)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.minIntrinsicWidth;
    painter.dispose();
    return width;
  }
}
