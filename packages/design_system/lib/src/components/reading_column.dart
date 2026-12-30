import 'dart:math' as math;

import 'package:design_system/src/metrics.dart';
import 'package:flutter/widgets.dart';

/// Keeps the lines short on a wide screen: [child] is a column in the middle of it. On a phone it is as wide as that.
class ReadingColumn extends StatelessWidget {
  const ReadingColumn({super.key, required this.child});

  final Widget child;

  /// What stays free on either side of the column where there is this much [width]. For what fills the width itself,
  /// such as a list that can be scrolled beside the column as well.
  static double marginIn(double width) => math.max(0, (width - Space.readingColumn) / 2);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: SizedBox(width: Space.readingColumn, child: child),
  );
}
