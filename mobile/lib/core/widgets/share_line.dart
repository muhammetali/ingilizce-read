import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';

/// How much of something went well, as a stroke of the highlighter that is drawn once, when its page comes. The words
/// above it say the same, so a screen reader passes over it.
class ShareLine extends StatefulWidget {
  const ShareLine({super.key, required this.part, required this.of, required this.marker});

  final int part;
  final int of;
  final MarkerColor marker;

  @override
  State<ShareLine> createState() => _ShareLineState();
}

class _ShareLineState extends State<ShareLine> {
  bool _isDrawn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _isDrawn = true);
    });
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ProgressLine(value: _isDrawn ? widget.part / widget.of : 0, marker: widget.marker, semanticLabel: ''),
  );
}
