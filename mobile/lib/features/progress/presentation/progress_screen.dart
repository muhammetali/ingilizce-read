import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/daily_goal_line.dart';
import 'package:litline/core/widgets/goal_sheet.dart';
import 'package:litline/features/progress/application/progress.dart';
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
    final marker = ref.watch(preferencesProvider.select((preferences) => preferences.marker));
    return TitledPage(
      title: texts.progress_title,
      action: IconButton(
        onPressed: onSettings,
        tooltip: texts.settings_title,
        color: colors.ink,
        icon: const Icon(Icons.settings_rounded),
      ),
      children: switch (ref.watch(progressProvider)) {
        AsyncData(value: Progress(:final days, :final level, :final words)) => [
          const SizedBox(height: Space.s4),
          DailyGoalLine.large(onPressed: () => unawaited(showGoalSheet(context, ref))),
          _Section(_Streak(days, marker: marker)),
          if (level != null) _Section(_Level(level, marker: marker)),
          if (words.all > 0)
            _Section(
              Text(texts.progress_words(words.all, words.learned), style: AppText.body.copyWith(color: colors.ink)),
            ),
        ],
        AsyncError() => [
          const SizedBox(height: Space.s7),
          StateMessage(title: texts.progress_failed_title, body: texts.catalog_unreadable_body),
        ],
        // The phone answers before the eye would see a sign of waiting.
        AsyncLoading() => const [],
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(Space.screen, Space.s7, Space.screen, 0), child: child);
}

class _Streak extends StatelessWidget {
  const _Streak(this.days, {required this.marker});

  final GoalDays days;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    // They begin with Sunday.
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final week = days.week;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(texts.progress_streak, style: AppText.sectionTitle.copyWith(color: colors.ink)),
              Figure('${days.streak}', unit: texts.progress_days(days.streak)),
            ],
          ),
        ),
        const SizedBox(height: Space.s4),
        Semantics(
          container: true,
          label: texts.progress_week(week.where(days.isReached).length),
          excludeSemantics: true,
          child: Row(
            children: [
              for (final day in week) ...[
                if (day != week.first) const SizedBox(width: Space.s2),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        names[day.weekday % DateTime.daysPerWeek],
                        style: day == days.today
                            ? AppText.tabSelected.copyWith(color: colors.ink)
                            : AppText.caption.copyWith(color: colors.pencil),
                      ),
                      const SizedBox(height: Space.s1),
                      ProgressLine(value: days.isReached(day) ? 1 : 0, marker: marker, semanticLabel: ''),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Level extends StatelessWidget {
  const _Level(this.progress, {required this.marker});

  final LevelProgress progress;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (:level, :read, :all) = progress;
    final stories = texts.progress_stories(read, all);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LevelChip(code: level.code),
              const SizedBox(width: Space.s2),
              Expanded(
                child: Text(level.title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          ExcludeSemantics(
            child: Text(stories, style: AppText.body.copyWith(color: colors.pencil)),
          ),
          const SizedBox(height: Space.s2),
          ProgressLine(value: read / all, marker: marker, semanticLabel: stories),
        ],
      ),
    );
  }
}
