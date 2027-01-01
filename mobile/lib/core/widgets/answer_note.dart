import 'package:design_system/design_system.dart';
import 'package:litline/core/widgets/appearing.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What there is to say once a question is answered. It brings itself into sight: on a small phone it comes below what
/// can be seen.
class AnswerNote extends StatefulWidget {
  const AnswerNote({super.key, this.isRight, required this.child});

  /// Whether the answer was right, for a screen reader. Null when nobody has judged it.
  final bool? isRight;
  final Widget child;

  @override
  State<AnswerNote> createState() => _AnswerNoteState();
}

class _AnswerNoteState extends State<AnswerNote> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: Motion.of(context, Motion.standard),
        curve: Motion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: switch (widget.isRight) {
        null => null,
        true => texts.answer_right,
        false => texts.answer_wrong,
      },
      child: Padding(
        padding: const EdgeInsets.only(top: Space.x3),
        child: Appearing(child: widget.child),
      ),
    );
  }
}
