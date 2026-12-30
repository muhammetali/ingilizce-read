import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Leads to the page before. Stands at the upper corner.
class BackArrow extends StatelessWidget {
  const BackArrow({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: Space.s2, top: Space.s1, bottom: Space.s1),
    child: IconButton(
      onPressed: onPressed,
      tooltip: label,
      color: AppColors.of(context).ink,
      icon: const Icon(Icons.arrow_back_rounded),
    ),
  );
}

/// A page that scrolls under its title. On a tablet it is a column in the middle. With [onRefresh] it can be pulled
/// down, and shows that until the future ends.
class TitledPage extends StatelessWidget {
  const TitledPage({super.key, required this.title, this.back, this.action, required this.children, this.onRefresh});

  final String title;

  /// Above the title, on a page that was opened from another one. It does not scroll away.
  final BackArrow? back;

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
          padding: EdgeInsets.only(top: back == null ? Space.s6 : Space.s2, bottom: Space.s6),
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
    final body = onRefresh == null
        ? page
        : RefreshIndicator(onRefresh: onRefresh!, color: colors.pen, backgroundColor: colors.paperRaised, child: page);
    return SafeArea(
      bottom: false,
      child: switch (back) {
        null => body,
        final back => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            back,
            Expanded(child: body),
          ],
        ),
      },
    );
  }
}
