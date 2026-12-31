import 'package:design_system/design_system.dart';
import 'package:go_router/go_router.dart';
import 'package:litline/core/widgets/goal_notice.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The frame around the three main screens.
class Tabs extends StatelessWidget {
  const Tabs({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return TabFrame(
      selected: shell.currentIndex,
      // A tap on the open tab leads back to its first page.
      onSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
      tabs: [
        (icon: Icons.menu_book_rounded, label: texts.library_title),
        (icon: Icons.style_rounded, label: texts.review_title),
        (icon: Icons.insights_rounded, label: texts.progress_title),
      ],
      child: GoalNotice(child: shell),
    );
  }
}
