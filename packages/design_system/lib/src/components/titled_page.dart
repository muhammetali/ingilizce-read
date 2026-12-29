import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A page that scrolls under its title. On a tablet it is a column in the middle.
class TitledPage extends StatelessWidget {
  const TitledPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Space.readingColumn),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: Space.s6),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: Semantics(
                header: true,
                child: Text(title, style: AppText.screenTitle.copyWith(color: AppColors.of(context).ink)),
              ),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}
