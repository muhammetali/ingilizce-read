import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/reading_column.dart';
import 'package:design_system/src/metrics.dart';
import 'package:flutter/widgets.dart';

/// What lies at the bottom of the screen, under a line as wide as that: the tabs, or the controls of the reader.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child});

  /// Has no background of its own, which would lie on the line.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          top: BorderSide(color: colors.rule, width: Strokes.hairline),
        ),
      ),
      child: SafeArea(top: false, child: ReadingColumn(child: child)),
    );
  }
}
