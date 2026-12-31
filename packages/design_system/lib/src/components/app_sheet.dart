import 'package:design_system/src/colors.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The bottom sheet used everywhere: raised paper, a grip, and a dimmed page. It lies over the tabs as well.
///
/// With a [footer] it is as high as it can be, and the footer stays at its lower end.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, WidgetBuilder? footer}) {
  final screen = MediaQuery.sizeOf(Navigator.of(context, rootNavigator: true).context);
  return showModalBottomSheet<T>(
    context: context,
    // A long sheet, too, can be left by touching the page behind it.
    constraints: BoxConstraints(
      maxWidth: PageLayout.column,
      maxHeight: screen.height - MediaQuery.paddingOf(context).top - Sizes.tapTarget,
    ),
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _SheetPaper(builder: builder, footer: footer),
  );
}

/// Reads the colours while showing, so a theme picked in the sheet applies to it.
class _SheetPaper extends StatelessWidget {
  const _SheetPaper({required this.builder, required this.footer});

  final WidgetBuilder builder;
  final WidgetBuilder? footer;

  static const _corners = BorderRadius.vertical(top: Radius.circular(Radii.sheet));

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final gutter = context.gutter;
    // The padding is what is left of the safe area once the keyboard is up.
    final below = MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: floatingPaper(colors, _corners),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: _corners,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: footer == null ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Outside the scrolling part, so that a long sheet can still be pulled down.
            Center(
              child: Container(
                width: Sizes.grip.width,
                height: Sizes.grip.height,
                margin: const EdgeInsets.only(top: Space.x2, bottom: Space.x4),
                decoration: BoxDecoration(color: colors.rule, borderRadius: BorderRadius.circular(Radii.pill)),
              ),
            ),
            Flexible(
              fit: footer == null ? FlexFit.loose : FlexFit.tight,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(gutter, 0, gutter, footer == null ? Space.x6 + below : 0),
                child: builder(context),
              ),
            ),
            if (footer case final footer?)
              Padding(padding: EdgeInsets.fromLTRB(gutter, Space.x4, gutter, Space.x4 + below), child: footer(context)),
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
            constraints: const BoxConstraints(minHeight: Sizes.control),
            child: Row(
              children: [
                Icon(icon, color: colors.pencil),
                const SizedBox(width: Space.x4),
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
