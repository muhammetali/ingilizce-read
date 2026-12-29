import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';

/// Places a bubble just above [anchor], or below when there is no room, with a
/// small tip pointing at the middle of the anchor. Must fill its parent; the
/// anchor is in the parent's coordinates.
class AnchoredBubble extends StatelessWidget {
  const AnchoredBubble({super.key, required this.anchor, required this.child});

  final Rect anchor;
  final Widget child;

  static const edge = 12.0;
  static const _tip = 12.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return CustomMultiChildLayout(
      delegate: _BubbleLayout(anchor),
      children: [
        LayoutId(
          id: _Part.tip,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.paperRaised,
                border: colors.brightness == Brightness.dark ? Border.all(color: colors.rule) : null,
              ),
            ),
          ),
        ),
        LayoutId(id: _Part.bubble, child: child),
      ],
    );
  }
}

enum _Part { tip, bubble }

class _BubbleLayout extends MultiChildLayoutDelegate {
  _BubbleLayout(this.anchor);

  final Rect anchor;

  /// Distance between the word and the bubble; the tip fills it.
  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final bubble = layoutChild(
      _Part.bubble,
      BoxConstraints.loose(Size(size.width - 2 * AnchoredBubble.edge, size.height)),
    );
    layoutChild(_Part.tip, const BoxConstraints.tightFor(width: AnchoredBubble._tip, height: AnchoredBubble._tip));

    final above = anchor.top - _gap - bubble.height >= AnchoredBubble.edge;
    final top = above ? anchor.top - _gap - bubble.height : anchor.bottom + _gap;
    final maxLeft = size.width - AnchoredBubble.edge - bubble.width;
    final left = (anchor.center.dx - bubble.width / 2)
        .clamp(AnchoredBubble.edge, math.max(AnchoredBubble.edge, maxLeft))
        .toDouble();
    positionChild(_Part.bubble, Offset(left, top));

    // Half of the tip hides behind the bubble.
    final tipX = anchor.center.dx.clamp(left + 16, left + bubble.width - 16).toDouble();
    final tipY = above ? top + bubble.height : top;
    positionChild(_Part.tip, Offset(tipX - AnchoredBubble._tip / 2, tipY - AnchoredBubble._tip / 2));
  }

  @override
  bool shouldRelayout(_BubbleLayout oldDelegate) => oldDelegate.anchor != anchor;
}
