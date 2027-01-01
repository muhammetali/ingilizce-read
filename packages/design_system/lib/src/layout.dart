import 'dart:math' as math;

import 'package:design_system/src/metrics.dart';
import 'package:flutter/widgets.dart';

/// Where one kind of window ends and the next begins. A phone, an open folding phone, a tablet and half a screen are
/// all told apart by their size alone. [medium] and [expanded] are the widths, and [short] is the height, of Android's
/// window size classes.
abstract final class Breakpoints {
  /// Narrower than this is the smallest of phones, or the outer screen of one that folds.
  static const narrow = 360.0;
  static const medium = 600.0;
  static const expanded = 840.0;

  /// Lower than this, a window has no height to give to a bar at its side.
  static const short = 480.0;
}

/// How wide a window is.
enum WindowClass {
  compact,
  medium,
  expanded;

  factory WindowClass.ofWidth(double width) => switch (width) {
    < Breakpoints.medium => compact,
    < Breakpoints.expanded => medium,
    _ => expanded,
  };
}

/// How a page is laid out in the window it is in: decided once, here, from the size of the window.
@immutable
class PageLayout {
  const PageLayout._({
    required this.window,
    required this.gutter,
    required this.hasRail,
    required this.windowWidth,
    required this.pageWidth,
  });

  /// [pageWidth] is the room that a page has, where something stands before it.
  factory PageLayout.forWindow(Size window, {double? pageWidth}) {
    final kind = WindowClass.ofWidth(window.width);
    return PageLayout._(
      window: kind,
      gutter: switch (kind) {
        WindowClass.compact => window.width < Breakpoints.narrow ? Space.x4 : Space.x6,
        WindowClass.medium || WindowClass.expanded => Space.x8,
      },
      hasRail: kind != WindowClass.compact && window.height >= Breakpoints.short,
      windowWidth: window.width,
      pageWidth: pageWidth ?? window.width,
    );
  }

  factory PageLayout.of(BuildContext context) =>
      PageLayout.forWindow(MediaQuery.sizeOf(context), pageWidth: PageArea.widthOf(context));

  /// The widest that a page with something to read gets; in a wider window it is a column in the middle.
  static const column = 640.0;

  final WindowClass window;

  /// What stays free at either side of a page, between its edge and what is written on it.
  final double gutter;

  /// Whether the tabs stand at the side of the window and not at its bottom.
  final bool hasRail;

  final double windowWidth;

  /// The room that a page has: the window without what stands before the page.
  final double pageWidth;

  /// How wide the column of a page is.
  double get columnWidth => math.min(pageWidth, column);

  /// What stays free before the column of a page.
  ///
  /// The column is in the middle of the window wherever it fits there, and the tabs stand in what is free beside it.
  /// So it is in the same place on a page with the tabs at its side, on a page without them and below a sheet.
  double get marginStart => _before(columnWidth);

  /// What stays free after the column of a page.
  double get marginEnd => pageWidth - columnWidth - marginStart;

  /// What stays free beside the column of a page, for what is as wide as the page.
  EdgeInsetsDirectional get margins => EdgeInsetsDirectional.only(start: marginStart, end: marginEnd);

  /// The widest that a page of two columns gets: either of them is as wide as a [column].
  static const spread = 2 * column;

  /// Whether a page that is looked over, not read line by line, has the room for two columns side by side. Either of
  /// them is then at least as wide as the page of a phone.
  bool get hasSpread => pageWidth >= Breakpoints.expanded;

  /// How wide a page of two columns is. Where there is room for one only, it is that column.
  double get spreadWidth => hasSpread ? math.min(pageWidth, spread) : columnWidth;

  /// What stays free beside a page of two columns; it is in the middle of the window, as the column is.
  EdgeInsetsDirectional get spreadMargins {
    final start = _before(spreadWidth);
    return EdgeInsetsDirectional.only(start: start, end: pageWidth - spreadWidth - start);
  }

  /// What stays free before something of this [width] that is in the middle of the window, as far as the room of the
  /// page lets it be there.
  double _before(double width) {
    final taken = windowWidth - pageWidth;
    return ((windowWidth - width) / 2 - taken).clamp(0, pageWidth - width);
  }

  /// How wide a line that reaches from one gutter to the other is.
  double get lineWidth => columnWidth - 2 * gutter;
}

/// Tells the pages below how much room they have, where that is not the whole window: the rest of it is taken by what
/// stands before them.
class PageArea extends InheritedWidget {
  const PageArea({super.key, required this.width, required super.child});

  final double width;

  /// Null where a page has the whole window.
  static double? widthOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageArea>()?.width;

  @override
  bool updateShouldNotify(PageArea oldWidget) => oldWidget.width != width;
}

extension PageEdges on BuildContext {
  /// What stays free at either side of a page in this window.
  double get gutter => PageLayout.of(this).gutter;
}
