import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A page that scrolls under its title. On a tablet it is a column in the middle. With [onRefresh] it can be pulled
/// down, and shows that until the future ends.
class TitledPage extends StatelessWidget {
  const TitledPage({super.key, required this.title, this.action, required this.children, this.onRefresh});

  final String title;

  /// At the end of the line of the title.
  final Widget? action;
  final List<Widget> children;
  final RefreshCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final page = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Space.readingColumn),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: Space.s6),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: Row(
                children: [
                  Expanded(
                    // On its own, or a screen reader would read it together with the action.
                    child: Semantics(
                      container: true,
                      header: true,
                      child: Text(title, style: AppText.screenTitle.copyWith(color: colors.ink)),
                    ),
                  ),
                  if (action case final action?) Semantics(container: true, child: action),
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
    return SafeArea(
      bottom: false,
      child: onRefresh == null
          ? page
          : RefreshIndicator(
              onRefresh: onRefresh!,
              color: colors.pen,
              backgroundColor: colors.paperRaised,
              child: page,
            ),
    );
  }
}
