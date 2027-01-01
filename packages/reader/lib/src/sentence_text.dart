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
    required this.onMarkerColor,
    required this.activeToken,
    required this.selection,
    this.onTokenTap,
    this.onBlankTap,
    this.onLongPress,
    this.wordLabel,
  });

  final ReaderSentence sentence;
  final TextStyle style;
  final Color markerColor;

  /// The colour of the letters where the highlighter is behind them.
  final Color onMarkerColor;
  final ValueListenable<TokenRef?> activeToken;

  /// Words marked because the reader tapped them.
  final ValueListenable<Set<TokenRef>> selection;

  /// Called with the word and its box on screen.
  final void Function(int token, Rect globalRect)? onTokenTap;
  final VoidCallback? onBlankTap;
  final VoidCallback? onLongPress;

  /// When given, a screen reader finds every word as a thing of its own, where it is written, with this to say about
  /// it; a tap there is a tap on the word. A whole story is not read that way, one sentence in its sheet is.
  final AttributedString Function(int token)? wordLabel;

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

  /// A tap on a word by a screen reader, which has no finger on it.
  void _onWordTap(int token) {
    final paragraph = _paragraph;
    final boxes = boxesOf(token);
    if (paragraph == null || boxes.isEmpty) return;
    widget.onTokenTap?.call(token, MatrixUtils.transformRect(paragraph.getTransformTo(null), boxes.first));
  }

  void _onTapUp(TapUpDetails details) {
    final word = _wordAt(details.globalPosition);
    if (word == null) {
      widget.onBlankTap?.call();
    } else {
      widget.onTokenTap?.call(word.token, word.rect);
    }
  }

  /// What is marked at this moment: the word that is read, on its way from the one before, and the words that the
  /// reader chose.
  _Marks _marks() {
    final marks = _Marks();
    final sentence = widget.sentence.index;
    final selected = {
      for (final ref in widget.selection.value)
        if (ref.sentence == sentence) ref.token,
    };
    final t = Motion.curve.transform(_motion.value);
    final from = _from;
    final to = _to;
    final fromBoxes = from == null || selected.contains(from) ? const <Rect>[] : boxesOf(from);
    final toBoxes = to == null || selected.contains(to) ? const <Rect>[] : boxesOf(to);

    final slides = fromBoxes.length == 1 && toBoxes.length == 1 && (fromBoxes.first.top - toBoxes.first.top).abs() < 2;
    if (slides) {
      marks.add(Rect.lerp(fromBoxes.first, toBoxes.first, t)!, 1);
    } else {
      // A new line: the old mark fades out, the new one appears.
      for (final box in fromBoxes) {
        marks.add(box, 1 - t);
      }
      for (final box in toBoxes) {
        marks.add(box, t);
      }
    }
    // Neighbouring words, as in "get on", are one stroke of the pen.
    final words = selected.toList()..sort();
    var first = 0;
    for (var i = 0; i < words.length; i++) {
      if (i + 1 < words.length && words[i + 1] == words[i] + 1) continue;
      for (final box in _boxesOfWords(words[first], words[i])) {
        marks.add(box, 1);
      }
      first = i + 1;
    }
    return marks;
  }

  @override
  Widget build(BuildContext context) {
    final locale = LearnedLanguage.of(context);
    final canBeTapped = widget.onTokenTap != null || widget.onBlankTap != null;
    final style = widget.style;
    final marked = _marked(locale, style);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Where nothing follows, a screen reader must not offer it either.
      onTapUp: canBeTapped ? _onTapUp : null,
      onLongPress: widget.onLongPress,
      child: RepaintBoundary(
        child: switch (widget.wordLabel) {
          null => marked,
          final wordLabel => Stack(
            children: [
              marked,
              // Nothing to see and nothing to hit: a finger still meets the text. A word in a sentence is a link in a
              // text, as small as the word, and it opens something.
              Positioned.fill(
                child: CustomMultiChildLayout(
                  delegate: _WordPlaces(this),
                  children: [
                    for (final token in widget.sentence.tokens)
                      LayoutId(
                        id: token.index,
                        child: Semantics(
                          container: true,
                          link: true,
                          attributedLabel: wordLabel(token.index),
                          onTap: () => _onWordTap(token.index),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        },
      ),
    );
  }

  Widget _marked(Locale? locale, TextStyle style) => _Marked(
    state: this,
    repaint: Listenable.merge([_motion, widget.selection]),
    // Where the letters have that colour anyway, they are not painted a second time.
    lettersOnMark: style.color == widget.onMarkerColor
        ? null
        : TextSpan(
            text: widget.sentence.text,
            style: style.copyWith(color: widget.onMarkerColor),
            locale: locale,
          ),
    child: RichText(
      key: _paragraphKey,
      textScaler: TextScaler.noScaling,
      text: TextSpan(text: widget.sentence.text, style: style, locale: locale),
      locale: locale,
    ),
  );
}

/// Puts what a screen reader is told about each word where the word is written. The boxes are those that a finger is
/// measured against: the sentence is laid out once, before this is.
class _WordPlaces extends MultiChildLayoutDelegate {
  _WordPlaces(this._state);

  final SentenceTextState _state;

  @override
  void performLayout(Size size) {
    for (final token in _state.widget.sentence.tokens) {
      if (!hasChild(token.index)) continue;
      // A word that is broken at the end of a line is one thing to say.
      final boxes = _state.boxesOf(token.index);
      final place = boxes.isEmpty ? Rect.zero : boxes.reduce((all, box) => all.expandToInclude(box));
      layoutChild(token.index, BoxConstraints.tight(place.size));
      positionChild(token.index, place.topLeft);
    }
  }

  @override
  bool shouldRelayout(_WordPlaces oldDelegate) => true;
}

/// The strokes of the highlighter in a sentence.
class _Marks {
  /// Everything that is fully there, as one shape: a see-through pen is nowhere darker where two strokes meet.
  final full = Path();

  /// What is coming or going, each with how much of it is there.
  final fading = <({Path shape, double strength})>[];

  var _hasFull = false;

  bool get isEmpty => !_hasFull && fading.isEmpty;

  void add(Rect letters, double strength) {
    if (strength <= 0) return;
    final shape = markerAround(letters);
    if (strength < 1) {
      fading.add((shape: shape, strength: strength));
    } else {
      full.addPath(shape, Offset.zero);
      _hasFull = true;
    }
  }

  /// Each shape with its strength, moved to where the sentence is painted.
  Iterable<({Path shape, double strength})> at(Offset offset) sync* {
    if (_hasFull) yield (shape: full.shift(offset), strength: 1);
    for (final mark in fading) {
      yield (shape: mark.shape.shift(offset), strength: mark.strength);
    }
  }
}

/// Paints the highlighter behind a sentence and, over the sentence, its letters in the colour that they have on the
/// highlighter: only where the highlighter is, so a mark that moves on takes that colour along, letter by letter.
class _Marked extends SingleChildRenderObjectWidget {
  const _Marked({
    required this.state,
    required this.repaint,
    required this.lettersOnMark,
    required RichText super.child,
  });

  final SentenceTextState state;
  final Listenable repaint;

  /// The sentence in the colour for the highlighter, or null if it has that colour already.
  final InlineSpan? lettersOnMark;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMarked(state, repaint, lettersOnMark);

  @override
  void updateRenderObject(BuildContext context, _RenderMarked renderObject) =>
      renderObject.update(repaint, lettersOnMark);
}

class _RenderMarked extends RenderProxyBox {
  _RenderMarked(this._state, this._repaint, this._lettersOnMark);

  final SentenceTextState _state;
  Listenable _repaint;
  InlineSpan? _lettersOnMark;

  /// [_lettersOnMark], laid out. It is made when a mark needs it, and thrown away when the sentence is laid out anew.
  TextPainter? _letters;

  void update(Listenable repaint, InlineSpan? lettersOnMark) {
    if (attached) {
      _repaint.removeListener(markNeedsPaint);
      repaint.addListener(markNeedsPaint);
    }
    _repaint = repaint;
    if (lettersOnMark != _lettersOnMark) {
      _lettersOnMark = lettersOnMark;
      _forgetLetters();
    }
    markNeedsPaint();
  }

  void _forgetLetters() {
    _letters?.dispose();
    _letters = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _forgetLetters();
    super.dispose();
  }

  @override
  void performLayout() {
    super.performLayout();
    _forgetLetters();
  }

  /// The letters exactly where the sentence has them: with everything that [RenderParagraph] gives its own painter.
  TextPainter _lettersLike(RenderParagraph sentence, InlineSpan text) {
    assert(sentence.softWrap && sentence.overflow == TextOverflow.clip, 'a sentence wraps and is never cut short');
    final letters = _letters ??= TextPainter(
      text: text,
      textAlign: sentence.textAlign,
      textDirection: sentence.textDirection,
      textScaler: sentence.textScaler,
      maxLines: sentence.maxLines,
      locale: sentence.locale,
      strutStyle: sentence.strutStyle,
      textWidthBasis: sentence.textWidthBasis,
      textHeightBehavior: sentence.textHeightBehavior,
      hyphens: sentence.hyphens,
    );
    return letters..layout(minWidth: constraints.minWidth, maxWidth: constraints.maxWidth);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final marks = _state._marks();
    final color = _state.widget.markerColor;
    for (final mark in marks.at(offset)) {
      context.canvas.drawPath(mark.shape, Paint()..color = color.withValues(alpha: color.a * mark.strength));
    }
    super.paint(context, offset);

    final text = _lettersOnMark;
    if (text == null || marks.isEmpty) return;
    final letters = _lettersLike(child! as RenderParagraph, text);
    final canvas = context.canvas;
    for (final mark in marks.at(offset)) {
      canvas
        ..save()
        ..clipPath(mark.shape);
      // A mark that is coming or going has as much of the colour as there is of the mark. Of the paint of a layer only
      // its strength counts.
      final fades = mark.strength < 1;
      if (fades) canvas.saveLayer(mark.shape.getBounds(), Paint()..color = color.withValues(alpha: mark.strength));
      letters.paint(canvas, offset);
      if (fades) canvas.restore();
      canvas.restore();
    }
  }
}
