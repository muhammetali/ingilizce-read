import 'dart:async';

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

  /// Whether the word of the open bubble was asked for and could not be heard.
  bool _isSilent = false;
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
      _isSilent = false;
    });
    widget.onWordTapped?.call(ref);
  }

  void close() {
    if (_open == null) return;
    selection.value = const {};
    setState(() {
      _open = null;
      _anchor = null;
      _isSilent = false;
    });
  }

  /// Lets the word of the open bubble be heard, and says in the bubble when it is not.
  Future<void> _speak(TokenRef ref) async {
    final isHeard = await widget.controller.playToken(ref);
    if (mounted && _open == ref && _isSilent == isHeard) setState(() => _isSilent = !isHeard);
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
        // The bubble comes and goes in a short fade; it leaves faster than it comes. One that moves to another word
        // leaves the one and comes to the other.
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: Motion.of(context, Motion.standard),
            reverseDuration: Motion.of(context, Motion.quick),
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.curve,
            layoutBuilder: _bubbles,
            child: open != null && !stale
                ? AnchoredBubble(key: ValueKey(open), anchor: _anchor!, child: _bubble(open))
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  /// A bubble that is leaving is only still seen: it is not pressed, and a screen reader does not find it.
  static Widget _bubbles(Widget? current, List<Widget> leaving) => Stack(
    fit: StackFit.expand,
    children: [
      for (final bubble in leaving)
        IgnorePointer(
          key: bubble.key,
          child: ExcludeSemantics(child: bubble),
        ),
      if (current != null)
        IgnorePointer(
          key: current.key,
          ignoring: false,
          child: ExcludeSemantics(excluding: false, child: current),
        ),
    ],
  );

  Widget _bubble(TokenRef ref) {
    final sentence = _story!.sentences[ref.sentence];
    final token = sentence.tokens[ref.token];
    final chunk = sentence.chunkOf(ref.token);
    return WordBubble(
      word: sentence.text.substring(token.start, token.end),
      gloss: token.gloss,
      chunk: switch (chunk) {
        null => null,
        ReaderChunk(:final startToken, :final endToken, :final gloss) => (
          text: sentence.text.substring(sentence.tokens[startToken].start, sentence.tokens[endToken].end),
          gloss: gloss,
        ),
      },
      note: token.note ?? chunk?.note,
      lemma: token.lemma,
      dictionaryLine: (lemma) => widget.strings.dictionaryLine(lemma, token.pos),
      speakLabel: widget.strings.speakWord,
      silentNote: _isSilent ? widget.strings.wordSilent : null,
      onSpeak: () => unawaited(_speak(ref)),
    );
  }
}
