import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:reader/src/locate.dart';
import 'package:reader/src/models.dart';

/// One sentence as a single piece of rich text, with the highlighter behind it.
///
/// A new active word only repaints this sentence; nothing is rebuilt.
class SentenceText extends StatefulWidget {
  const SentenceText({
    super.key,
    required this.sentence,
    required this.style,
    required this.markerColor,
    required this.activeToken,
    required this.selection,
    this.onTokenTap,
    this.onBlankTap,
    this.onLongPress,
  });

  final ReaderSentence sentence;
  final TextStyle style;
  final Color markerColor;
  final ValueListenable<TokenRef?> activeToken;

  /// Words marked because the reader tapped them.
  final ValueListenable<Set<TokenRef>> selection;

  /// Called with the word and its box on screen.
  final void Function(int token, Rect globalRect)? onTokenTap;
  final VoidCallback? onBlankTap;
  final VoidCallback? onLongPress;

  @override
  State<SentenceText> createState() => SentenceTextState();
}

class SentenceTextState extends State<SentenceText> with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(vsync: this, value: 1);
  final _paragraphKey = GlobalKey();

  int? _from;
  int? _to;

  /// Extra room around a word so it is easy to hit.
  static const _hitSlop = 4.0;

  @override
  void initState() {
    super.initState();
    _to = _tokenOfThisSentence();
    widget.activeToken.addListener(_onActiveToken);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.duration = Motion.of(context, Motion.quick);
  }

  @override
  void didUpdateWidget(SentenceText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeToken != widget.activeToken) {
      oldWidget.activeToken.removeListener(_onActiveToken);
      widget.activeToken.addListener(_onActiveToken);
    }
    if (oldWidget.sentence != widget.sentence) {
      _from = null;
      _to = _tokenOfThisSentence();
      _motion.value = 1;
    }
  }

  @override
  void dispose() {
    widget.activeToken.removeListener(_onActiveToken);
    _motion.dispose();
    super.dispose();
  }

  int? _tokenOfThisSentence() {
    final ref = widget.activeToken.value;
    return ref != null && ref.sentence == widget.sentence.index ? ref.token : null;
  }

  void _onActiveToken() {
    final token = _tokenOfThisSentence();
    if (token == _to) return;
    _from = _to;
    _to = token;
    _motion.forward(from: 0);
  }

  RenderParagraph? get _paragraph {
    final object = _paragraphKey.currentContext?.findRenderObject();
    return object is RenderParagraph && object.hasSize ? object : null;
  }

  /// The boxes of a word inside the paragraph; more than one if it wraps.
  List<Rect> boxesOf(int token) => _boxesOfWords(token, token);

  /// The boxes covering the words [first] to [last] and the spaces between.
  List<Rect> _boxesOfWords(int first, int last) {
    final paragraph = _paragraph;
    final tokens = widget.sentence.tokens;
    if (paragraph == null || last >= tokens.length) return const [];
    return [
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: tokens[first].start, extentOffset: tokens[last].end),
      ))
        box.toRect(),
    ];
  }

  /// The word under [global] and its box on screen, or null for blank space.
  ({int token, Rect rect})? _wordAt(Offset global) {
    final paragraph = _paragraph;
    if (paragraph == null) return null;
    final local = paragraph.globalToLocal(global);
    final offset = paragraph.getPositionForOffset(local).offset;
    final tokens = widget.sentence.tokens;
    final found = lastStarted(tokens.length, (i) => tokens[i].start, offset);
    if (found == null) return null;
    // A tap on the edge of a word can resolve to its neighbour's offset.
    for (final index in [found, found - 1, found + 1]) {
      if (index < 0 || index >= tokens.length) continue;
      for (final box in boxesOf(index)) {
        if (box.inflate(_hitSlop).contains(local)) {
          return (token: index, rect: MatrixUtils.transformRect(paragraph.getTransformTo(null), box));
        }
      }
    }
    return null;
  }

  void _onTapUp(TapUpDetails details) {
    final word = _wordAt(details.globalPosition);
    if (word == null) {
      widget.onBlankTap?.call();
    } else {
      widget.onTokenTap?.call(word.token, word.rect);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = LearnedLanguage.of(context);
    final canBeTapped = widget.onTokenTap != null || widget.onBlankTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Where nothing follows, a screen reader must not offer it either.
      onTapUp: canBeTapped ? _onTapUp : null,
      onLongPress: widget.onLongPress,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _MarkerPainter(this),
          child: RichText(
            key: _paragraphKey,
            textScaler: TextScaler.noScaling,
            text: TextSpan(text: widget.sentence.text, style: widget.style, locale: locale),
            locale: locale,
          ),
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.state) : super(repaint: Listenable.merge([state._motion, state.widget.selection]));

  final SentenceTextState state;

  @override
  void paint(Canvas canvas, Size size) {
    final sentence = state.widget.sentence.index;
    final selected = {
      for (final ref in state.widget.selection.value)
        if (ref.sentence == sentence) ref.token,
    };
    final t = Motion.curve.transform(state._motion.value);
    final from = state._from;
    final to = state._to;
    final fromBoxes = from == null || selected.contains(from) ? const <Rect>[] : state.boxesOf(from);
    final toBoxes = to == null || selected.contains(to) ? const <Rect>[] : state.boxesOf(to);

    final slides = fromBoxes.length == 1 && toBoxes.length == 1 && (fromBoxes.first.top - toBoxes.first.top).abs() < 2;
    if (slides) {
      _stroke(canvas, Rect.lerp(fromBoxes.first, toBoxes.first, t)!, 1);
    } else {
      // A new line: the old mark fades out, the new one appears.
      for (final box in fromBoxes) {
        _stroke(canvas, box, 1 - t);
      }
      for (final box in toBoxes) {
        _stroke(canvas, box, t);
      }
    }
    // Neighbouring words, as in "get on", are one stroke of the pen.
    final words = selected.toList()..sort();
    var first = 0;
    for (var i = 0; i < words.length; i++) {
      if (i + 1 < words.length && words[i + 1] == words[i] + 1) continue;
      for (final box in state._boxesOfWords(words[first], words[i])) {
        _stroke(canvas, box, 1);
      }
      first = i + 1;
    }
  }

  void _stroke(Canvas canvas, Rect box, double strength) {
    if (strength <= 0) return;
    final color = state.widget.markerColor;
    canvas.drawRRect(markerAround(box), Paint()..color = color.withValues(alpha: color.a * strength));
  }

  @override
  bool shouldRepaint(_MarkerPainter oldDelegate) => true;
}
