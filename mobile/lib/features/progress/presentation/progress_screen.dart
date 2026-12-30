import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/widgets/daily_goal_line.dart';
import 'package:litline/core/widgets/goal_sheet.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How far the reader is, and the way to the settings.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key, required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return TitledPage(
      title: texts.progress_title,
      action: IconButton(
        onPressed: onSettings,
        tooltip: texts.settings_title,
        color: colors.ink,
        icon: const Icon(Icons.settings_rounded),
      ),
      children: [
        const SizedBox(height: Space.s4),
        DailyGoalLine(
          style: AppText.body.copyWith(color: colors.ink),
          onPressed: () => unawaited(showGoalSheet(context, ref)),
        ),
      ],
    );
  }
}
