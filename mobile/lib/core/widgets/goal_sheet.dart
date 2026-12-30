import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/daily_goal.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/widgets/write_down.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the reader choose how much to read a day.
Future<void> showGoalSheet(BuildContext context, WidgetRef ref) async {
  final current = ref.read(readerProfileProvider).dailyGoalMinutes;
  final chosen = await showAppSheet<int>(context, builder: (_) => _GoalSheet(current));
  if (chosen == null || chosen == current || !context.mounted) return;
  await writeDown(context, ref, DailyGoalChanged(minutes: chosen));
}

class _GoalSheet extends StatelessWidget {
  const _GoalSheet(this.current);

  final int current;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          AppLocalizations.of(context).daily_goal,
          style: AppText.sectionTitle.copyWith(color: AppColors.of(context).ink),
        ),
      ),
      const SizedBox(height: Space.s3),
      GoalChoice(value: current, onChanged: (minutes) => Navigator.pop(context, minutes)),
    ],
  );
}

/// The goals that can be chosen, one below the other.
class GoalChoice extends StatelessWidget {
  const GoalChoice({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final minutes in DailyGoal.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s3),
          child: SelectBox(
            selected: minutes == value,
            onPressed: () => onChanged(minutes),
            child: Text(
              AppLocalizations.of(context).minutes(minutes),
              style: AppText.body.copyWith(color: AppColors.of(context).ink),
            ),
          ),
        ),
    ],
  );
}
