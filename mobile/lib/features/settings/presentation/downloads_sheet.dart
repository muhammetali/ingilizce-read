import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How much room the stories take, as the phones count it: a million bytes are a megabyte.
String downloadsSize(AppLocalizations texts, Iterable<StoredStory> stories) =>
    texts.downloads_size((stories.fold(0, (sum, story) => sum + story.bytes) / 1e6).ceil());

/// Shows what the stories on the phone take up, and throws them away if the reader wants that.
Future<void> showDownloads(BuildContext context, WidgetRef ref) async {
  final wantsRemoval = await showAppSheet<bool>(context, builder: (_) => const _Downloads());
  if (wantsRemoval != true || !context.mounted) return;
  final texts = AppLocalizations.of(context);
  final agrees = await askBeforeLosing(
    context,
    title: texts.downloads_remove_title,
    body: texts.downloads_remove_body,
    agree: texts.downloads_remove_agree,
    keep: texts.cancel,
  );
  if (!agrees || !context.mounted) return;
  try {
    await ref.read(storedStoriesProvider).removeAll();
  } on Exception catch (error, stack) {
    logError(error, stack);
    if (context.mounted) showAppToast(context, texts.downloads_remove_failed);
  }
}

class _Downloads extends ConsumerWidget {
  const _Downloads();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final stories = ref.watch(storiesOnPhoneProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(texts.downloads_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        const SizedBox(height: Space.x2),
        ...switch (stories) {
          AsyncValue(value: final stories?) => [
            Text(
              stories.isEmpty
                  ? texts.downloads_none
                  : texts.downloads_summary(stories.length, downloadsSize(texts, stories.values)),
              style: AppText.body.copyWith(color: colors.pencil),
            ),
            if (stories.isNotEmpty) ...[
              const SizedBox(height: Space.x3),
              SheetAction(
                icon: Icons.delete_outline_rounded,
                label: texts.downloads_remove,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ],
          // Not known is not none.
          AsyncError() => [Text(texts.downloads_unreadable, style: AppText.body.copyWith(color: colors.pencil))],
          // The phone answers before the eye would see a sign of waiting.
          _ => const [],
        },
      ],
    );
  }
}
