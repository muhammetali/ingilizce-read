import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/reading_column.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Leads to the page before. Stands at the upper corner of the column.
class BackArrow extends StatelessWidget {
  const BackArrow({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: Space.x2, top: Space.x1, bottom: Space.x1),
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
  const TitledPage({
    super.key,
    required this.title,
    this.back,
    this.action,
    required this.children,
    this.onRefresh,
    this.buildsAhead = false,
  });

  final String title;

  /// Above the title, on a page that was opened from another one. It does not scroll away.
  final BackArrow? back;

  /// At the end of the line of the title.
  final Widget? action;
  final List<Widget> children;
  final RefreshCallback? onRefresh;

  /// Whether the next screen of a long page is built before the reader is there, for something that takes its time.
  final bool buildsAhead;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // As wide as the screen, so that it can be scrolled beside the column as well.
    final page = Builder(
      builder: (context) {
        final layout = PageLayout.of(context);
        return ListView(
          scrollCacheExtent: buildsAhead ? const ScrollCacheExtent.viewport(1) : null,
          padding: EdgeInsetsDirectional.fromSTEB(
            layout.marginStart,
            back == null ? Space.x6 : Space.x2,
            layout.marginEnd,
            Space.x6,
          ),
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.gutter),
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
        );
      },
    );
    final body = onRefresh == null
        ? page
        : RefreshIndicator(
            onRefresh: onRefresh!,
            color: colors.action,
            backgroundColor: colors.paperRaised,
            child: page,
          );
    return SafeArea(
      bottom: false,
      child: switch (back) {
        null => body,
        final back => Column(
          children: [
            ReadingColumn(
              child: Align(alignment: AlignmentDirectional.centerStart, heightFactor: 1, child: back),
            ),
            Expanded(child: body),
          ],
        ),
      },
    );
  }
}
