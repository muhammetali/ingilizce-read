import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Says on the page [child] that the goal of the day is reached: once, and only while nothing lies over the page.
class GoalNotice extends ConsumerWidget {
  const GoalNotice({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isNew = ref.watch(goalNewsProvider);
    if (isNew && (ModalRoute.isCurrentOf(context) ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !ref.read(goalNewsProvider.notifier).take()) return;
        showAppToast(context, AppLocalizations.of(context).daily_goal_done);
      });
    }
    return child;
  }
}
