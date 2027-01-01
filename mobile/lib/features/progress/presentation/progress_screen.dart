import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/daily_goal_line.dart';
import 'package:litline/core/widgets/goal_sheet.dart';
import 'package:litline/features/progress/application/progress.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:intl/intl.dart';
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
      wide: true,
      children: switch (ref.watch(progressProvider)) {
        AsyncData(value: Progress(:final days, :final level, :final words)) => [
          Facing(
            // Its first line is as far down as that of a section.
            first: Padding(
              padding: const EdgeInsets.only(top: Space.x5),
              child: DailyGoalLine.large(onPressed: () => unawaited(showGoalSheet(context, ref))),
            ),
            second: _Section(_Streak(days, marker: marker)),
          ),
          ..._twoByTwo([
            if (level != null) _Section(_Level(level, marker: marker)),
            if (words.all > 0)
              _Section(
                Text(texts.progress_words(words.all, words.learned), style: AppText.body.copyWith(color: colors.ink)),
              ),
          ]),
        ],
        AsyncError() => [
          Facing(
            first: Padding(
              padding: const EdgeInsets.only(top: Space.x8),
              child: StateMessage(
                title: texts.progress_failed_title,
                body: texts.catalog_unreadable_body,
                actionLabel: texts.try_again,
                onAction: () => readProgressAgain(ref),
              ),
            ),
          ),
        ],
        // The phone answers before the eye would see a sign of waiting.
        AsyncLoading() => const [],
      },
    );
  }
}

/// The parts in their order, two of them side by side where the window has the room.
List<Widget> _twoByTwo(List<Widget> parts) => [
  for (var first = 0; first < parts.length; first += 2)
    Facing(first: parts[first], second: first + 1 < parts.length ? parts[first + 1] : null),
];

class _Section extends StatelessWidget {
  const _Section(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.fromLTRB(context.gutter, Space.x8, context.gutter, 0), child: child);
}

class _Streak extends StatelessWidget {
  const _Streak(this.days, {required this.marker});

  final GoalDays days;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    // They begin with Sunday. One letter is not enough: in Turkish three days begin with P.
    final names = DateFormat.E(texts.localeName).dateSymbols.STANDALONESHORTWEEKDAYS;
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
        const SizedBox(height: Space.x4),
        Semantics(
          container: true,
          label: texts.progress_week(week.where(days.isReached).length),
          excludeSemantics: true,
          child: Row(
            children: [
              for (final day in week) ...[
                if (day != week.first) const SizedBox(width: Space.x2),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        names[day.weekday % DateTime.daysPerWeek],
                        // Seven of them have to stand side by side on the smallest phone.
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                        style: day == days.today
                            ? AppText.tabSelected.copyWith(color: colors.ink)
                            : AppText.caption.copyWith(color: colors.pencil),
                      ),
                      const SizedBox(height: Space.x1),
                      ProgressLine(value: days.partOn(day), marker: marker, semanticLabel: ''),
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
              const SizedBox(width: Space.x2),
              Expanded(
                child: Text(level.title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
              ),
            ],
          ),
          const SizedBox(height: Space.x2),
          ExcludeSemantics(
            child: Text(stories, style: AppText.body.copyWith(color: colors.pencil)),
          ),
          const SizedBox(height: Space.x2),
          ProgressLine(value: read / all, marker: marker, semanticLabel: stories),
        ],
      ),
    );
  }
}
