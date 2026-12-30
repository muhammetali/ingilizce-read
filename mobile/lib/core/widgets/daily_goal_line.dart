import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/progress/today.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How much has been read today, as a line of text and a line of the marker.
class DailyGoalLine extends ConsumerWidget {
  const DailyGoalLine({super.key, required this.style, required this.onPressed});

  /// Of the text.
  final TextStyle style;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final goal = ref.watch(readerProfileProvider.select((profile) => profile.dailyGoalMinutes));
    final read = Duration(seconds: ref.watch(todayProvider).value?.activeSeconds ?? 0);
    final isReached = read.inMinutes >= goal;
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
              Text(isReached ? texts.daily_goal_done : texts.daily_goal_today(read.inMinutes, goal), style: style),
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
