import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:reader/src/controller.dart';
import 'package:reader/src/models.dart';
import 'package:reader/src/strings.dart';
import 'package:reader/src/word_bubble.dart';

/// Holds the open word bubble above its [child] and marks the chosen words.
class WordLayer extends StatefulWidget {
  const WordLayer({
    super.key,
    required this.controller,
    required this.strings,
    required this.builder,
    this.onWordTapped,
  });

  final ReaderController controller;
  final ReaderStrings strings;
  final Widget Function(BuildContext context, WordLayerState words) builder;
  final ValueChanged<TokenRef>? onWordTapped;

  @override
  State<WordLayer> createState() => WordLayerState();
}

class WordLayerState extends State<WordLayer> {
  final selection = ValueNotifier<Set<TokenRef>>(const {});
  TokenRef? _open;
  Rect? _anchor;
  ReaderStory? _story;

  /// The text under the bubble; kept, so opening a bubble does not rebuild it.
  Widget? _child;

  /// The word whose bubble is showing, if any.
  TokenRef? get open => _open;

  @override
  void didUpdateWidget(WordLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _child = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _child = null;
  }

  @override
  void dispose() {
    selection.dispose();
    super.dispose();
  }

  /// Stops the audio and opens the bubble of a tapped word.
  void show(TokenRef ref, Rect globalRect) {
    final story = widget.controller.story;
    if (story == null) return;
    widget.controller.pause();
    HapticFeedback.lightImpact();
    final box = context.findRenderObject()! as RenderBox;
    final chunk = story.sentences[ref.sentence].chunkOf(ref.token);
    selection.value = {
      if (chunk == null) ref else for (var i = chunk.startToken; i <= chunk.endToken; i++) TokenRef(ref.sentence, i),
    };
    setState(() {
      _story = story;
      _open = ref;
      _anchor = box.globalToLocal(globalRect.topLeft) & globalRect.size;
    });
    widget.onWordTapped?.call(ref);
  }

  void close() {
    if (_open == null) return;
    selection.value = const {};
    setState(() {
      _open = null;
      _anchor = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    // A new narration or story makes the old word positions meaningless.
    final stale = open != null && !identical(_story, widget.controller.story);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        _child ??= widget.builder(context, this),
        if (open != null && !stale)
          Positioned.fill(
            child: AnchoredBubble(anchor: _anchor!, child: _bubble(open)),
          ),
      ],
    );
  }

  Widget _bubble(TokenRef ref) {
    final sentence = _story!.sentences[ref.sentence];
    final token = sentence.tokens[ref.token];
    final chunk = sentence.chunkOf(ref.token);
    final chunkText = chunk == null
        ? null
        : sentence.text.substring(sentence.tokens[chunk.startToken].start, sentence.tokens[chunk.endToken].end);
    return WordBubble(
      gloss: token.gloss ?? token.lemma,
      chunkLine: chunk == null ? null : '$chunkText: ${chunk.gloss}',
      note: token.note ?? chunk?.note,
      dictionaryLine: widget.strings.dictionaryLine(token.lemma, token.pos),
      speakLabel: widget.strings.speakWord,
      onSpeak: () => widget.controller.playToken(ref),
    );
  }
}
