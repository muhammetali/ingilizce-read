import 'dart:math' as math;

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/learned_text.dart';
import 'package:design_system/src/metrics.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The shape of the highlighter around a piece of text: one stroke of a pen with a slanted tip, as in the sign of the
/// app. Its upper edge is moved to the right and its lower edge to the left, so that it stays in the middle of the text.
Path markerAround(Rect text) {
  final top = text.top - Sizes.markerAbove;
  final bottom = text.bottom + Sizes.markerAbove;
  final lean = (bottom - top) * Sizes.markerSlant / 2;
  // However large the letters are, none of them is cut by a slanted end.
  final beside = math.max(Sizes.markerBeside, lean);
  final left = text.left - beside;
  final right = text.right + beside;
  return Path()..addPolygon([
    Offset(left + lean, top),
    Offset(right + lean, top),
    Offset(right - lean, bottom),
    Offset(left - lean, bottom),
  ], true);
}

/// A text in the language being learned with the highlighter behind it, line by line: a finished story, or a word in its sentence.
class MarkerStroke extends StatefulWidget {
  const MarkerStroke({
    super.key,
    required this.text,
    required this.style,
    required this.marker,
    this.range,
    this.progress = 1,
    this.drawIn = false,
  });

  final String text;
  final TextStyle style;
  final MarkerColor marker;

  /// The part that is marked; null for the whole text.
  final TextRange? range;

  /// How much of it is marked, from 0 to 1. A change is drawn like a stroke of the pen.
  final double progress;

  /// Draw the stroke once the page or the sheet with the text has arrived. Only for the end of a story.
  final bool drawIn;

  @override
  State<MarkerStroke> createState() => _MarkerStrokeState();
}

class _MarkerStrokeState extends State<MarkerStroke> {
  late bool _isHeldBack = widget.drawIn;
  Animation<double>? _arrival;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isHeldBack) return;
    _arrival?.removeStatusListener(_onArrival);
    _arrival = ModalRoute.of(context)?.animation?..addStatusListener(_onArrival);
    _isHeldBack = !(_arrival?.isCompleted ?? true);
  }

  @override
  void dispose() {
    _arrival?.removeStatusListener(_onArrival);
    super.dispose();
  }

  void _onArrival(AnimationStatus status) {
    if (status.isCompleted && _isHeldBack) setState(() => _isHeldBack = false);
  }

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(context).markerFill(widget.marker);
    final locale = LearnedLanguage.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: widget.drawIn ? 0 : widget.progress, end: _isHeldBack ? 0 : widget.progress),
      duration: Motion.of(context, Motion.stroke),
      curve: Motion.curve,
      builder: (context, value, child) =>
          _Marked(color: color, range: widget.range, progress: value, child: child! as RichText),
      child: RichText(
        text: TextSpan(text: widget.text, style: widget.style, locale: locale),
        locale: locale,
        textScaler: MediaQuery.textScalerOf(context),
      ),
    );
  }
}

class _Marked extends SingleChildRenderObjectWidget {
  const _Marked({required this.color, required this.range, required this.progress, required RichText super.child});

  final Color color;
  final TextRange? range;
  final double progress;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMarked(color, range, progress);

  @override
  void updateRenderObject(BuildContext context, _RenderMarked renderObject) =>
      renderObject.update(color, range, progress);
}

class _RenderMarked extends RenderProxyBox {
  _RenderMarked(this._color, this._range, this._progress);

  Color _color;
  TextRange? _range;
  double _progress;

  void update(Color color, TextRange? range, double progress) {
    if (color == _color && range == _range && progress == _progress) return;
    _color = color;
    _range = range;
    _progress = progress;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = child! as RenderParagraph;
    final marked = _range ?? TextRange(start: 0, end: paragraph.text.toPlainText().length);
    final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: marked.start, extentOffset: marked.end));
    var left = _progress * boxes.fold<double>(0, (sum, box) => sum + box.right - box.left);
    // One path: where two lines touch, a see-through pen must not get darker.
    final path = Path();
    for (final box in boxes) {
      if (left <= 0) break;
      final width = math.min(left, box.right - box.left);
      left -= width;
      final start = box.direction == TextDirection.ltr ? box.left : box.right - width;
      path.addPath(markerAround(Rect.fromLTWH(start, box.top, width, box.bottom - box.top)), Offset.zero);
    }
    context.canvas.drawPath(path.shift(offset), Paint()..color = _color);
    super.paint(context, offset);
  }
}
