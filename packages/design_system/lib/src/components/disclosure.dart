import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/learned_text.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A line that opens what belongs to it when it is touched, and closes it again.
class Disclosure extends StatefulWidget {
  const Disclosure({super.key, required this.title, this.english = false, required this.child});

  final String title;

  /// English is set in the reading typeface.
  final bool english;
  final Widget child;

  @override
  State<Disclosure> createState() => _DisclosureState();
}

class _DisclosureState extends State<Disclosure> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration = Motion.of(context, Motion.standard);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            expanded: _isOpen,
            child: InkWell(
              onTap: () => setState(() => _isOpen = !_isOpen),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.control),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.x2),
                        child: widget.english
                            ? LearnedText(widget.title, style: AppText.bodyEnglish.copyWith(color: colors.ink))
                            : Text(widget.title, style: AppText.body.copyWith(color: colors.ink)),
                      ),
                    ),
                    const SizedBox(width: Space.x3),
                    AnimatedRotation(
                      turns: _isOpen ? 0.5 : 0,
                      duration: duration,
                      curve: Motion.curve,
                      child: Icon(Icons.expand_more_rounded, color: colors.pencil),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: _isOpen
              ? Padding(
                  padding: const EdgeInsets.only(bottom: Space.x4),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
