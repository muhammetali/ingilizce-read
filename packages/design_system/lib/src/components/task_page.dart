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
      child: _Column(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar,
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Space.screen, vertical: Space.s6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ],
        ),
      ),
    ),
    // Not in the body: a message at the bottom of the screen would lie on it.
    bottomNavigationBar: switch (footer) {
      null => null,
      final footer => SafeArea(
        top: false,
        child: _Column(
          heightFactor: 1,
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.screen, Space.s3, Space.screen, Space.s4),
            child: SizedBox(width: double.infinity, child: footer),
          ),
        ),
      ),
    },
  );
}

/// Keeps the lines short on a wide screen.
class _Column extends StatelessWidget {
  const _Column(this.child, {this.heightFactor});

  final Widget child;
  final double? heightFactor;

  @override
  Widget build(BuildContext context) => Align(
    heightFactor: heightFactor,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Space.readingColumn),
      child: child,
    ),
  );
}
