import 'package:go_router/go_router.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The frame around the three main screens.
class Tabs extends StatelessWidget {
  const Tabs({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(),
          NavigationBar(
            selectedIndex: shell.currentIndex,
            // A tap on the open tab leads back to its first page.
            onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.menu_book_rounded), label: texts.library_title),
              NavigationDestination(icon: const Icon(Icons.style_rounded), label: texts.review_title),
              NavigationDestination(icon: const Icon(Icons.insights_rounded), label: texts.progress_title),
            ],
          ),
        ],
      ),
    );
  }
}
