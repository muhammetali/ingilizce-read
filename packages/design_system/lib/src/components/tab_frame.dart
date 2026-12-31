import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/bottom_bar.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// One of the main pages of the app, as its tab shows it.
typedef AppTab = ({IconData icon, String label});

/// The frame around the main pages. Their tabs lie at the bottom of a narrow or a low window, and stand at the side of
/// any other; the pages are told how much room that leaves them.
class TabFrame extends StatelessWidget {
  const TabFrame({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.child,
  });

  final List<AppTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  /// The open page.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasRail = PageLayout.of(context).hasRail;
    final startsLeft = Directionality.of(context) == TextDirection.ltr;
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasRail) _Rail(tabs: tabs, selected: selected, onSelected: onSelected, startsLeft: startsLeft),
          // Stays the last one whether there is a rail or not, so the page keeps what it knows when the window changes.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => PageArea(
                width: constraints.maxWidth,
                // The rail is on that edge of the screen already.
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: hasRail && startsLeft,
                  removeRight: hasRail && !startsLeft,
                  child: child,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: hasRail
          ? null
          : BottomBar(
              child: NavigationBar(
                selectedIndex: selected,
                onDestinationSelected: onSelected,
                destinations: [for (final tab in tabs) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
              ),
            ),
    );
  }
}

/// The tabs at the side, beside a line as high as the window.
class _Rail extends StatelessWidget {
  const _Rail({required this.tabs, required this.selected, required this.onSelected, required this.startsLeft});

  final List<AppTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool startsLeft;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: BorderDirectional(
          end: BorderSide(color: colors.rule, width: Strokes.hairline),
        ),
      ),
      child: SafeArea(
        left: startsLeft,
        right: !startsLeft,
        // The first tab starts as far from the top as the title of the page beside it.
        child: Padding(
          padding: const EdgeInsets.only(top: Space.x6),
          child: NavigationRail(
            selectedIndex: selected,
            onDestinationSelected: onSelected,
            destinations: [
              for (final tab in tabs) NavigationRailDestination(icon: Icon(tab.icon), label: Text(tab.label)),
            ],
          ),
        ),
      ),
    );
  }
}
