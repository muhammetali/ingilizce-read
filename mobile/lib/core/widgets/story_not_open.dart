import 'package:design_system/design_system.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/widgets/story_failure_text.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose story is on its way, or could not be opened because of [error].
class StoryNotOpen extends StatelessWidget {
  const StoryNotOpen({super.key, this.error, required this.onRetry, required this.onClose});

  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ReadingColumn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LeaveButton(label: texts.close, onPressed: onClose),
              Expanded(
                child: switch (error) {
                  null => Center(child: CircularProgressIndicator(semanticsLabel: texts.story_opening)),
                  final Failure failure => StateMessage(
                    title: texts.story_not_opened_title,
                    body: storyFailureText(texts, failure),
                    actionLabel: texts.try_again,
                    onAction: onRetry,
                  ),
                  // The database of the phone cannot be read; asking once more is no help then.
                  _ => StateMessage(title: texts.story_not_opened_title, body: texts.catalog_unreadable_body),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
