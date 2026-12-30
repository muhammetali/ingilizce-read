import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/features/library/application/library.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final sync = ref.watch(catalogSyncProvider);
    final library = ref.watch(libraryProvider);
    Future<void> again() => ref.read(catalogSyncProvider.notifier).again();
    return TitledPage(
      title: texts.library_title,
      onRefresh: again,
      children: switch (library) {
        AsyncData(value: final units?) when units.isNotEmpty => [
          if (_remark(texts, sync.value) case final remark?) _Remark(remark),
          for (final unit in units) ..._unit(texts, unit),
        ],
        AsyncData(value: _?) => [
          _Below(StateMessage(title: texts.library_empty_title, body: texts.library_empty_body)),
        ],
        // Without a catalog there is only something to say when the search for one has ended.
        AsyncData() when !sync.isLoading => [
          _Below(
            sync.value is UnsupportedSchemaFailure
                ? StateMessage(title: texts.library_failed_title, body: texts.library_update_app)
                : StateMessage(
                    title: texts.library_failed_title,
                    body: texts.library_failed_body,
                    actionLabel: texts.library_failed_action,
                    onAction: again,
                  ),
          ),
        ],
        AsyncError() => [_Below(StateMessage(title: texts.library_failed_title, body: texts.library_unreadable_body))],
        _ => [_Below(Center(child: CircularProgressIndicator(semanticsLabel: texts.library_loading)))],
      },
    );
  }

  static String? _remark(AppLocalizations texts, Failure? failure) => switch (failure) {
    OfflineFailure() || TimeoutFailure() => texts.library_offline,
    UnsupportedSchemaFailure() => texts.library_update_app,
    // Nothing that the reader could do; the next look may find it repaired.
    ServerFailure() || IntegrityFailure() || CancelledFailure() || StorageFailure() || null => null,
  };

  static List<Widget> _unit(AppLocalizations texts, LibraryUnit unit) => [
    const SizedBox(height: Space.s7),
    UnitHeader(
      title: unit.unit.title,
      titleSupport: unit.unit.titleSupport,
      progress: unit.readCount / unit.stories.length,
      progressLabel: texts.library_unit_progress(unit.readCount, unit.stories.length),
      marker: MarkerColor.yellow,
    ),
    const SizedBox(height: Space.s3),
    for (final (index, LibraryStory(:story)) in unit.stories.indexed) ...[
      if (index > 0) const Divider(indent: Space.screen, endIndent: Space.screen),
      StoryRow(
        order: story.sortOrder,
        title: story.title,
        titleSupport: story.titleSupport,
        info: texts.library_story_info((story.durationMs / Duration.millisecondsPerMinute).ceil(), story.wordCount),
        status: const StoryReady(),
      ),
    ],
  ];
}

class _Remark extends StatelessWidget {
  const _Remark(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.screen, Space.s3, Space.screen, 0),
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
