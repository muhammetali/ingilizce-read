import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The bottom sheet used everywhere: raised paper, a grip, and a dimmed page. It lies over the tabs as well.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  final screen = MediaQuery.sizeOf(Navigator.of(context, rootNavigator: true).context);
  return showModalBottomSheet<T>(
    context: context,
    // A long sheet, too, can be left by touching the page behind it.
    constraints: BoxConstraints(
      maxWidth: Space.readingColumn,
      maxHeight: screen.height - MediaQuery.paddingOf(context).top - Space.tapTarget,
    ),
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _SheetPaper(builder: builder),
  );
}

/// Reads the colours while showing, so a theme picked in the sheet applies to it.
class _SheetPaper extends StatelessWidget {
  const _SheetPaper({required this.builder});

  final WidgetBuilder builder;

  static const _corners = BorderRadius.vertical(top: Radius.circular(Radii.sheet));

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // The padding is what is left of the safe area once the keyboard is up.
    final below = MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: floatingPaper(colors, _corners),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: _corners,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Outside the scrolling part, so that a long sheet can still be pulled down.
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: Space.s2, bottom: Space.s4),
                decoration: BoxDecoration(color: colors.rule, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(Space.screen, 0, Space.screen, Space.s6 + below),
                child: builder(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Something that can be done from a sheet: a whole line of it. Its icon stands where the texts of the sheet begin.
class SheetAction extends StatelessWidget {
  const SheetAction({super.key, required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.choice),
            child: Row(
              children: [
                Icon(icon, color: colors.pencil),
                const SizedBox(width: Space.s4),
                Expanded(
                  child: Text(label, style: AppText.body.copyWith(color: colors.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
