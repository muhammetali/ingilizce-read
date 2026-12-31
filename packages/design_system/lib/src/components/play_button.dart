import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// The big round button that lets something be heard.
class PlayButton extends StatelessWidget {
  const PlayButton({super.key, required this.label, required this.onPressed, this.playing = false});

  final String label;
  final VoidCallback onPressed;

  /// Whether a press stops the sound.
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: label,
      iconSize: Sizes.iconLarge,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(Sizes.control),
        backgroundColor: colors.action,
        foregroundColor: colors.onAction,
      ).copyWith(overlayColor: WidgetStatePropertyAll(colors.pressed)),
      icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
    );
  }
}
