import 'package:design_system/src/layout.dart';
import 'package:flutter/widgets.dart';

/// Two parts of a page that stand side by side where there is room for two columns, and lie one below the other, in the
/// same order, anywhere else.
///
/// Side by side they are two halves with their tops in one line. Either half is the room of a page for what is in it,
/// so everything there has its usual edges; and a screen reader goes through the first half before the second.
class Facing extends StatelessWidget {
  const Facing({super.key, required this.first, this.second, this.gap = 0});

  final Widget first;

  /// Without it the second half stays free.
  final Widget? second;

  /// What lies between the two where the second is below the first.
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < Breakpoints.expanded) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            first,
            if (second case final second?) ...[SizedBox(height: gap), second],
          ],
        );
      }
      final half = constraints.maxWidth / 2;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final part in [first, second])
            SizedBox(
              width: half,
              child: part == null
                  ? null
                  : PageArea(
                      width: half,
                      // A group of its own, so that it is read to its end first; its parts stay apart as in a list.
                      child: Semantics(container: true, explicitChildNodes: true, child: part),
                    ),
            ),
        ],
      );
    },
  );
}
