import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

/// For a sheet whose choices hold at once.
mixin KeepsChoices<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Whether the last choice could not be kept.
  bool isLost = false;

  Future<void> choose<T extends Object>(Choice<T> choice, T value) async {
    final isKept = await attempt(ref.read(preferencesStoreProvider).choose(choice, value));
    if (mounted) setState(() => isLost = !isKept);
  }
}

/// Says in a sheet why a choice does not hold. A toast would lie behind the sheet.
class ChoiceWarning extends StatelessWidget {
  const ChoiceWarning(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: AppText.caption.copyWith(color: AppColors.of(context).wrong)),
  );
}

/// One thing that can be chosen in a sheet, with its name above it.
class NamedChoice extends StatelessWidget {
  const NamedChoice({super.key, required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s4),
    // Said before the first of its choices.
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: AppText.label.copyWith(color: AppColors.of(context).ink)),
          const SizedBox(height: Space.s2),
          child,
        ],
      ),
    ),
  );
}
