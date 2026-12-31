import 'package:design_system/src/components/reading_column.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// A page that fills the screen and has one thing to do: a bar at the top, what it is about, and a [footer] that is
/// always in sight. On a tablet it is a column in the middle.
class TaskPage extends StatelessWidget {
  const TaskPage({super.key, required this.bar, required this.children, this.footer});

  final Widget bar;

  /// What scrolls between the bar and the footer. All of it is built, so that any part can be scrolled to.
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReadingColumn(child: bar),
          Expanded(
            // As wide as the screen, so that it can be scrolled beside the column as well.
            child: SingleChildScrollView(
              child: ReadingColumn(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: Space.x6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    // Not in the body: a message at the bottom of the screen would lie on it.
    bottomNavigationBar: switch (footer) {
      null => null,
      final footer => SafeArea(
        top: false,
        child: ReadingColumn(
          child: Padding(
            padding: EdgeInsets.fromLTRB(context.gutter, Space.x3, context.gutter, Space.x4),
            child: footer,
          ),
        ),
      ),
    },
  );
}
