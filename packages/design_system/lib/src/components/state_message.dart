import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/app_button.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows when it is empty, offline or failed: what happened and what to do.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.title, required this.body, this.actionLabel, this.onAction})
    : assert((actionLabel == null) == (onAction == null), 'A button needs both its text and what it does.');

  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.screen,
          // In the upper third of a screen; right at the top where the height is open.
          constraints.hasBoundedHeight ? constraints.maxHeight / 6 : 0,
          Space.screen,
          Space.s6,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
            ),
            const SizedBox(height: Space.s1),
            Text(body, style: AppText.body.copyWith(color: colors.pencil)),
            if (actionLabel != null) ...[
              const SizedBox(height: Space.s5),
              AppButton(label: actionLabel!, kind: AppButtonKind.secondary, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
