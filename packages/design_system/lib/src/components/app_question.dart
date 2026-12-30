import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/app_button.dart';
import 'package:design_system/src/components/app_sheet.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before something is lost. Whoever pulls the sheet away has not agreed.
Future<bool> askBeforeLosing(
  BuildContext context, {
  required String title,
  required String body,
  required String agree,
  required String keep,
}) async {
  final agreed = await showAppSheet<bool>(
    context,
    builder: (context) {
      final colors = AppColors.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          ),
          const SizedBox(height: Space.s2),
          Text(body, style: AppText.body.copyWith(color: colors.pencil)),
          const SizedBox(height: Space.s6),
          AppButton(label: keep, onPressed: () => Navigator.pop(context, false)),
          const SizedBox(height: Space.s2),
          AppButton(label: agree, kind: AppButtonKind.text, onPressed: () => Navigator.pop(context, true)),
        ],
      );
    },
  );
  return agreed ?? false;
}
