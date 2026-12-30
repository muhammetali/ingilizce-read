import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:reader/src/controller.dart';
import 'package:reader/src/models.dart';
import 'package:reader/src/reader_controls.dart';
import 'package:reader/src/selected.dart';
import 'package:reader/src/sentence_sheet.dart';
import 'package:reader/src/sentence_text.dart';
import 'package:reader/src/strings.dart';
import 'package:reader/src/word_layer.dart';

/// The reading screen: progress, text, controls. It holds no settings of its
/// own; the app passes them in and hears about changes.
class ReaderView extends StatefulWidget {
  const ReaderView({
    super.key,
    required this.controller,
    required this.strings,
    required this.readingStep,
    required this.marker,
    required this.translationMode,
    required this.onTranslationModeChanged,
    required this.onClose,
    required this.onSettings,
    required this.onRetryAudio,
    this.onWordTapped,
    this.onTranslationRevealed,
    this.hint,
  });

  final ReaderController controller;
  final ReaderStrings strings;

  /// Index into [AppText.readingSteps].
  final int readingStep;
  final MarkerColor marker;
  final TranslationMode translationMode;
  final ValueChanged<TranslationMode> onTranslationModeChanged;
  final VoidCallback onClose;
  final VoidCallback onSettings;
  final VoidCallback onRetryAudio;
  final ValueChanged<TokenRef>? onWordTapped;

  /// The first time that the reader opens the translation of a sentence.
  final ValueChanged<int>? onTranslationRevealed;

  /// A one-time line above the play button for a first-time reader.
  final String? hint;

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> with SingleTickerProviderStateMixin {
  /// The read sentence's top sits this far down the visible page.
  static const _readingLine = 0.3;

  late final Ticker _ticker = createTicker((_) => widget.controller.tick());
  late final AppLifecycleListener _lifecycle;
  final _scroll = ScrollController();
  final _sentenceKeys = <int, GlobalKey>{};
  final _words = GlobalKey<WordLayerState>();
  final _revealed = <int>{};

  /// The sentences whose translation the app has heard about.
  final _reported = <int>{};
  ReaderStory? _story;
  final _followsReading = ValueNotifier(true);
  final _hintDismissed = ValueNotifier(false);

  ReaderController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(_controller.pause()));
    _listenTo(_controller);
  }

  @override
  void didUpdateWidget(ReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != _controller) {
      _stopListening(oldWidget.controller);
      _listenTo(_controller);
    }
    if (oldWidget.readingStep != widget.readingStep || oldWidget.translationMode != widget.translationMode) {
      _words.currentState?.close();
      _followLater();
    }
  }

  @override
  void dispose() {
    _stopListening(_controller);
    _lifecycle.dispose();
    _ticker.dispose();
    _scroll.dispose();
    _followsReading.dispose();
    _hintDismissed.dispose();
    super.dispose();
  }

  void _listenTo(ReaderController controller) {
    controller.addListener(_onController);
    controller.activeSentence.addListener(_onSentence);
    _onController();
  }

  void _stopListening(ReaderController controller) {
    controller.removeListener(_onController);
    controller.activeSentence.removeListener(_onSentence);
  }

  void _onController() {
    final playing = _controller.phase == ReaderPhase.playing;
    // Once it plays the hint has done its work; without sound it would be wrong.
    if (playing || _controller.phase == ReaderPhase.error) _hintDismissed.value = true;
    if (playing && !_ticker.isActive) {
      unawaited(_ticker.start());
    } else if (!playing && _ticker.isActive) {
      _ticker.stop();
    }
    if (!identical(_story, _controller.story)) {
      // Another voice reads the same text.
      if (_story?.title != _controller.story?.title) {
        _revealed.clear();
        _reported.clear();
      }
      _story = _controller.story;
      _followLater();
    }
  }

  void _onSentence() => _followLater();

  void _followLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  void _follow() {
    if (!mounted || !_followsReading.value || !_scroll.hasClients) return;
    // The bubble is pinned to a place on screen; the page stays under it.
    if (_words.currentState?.open != null) return;
    final index = _controller.activeSentence.value;
    final object = _sentenceKeys[index]?.currentContext?.findRenderObject();
    if (object == null) return;
    final position = _scroll.position;
    final top = RenderAbstractViewport.of(object).getOffsetToReveal(object, 0).offset;
    final target = (top - position.viewportDimension * _readingLine).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1) return;
    final duration = Motion.of(context, Motion.slow);
    if (duration == Duration.zero) {
      position.jumpTo(target);
    } else {
      unawaited(position.animateTo(target, duration: duration, curve: Motion.curve));
    }
  }

  void _followAgain() {
    _followsReading.value = true;
    _followLater();
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle) {
      _words.currentState?.close();
      _followsReading.value = false;
    }
    return false;
  }

  void _playPause() {
    final words = _words.currentState;
    final open = words?.open;
    words?.close();
    if (open != null) {
      unawaited(_controller.playFromSentence(open.sentence));
    } else {
      unawaited(_controller.toggle());
    }
  }

  /// A tap that hit no word: it closes the bubble, or moves a waiting story on.
  bool _closeBubble() {
    final words = _words.currentState;
    if (words?.open == null) return false;
    words!.close();
    return true;
  }

  void _onPageTap() {
    if (_closeBubble()) return;
    if (_controller.phase == ReaderPhase.waitingForTap) unawaited(_controller.play());
  }

  void _onSentenceBlankTap(int index) {
    if (_closeBubble()) return;
    if (widget.translationMode == TranslationMode.onTap) {
      setState(() {
        if (!_revealed.remove(index)) {
          _revealed.add(index);
          if (_reported.add(index)) widget.onTranslationRevealed?.call(index);
        }
      });
    } else {
      _onPageTap();
    }
  }

  void _openSheet(ReaderSentence sentence) {
    _words.currentState?.close();
    unawaited(_controller.pause());
    unawaited(
      showAppSheet<void>(
        context,
        builder: (context) => SentenceSheet(
          controller: _controller,
          strings: widget.strings,
          sentence: sentence,
          step: AppText.readingSteps[widget.readingStep],
          marker: widget.marker,
          onWordTapped: widget.onWordTapped,
        ),
      ),
    );
  }

  void _nextTranslationMode() {
    const modes = TranslationMode.values;
    widget.onTranslationModeChanged(modes[(widget.translationMode.index + 1) % modes.length]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Selected(
              listenable: _controller,
              select: () => (_controller.finishedSentences, _controller.story?.sentences.length ?? 0),
              builder: (context, progress) => _topBar(progress.$1, progress.$2),
            ),
          ),
          Expanded(
            child: Selected(
              listenable: _controller,
              select: () => _controller.story,
              builder: (context, story) {
                if (story == null) return const SizedBox.shrink();
                return WordLayer(
                  key: _words,
                  controller: _controller,
                  strings: widget.strings,
                  onWordTapped: widget.onWordTapped,
                  builder: (context, words) =>
                      Stack(fit: StackFit.expand, children: [_page(context, story, words), _floating(colors)]),
                );
              },
            ),
          ),
          Selected(
            listenable: _controller,
            select: () => _controller.phase == ReaderPhase.error,
            builder: (context, failed) => failed ? _audioError(colors) : const SizedBox.shrink(),
          ),
          Selected(
            listenable: _controller,
            select: () => _controller.isRunning,
            builder: (context, running) => _controls(running),
          ),
        ],
      ),
    );
  }

  Widget _controls(bool running) => ReaderControls(
    translationName: widget.strings.translationName(widget.translationMode),
    translationIcon: switch (widget.translationMode) {
      TranslationMode.shown => Icons.translate_rounded,
      TranslationMode.onTap => Icons.touch_app_rounded,
      TranslationMode.hidden => Icons.visibility_off_rounded,
    },
    playing: running,
    labels: widget.strings.controls,
    onTranslation: _nextTranslationMode,
    onPrevious: () {
      _words.currentState?.close();
      _followAgain();
      unawaited(_controller.previousSentence());
    },
    onPlayPause: _playPause,
    onNext: () {
      _words.currentState?.close();
      _followAgain();
      unawaited(_controller.nextSentence());
    },
    onSettings: () {
      _words.currentState?.close();
      widget.onSettings();
    },
  );

  /// What lies over the text: the way back to the read sentence, or the hint.
  Widget _floating(AppColors colors) => ListenableBuilder(
    listenable: Listenable.merge([_followsReading, _hintDismissed]),
    builder: (context, _) => Stack(
      children: [
        if (!_followsReading.value)
          Positioned(
            left: 0,
            right: 0,
            bottom: Space.s3,
            child: Center(
              child: ColoredBox(
                color: colors.paper,
                child: AppButton(
                  label: widget.strings.backToReading,
                  kind: AppButtonKind.secondary,
                  onPressed: _followAgain,
                ),
              ),
            ),
          )
        else if (widget.hint != null && !_hintDismissed.value)
          Positioned(left: Space.screen, right: Space.screen, bottom: Space.s3, child: _hint(colors)),
      ],
    ),
  );

  Widget _topBar(int done, int total) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Space.screen),
      child: Row(
        children: [
          ReaderCloseButton(label: widget.strings.close, onPressed: widget.onClose),
          const SizedBox(width: Space.s2),
          Expanded(
            child: ProgressLine(
              value: total == 0 ? 0 : done / total,
              marker: widget.marker,
              semanticLabel: widget.strings.progress(done, total),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hint(AppColors colors) => DecoratedBox(
    decoration: BoxDecoration(color: colors.ink, borderRadius: BorderRadius.circular(Radii.control)),
    child: Padding(
      padding: const EdgeInsets.all(Space.s3),
      child: Text(widget.hint!, style: AppText.bodySmall.copyWith(color: colors.paper)),
    ),
  );

  Widget _page(BuildContext context, ReaderStory story, WordLayerState words) {
    final colors = AppColors.of(context);
    final step = AppText.readingSteps[widget.readingStep];
    final height = MediaQuery.sizeOf(context).height;
    return NotificationListener<UserScrollNotification>(
      onNotification: _onUserScroll,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // A screen reader has the play button for it.
        excludeFromSemantics: true,
        onTap: _onPageTap,
        // Short stories (A1, A2) are built whole so any sentence can be found.
        child: SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(Space.screen, Space.s4, Space.screen, height / 2),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Space.readingColumn),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      story.title,
                      textScaler: TextScaler.noScaling,
                      style: AppText.readerTitle.copyWith(color: colors.ink),
                    ),
                  ),
                  if (story.supportTitle != null)
                    Text(story.supportTitle!, style: AppText.body.copyWith(color: colors.pen)),
                  for (final paragraph in story.paragraphs) ...[
                    const SizedBox(height: Space.betweenParagraphs - Space.betweenSentences),
                    for (final index in paragraph) _sentence(story.sentences[index], step, colors, words),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Right above the controls, which can do nothing now, wherever the page is scrolled to.
  Widget _audioError(AppColors colors) => Semantics(
    container: true,
    liveRegion: true,
    explicitChildNodes: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.rule, width: 0)),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: Space.screen, vertical: Space.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.strings.audioErrorTitle, style: AppText.sectionTitle.copyWith(color: colors.ink)),
            Text(widget.strings.audioErrorBody, style: AppText.body.copyWith(color: colors.pencil)),
            const SizedBox(height: Space.s3),
            AppButton(label: widget.strings.audioRetry, kind: AppButtonKind.secondary, onPressed: widget.onRetryAudio),
          ],
        ),
      ),
    ),
  );

  Widget _sentence(ReaderSentence sentence, ReadingStep step, AppColors colors, WordLayerState words) {
    final translation = sentence.translation;
    final showsTranslation =
        translation != null &&
        switch (widget.translationMode) {
          TranslationMode.shown => true,
          TranslationMode.onTap => _revealed.contains(sentence.index),
          TranslationMode.hidden => false,
        };
    // Half of the space between two sentences belongs to each of them, so that a single line can be hit as well.
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: showsTranslation ? '${sentence.text} $translation' : sentence.text,
      onLongPress: () => _openSheet(sentence),
      onLongPressHint: widget.strings.openSentence,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onSentenceBlankTap(sentence.index),
        onLongPress: () => _openSheet(sentence),
        child: Container(
          constraints: const BoxConstraints(minHeight: Space.tapTarget),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(vertical: Space.betweenSentences / 2),
          child: AnimatedSize(
            key: _sentenceKeys.putIfAbsent(sentence.index, GlobalKey.new),
            duration: Motion.of(context, Motion.standard),
            curve: Motion.curve,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Selected(
                  listenable: _controller.activeSentence,
                  select: () => _controller.activeSentence.value == sentence.index,
                  builder: (context, active) => SentenceText(
                    sentence: sentence,
                    style: AppText.english(
                      step.englishSize,
                      step.englishHeight,
                      color: active ? colors.ink : colors.pencil,
                    ),
                    markerColor: colors.markerFill(widget.marker),
                    activeToken: _controller.activeToken,
                    selection: words.selection,
                    onTokenTap: (token, rect) => words.show(TokenRef(sentence.index, token), rect),
                    onBlankTap: () => _onSentenceBlankTap(sentence.index),
                    onLongPress: () => _openSheet(sentence),
                  ),
                ),
                if (showsTranslation)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.beforeTranslation),
                    child: Text(
                      translation,
                      textScaler: TextScaler.noScaling,
                      style: AppText.ui(step.supportSize, step.supportHeight, color: colors.pen),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Leaves the story. It stands in the same place while the story is still on its way.
class ReaderCloseButton extends StatelessWidget {
  const ReaderCloseButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: Space.s2, top: Space.s1, bottom: Space.s1),
    child: IconButton(onPressed: onPressed, tooltip: label, icon: const Icon(Icons.close_rounded)),
  );
}
