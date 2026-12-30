import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/progress/today.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/catalog_missing.dart';
import 'package:litline/core/widgets/level_sheet.dart';
import 'package:litline/features/library/application/library.dart';
import 'package:litline/features/library/application/story_choice.dart';
import 'package:litline/features/library/presentation/library_story_row.dart';
import 'package:litline/features/library/presentation/story_sheet.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, required this.onStory, required this.onProgress});

  final void Function(String storyId, {required bool fromStart}) onStory;
  final VoidCallback onProgress;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  Future<void> _open(LibraryStory story, {bool fromStart = false}) async {
    try {
      final isWaitedFor = await ref.read(storyChoiceProvider).choose(story.story.id);
      if (isWaitedFor && mounted) widget.onStory(story.story.id, fromStart: fromStart);
    } on Failure catch (failure) {
      if (!mounted) return;
      final texts = AppLocalizations.of(context);
      final reason = switch (failure) {
        CancelledFailure() => null,
        OfflineFailure() => texts.library_download_offline,
        StorageFailure() => texts.library_download_full,
        UnsupportedSchemaFailure() => texts.catalog_update_app,
        TimeoutFailure() || ServerFailure() || IntegrityFailure() => texts.library_download_failed,
      };
      if (reason != null) showAppToast(context, reason);
    }
  }

  void _showOptions(LibraryStory story) {
    ref.read(storyChoiceProvider).forget();
    showStorySheet(context, story, onRestart: () => _open(story, fromStart: true));
  }

  void _showLevels() {
    ref.read(storyChoiceProvider).forget();
    showLevelSheet(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final sync = ref.watch(catalogSyncProvider);
    final level = ref.watch(readerProfileProvider.select((profile) => profile.level));
    return TitledPage(
      title: texts.library_title,
      action: level == null ? null : _LevelButton(code: level, onPressed: _showLevels),
      onRefresh: ref.read(catalogSyncProvider.notifier).again,
      children: switch (ref.watch(libraryProvider)) {
        AsyncData(value: final library?) => [
          _DailyGoal(onPressed: widget.onProgress),
          if (_remark(texts, sync.value) case final remark?) _Remark(remark),
          if (library.unfinished ?? library.next case final story?) ...[
            _SectionTitle(library.unfinished == null ? texts.library_next : texts.library_continue),
            _row(story),
          ],
          for (final unit in library.units) ..._unit(texts, unit),
          if (library.units.isEmpty)
            _Below(StateMessage(title: texts.library_empty_title, body: texts.library_empty_body)),
        ],
        AsyncData() => const [_Below(CatalogMissing())],
        AsyncError() => const [_Below(CatalogMissing(unreadable: true))],
        // The phone answers before the eye would see a sign of waiting.
        AsyncLoading() => const [],
      },
    );
  }

  static String? _remark(AppLocalizations texts, Failure? failure) => switch (failure) {
    OfflineFailure() || TimeoutFailure() => texts.library_offline,
    UnsupportedSchemaFailure() => texts.catalog_update_app,
    // Nothing that the reader could do; the next look may find it repaired.
    ServerFailure() || IntegrityFailure() || CancelledFailure() || StorageFailure() || null => null,
  };

  List<Widget> _unit(AppLocalizations texts, LibraryUnit unit) => [
    const SizedBox(height: Space.s7),
    UnitHeader(
      title: unit.unit.title,
      titleSupport: unit.unit.titleSupport,
      progress: unit.readCount / unit.stories.length,
      progressLabel: texts.library_unit_progress(unit.readCount, unit.stories.length),
      marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
    ),
    const SizedBox(height: Space.s3),
    for (final (index, story) in unit.stories.indexed) ...[
      if (index > 0) const Divider(indent: Space.screen, endIndent: Space.screen),
      _row(story),
    ],
  ];

  Widget _row(LibraryStory story) =>
      LibraryStoryRow(story, onTap: () => _open(story), onLongPress: () => _showOptions(story));
}

class _LevelButton extends StatelessWidget {
  const _LevelButton({required this.code, required this.onPressed});

  final String code;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).library_level(code),
    excludeSemantics: true,
    onTap: onPressed,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(Radii.control),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.tapTarget, minWidth: Space.tapTarget),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LevelChip(code: code),
            Icon(Icons.arrow_drop_down_rounded, color: AppColors.of(context).pencil),
          ],
        ),
      ),
    ),
  );
}

/// How much has been read today. It leads to the progress of the reader.
class _DailyGoal extends ConsumerWidget {
  const _DailyGoal({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final goal = ref.watch(readerProfileProvider.select((profile) => profile.dailyGoalMinutes));
    final read = Duration(seconds: ref.watch(todayProvider).value?.activeSeconds ?? 0);
    final isReached = read.inMinutes >= goal;
    final label = isReached ? texts.library_goal_done : texts.library_goal_label(read.inMinutes, goal);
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
              Text(
                isReached ? texts.library_goal_done : texts.library_goal(read.inMinutes, goal),
                style: AppText.caption.copyWith(color: AppColors.of(context).pencil),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.screen, Space.s5, Space.screen, 0),
    child: Semantics(
      header: true,
      child: Text(text, style: AppText.sectionTitle.copyWith(color: AppColors.of(context).ink)),
    ),
  );
}

class _Remark extends StatelessWidget {
  const _Remark(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.screen, Space.s1, Space.screen, 0),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
    ),
  );
}

class _Below extends StatelessWidget {
  const _Below(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s7),
    child: child,
  );
}
