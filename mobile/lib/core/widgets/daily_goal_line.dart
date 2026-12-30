import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How much has been read today, as a line of text and a line of the marker.
class DailyGoalLine extends ConsumerWidget {
  const DailyGoalLine({super.key, required this.onPressed}) : _isLarge = false;

  /// With a title of its own and the minutes in large figures.
  const DailyGoalLine.large({super.key, required this.onPressed}) : _isLarge = true;

  final VoidCallback onPressed;
  final bool _isLarge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final goal = ref.watch(readerProfileProvider.select((profile) => profile.dailyGoalMinutes));
    final days = ref.watch(goalDaysProvider).value;
    final read = days?.readToday ?? Duration.zero;
    final isReached = days?.isReached(days.today) ?? false;
    final label = isReached ? texts.daily_goal_done : texts.daily_goal_label(read.inMinutes, goal);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen, vertical: Space.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLarge) ...[
                Text(texts.progress_today, style: AppText.sectionTitle.copyWith(color: colors.ink)),
                Figure.small(texts.position(read.inMinutes, goal), unit: texts.progress_minutes(goal)),
              ] else
                Text(
                  isReached ? texts.daily_goal_done : texts.daily_goal_today(read.inMinutes, goal),
                  style: AppText.caption.copyWith(color: colors.pencil),
                ),
              const SizedBox(height: Space.s2),
              ProgressLine(
                value: read.inSeconds / Duration(minutes: goal).inSeconds,
                marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
                semanticLabel: label,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
