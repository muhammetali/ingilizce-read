import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/ads/ad_gate.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/catalog_missing.dart';
import 'package:litline/core/widgets/daily_goal_line.dart';
import 'package:litline/core/widgets/level_sheet.dart';
import 'package:litline/core/widgets/story_failure_text.dart';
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
      if (failure is! CancelledFailure) showAppToast(context, storyFailureText(texts, failure));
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
    // Side by side, a part is built whole; on a phone every row stays an entry of the list of its own.
    final isWide = PageLayout.of(context).hasSpread;
    return TitledPage(
      title: texts.library_title,
      action: level == null ? null : _LevelButton(code: level, onPressed: _showLevels),
      onRefresh: ref.read(catalogSyncProvider.notifier).again,
      // An ad comes in only where the reader has not been yet.
      buildsAhead: true,
      wide: true,
      children: switch (ref.watch(libraryProvider)) {
        AsyncData(value: final library?) => _parts(
          isWide: isWide,
          today: [
            DailyGoalLine(onPressed: widget.onProgress),
            if (_remark(texts, sync.value) case final remark?) _Remark(remark),
          ],
          next: [
            if (library.unfinished ?? library.next case final story?) ...[
              _SectionTitle(
                library.unfinished == null ? texts.library_next : texts.library_continue,
                isBesideToday: isWide,
              ),
              _row(story),
            ],
          ],
          units: _units(texts, library.units),
          empty: StateMessage(title: texts.library_empty_title, body: texts.library_empty_body),
        ),
        AsyncData() => const [Facing(first: _Below(CatalogMissing()))],
        AsyncError() => const [Facing(first: _Below(CatalogMissing(unreadable: true)))],
        // The phone answers before the eye would see a sign of waiting.
        AsyncLoading() => const [],
      },
    );
  }

  /// The page in the order in which it is read. With room for two columns it is an open book: the story to go on with
  /// stands beside today's goal, and the units two by two.
  static List<Widget> _parts({
    required bool isWide,
    required List<Widget> today,
    required List<Widget> next,
    required List<List<Widget>> units,
    required Widget empty,
  }) => [
    if (isWide) ...[
      Facing(first: _Part(today), second: next.isEmpty ? null : _Part(next)),
      for (var first = 0; first < units.length; first += 2)
        Facing(first: _Part(units[first]), second: first + 1 < units.length ? _Part(units[first + 1]) : null),
    ] else ...[
      ...today,
      ...next,
      for (final unit in units) ...unit,
    ],
    if (units.isEmpty) Facing(first: _Below(empty)),
  ];

  static String? _remark(AppLocalizations texts, Failure? failure) => switch (failure) {
    OfflineFailure() || TimeoutFailure() => texts.library_offline,
    UnsupportedSchemaFailure() => texts.catalog_update_app,
    // Nothing that the reader could do; the next look may find it repaired.
    ServerFailure() || IntegrityFailure() || CancelledFailure() || StorageFailure() || null => null,
  };

  List<List<Widget>> _units(AppLocalizations texts, List<LibraryUnit> units) {
    final parts = <List<Widget>>[];
    var above = 0;
    for (final unit in units) {
      parts.add(_unit(texts, unit, above: above));
      above += unit.stories.length;
    }
    return parts;
  }

  /// [above] is how many stories come before this unit.
  List<Widget> _unit(AppLocalizations texts, LibraryUnit unit, {required int above}) => [
    const SizedBox(height: Space.x8),
    UnitHeader(
      title: unit.unit.title,
      titleSupport: unit.unit.titleSupport,
      progress: unit.readCount / unit.stories.length,
      progressLabel: texts.library_unit_progress(unit.readCount, unit.stories.length),
      marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
    ),
    const SizedBox(height: Space.x3),
    for (final (index, story) in unit.stories.indexed) ...[
      if (index > 0) Divider(indent: context.gutter, endIndent: context.gutter),
      _row(story),
      ?ref.watch(adGateProvider).underLibraryRow(above + index + 1, isLastOfUnit: index == unit.stories.length - 1),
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
        constraints: const BoxConstraints(minHeight: Sizes.tapTarget, minWidth: Sizes.tapTarget),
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

/// Some parts of the page, one below the other, as one of two columns.
class _Part extends StatelessWidget {
  const _Part(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.isBesideToday});

  final String text;

  /// Whether it begins a column beside today's goal, and so begins where that does.
  final bool isBesideToday;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(context.gutter, isBesideToday ? Space.x3 : Space.x5, context.gutter, 0),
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
    padding: EdgeInsets.fromLTRB(context.gutter, Space.x1, context.gutter, 0),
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
    padding: const EdgeInsets.only(top: Space.x8),
    child: child,
  );
}
