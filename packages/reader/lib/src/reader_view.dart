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

  /// Fetches the story once more, because its sound cannot be opened. Ends when that is done, however it went.
  final Future<void> Function() onRetryAudio;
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

  /// A hand that moves the page this far from where it took it means it: the reader wants to look at another place.
  /// Less is a finger that slipped, and the page goes on following what is read.
  static const _deliberateDrag = 48.0;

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

  /// Where the page was when the reader began to move it by hand. Null while nobody moves it.
  double? _movedFrom;

  /// Whether the read sentence changed while the page was in the reader's hand.
  bool _owesFollowing = false;

  /// Whether the story is being fetched once more.
  final _isRetrying = ValueNotifier(false);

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
    _isRetrying.dispose();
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
    // The page is not pulled out of a hand. It follows once the hand lets go, unless that hand meant it.
    if (_movedFrom != null) {
      _owesFollowing = true;
      return;
    }
    _owesFollowing = false;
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

  /// The page follows what is read until the reader moves it away by hand, far enough to mean it. What the page does
  /// by itself after the finger has left counts as well: a short flick can send it far.
  bool _onScroll(ScrollNotification notification) {
    switch (notification) {
      case UserScrollNotification(direction: ScrollDirection.idle):
        _movedFrom = null;
        if (_owesFollowing) _followLater();
      case UserScrollNotification(:final metrics):
        // The bubble is pinned to a place on screen, which its word leaves now.
        _words.currentState?.close();
        _movedFrom ??= metrics.pixels;
      case ScrollUpdateNotification(:final metrics):
        if (_movedFrom case final from? when (metrics.pixels - from).abs() >= _deliberateDrag) {
          _followsReading.value = false;
          _owesFollowing = false;
        }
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

  void _onSentenceBlankTap(ReaderSentence sentence) {
    if (_closeBubble()) return;
    if (widget.translationMode == TranslationMode.onTap) {
      _toggleTranslation(sentence);
    } else {
      _onPageTap();
    }
  }

  /// Opens or closes the translation of one sentence, for a reader who wants translations on a tap.
  void _toggleTranslation(ReaderSentence sentence) {
    final index = sentence.index;
    final opens = !_revealed.contains(index);
    setState(() {
      if (!opens) {
        _revealed.remove(index);
        return;
      }
      _revealed.add(index);
      if (_reported.add(index)) widget.onTranslationRevealed?.call(index);
    });
    // Whoever cannot see it appear hears it. It is in the language of the interface, so a plain announcement will do.
    if (sentence.translation case final translation? when opens) {
      unawaited(SemanticsService.sendAnnouncement(View.of(context), translation, Directionality.of(context)));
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

  /// Fetching takes its time; a second press while it goes on would begin it again.
  Future<void> _retryAudio() async {
    if (_isRetrying.value) return;
    _isRetrying.value = true;
    try {
      await widget.onRetryAudio();
    } finally {
      if (mounted) _isRetrying.value = false;
    }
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
              builder: (context, progress) => ReadingColumn(child: _topBar(progress.$1, progress.$2)),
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
                      Stack(fit: StackFit.expand, children: [_page(context, story, words), _floating(colors, words)]),
                );
              },
            ),
          ),
          Selected(
            listenable: _controller,
            select: () => (_controller.phase == ReaderPhase.error, _controller.soundRefused),
            builder: (context, sound) => switch (sound) {
              (true, _) => _audioError(colors),
              (_, true) => _soundNotice(
                colors,
                title: widget.strings.soundRefusedTitle,
                body: widget.strings.soundRefusedBody,
              ),
              _ => const SizedBox.shrink(),
            },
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
    translationNames: [for (final mode in TranslationMode.values) widget.strings.translationName(mode)],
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

  /// What lies over the text, just above the controls: the way back to the read sentence, and under it the hint for
  /// a newcomer or the sign that the story waits for a tap. Each has a place of its own; none covers another.
  Widget _floating(AppColors colors, WordLayerState words) => Positioned(
    left: 0,
    right: 0,
    bottom: Space.x3,
    child: ListenableBuilder(
      listenable: Listenable.merge([_followsReading, _hintDismissed, words.selection]),
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_followsReading.value)
            ColoredBox(
              color: colors.paper,
              child: AppButton(
                label: widget.strings.backToReading,
                kind: AppButtonKind.secondary,
                onPressed: _followAgain,
              ),
            ),
          // A reader who scrolls first has not read the hint yet: it stays. The bubble of a word would lie on it on a
          // small phone, so it waits until the bubble is gone.
          if (widget.hint != null && !_hintDismissed.value && words.selection.value.isEmpty)
            _overText(top: Space.x2, child: _hint(colors)),
          _waitingSign(colors),
        ],
      ),
    ),
  );

  /// Something in the column of the page, with the room it keeps from what lies above it.
  Widget _overText({required double top, required Widget child}) => ReadingColumn(
    child: Padding(
      padding: EdgeInsets.only(left: context.gutter, right: context.gutter, top: top),
      child: child,
    ),
  );

  /// Says that the story waits for a tap between two sentences. Nothing else shows it: the button reads "play", as it
  /// does for a story that was paused.
  Widget _waitingSign(AppColors colors) => Selected(
    listenable: _controller,
    select: () => _controller.phase == ReaderPhase.waitingForTap,
    builder: (context, waits) => AnimatedSwitcher(
      duration: Motion.of(context, Motion.standard),
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curve,
      child: !waits
          ? const SizedBox.shrink()
          // A tap on it is a tap on the page, which reads on. A screen reader has the play button, whose name says
          // what it does.
          : IgnorePointer(
              child: ExcludeSemantics(
                child: _overText(
                  top: Space.x2,
                  child: Center(
                    child: ColoredBox(
                      color: colors.paper,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.x2, vertical: Space.x1),
                        child: Text(
                          widget.strings.tapToReadOn,
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: colors.pencil),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );

  Widget _topBar(int done, int total) => TaskBar(
    leaveLabel: widget.strings.close,
    onLeave: widget.onClose,
    progress: total == 0 ? 0 : done / total,
    marker: widget.marker,
    progressLabel: widget.strings.progress(done, total),
  );

  Widget _hint(AppColors colors) => DecoratedBox(
    decoration: BoxDecoration(color: colors.ink, borderRadius: BorderRadius.circular(Radii.control)),
    child: Padding(
      padding: const EdgeInsets.all(Space.x3),
      child: Text(widget.hint!, style: AppText.bodySmall.copyWith(color: colors.paper)),
    ),
  );

  Widget _page(BuildContext context, ReaderStory story, WordLayerState words) {
    final colors = AppColors.of(context);
    final step = AppText.readingSteps[widget.readingStep];
    final height = MediaQuery.sizeOf(context).height;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // A screen reader has the play button for it.
        excludeFromSemantics: true,
        onTap: _onPageTap,
        // Short stories (A1, A2) are built whole so any sentence can be found.
        child: SingleChildScrollView(
          controller: _scroll,
          child: ReadingColumn(
            child: Padding(
              padding: EdgeInsets.fromLTRB(context.gutter, Space.x4, context.gutter, height / 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: LearnedText(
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

  /// The sound cannot be opened: the controls can do nothing now.
  Widget _audioError(AppColors colors) => _soundNotice(
    colors,
    title: widget.strings.audioErrorTitle,
    body: widget.strings.audioErrorBody,
    action: ValueListenableBuilder(
      valueListenable: _isRetrying,
      builder: (context, isRetrying, _) => AppButton(
        label: widget.strings.audioRetry,
        kind: AppButtonKind.secondary,
        busyLabel: isRetrying ? widget.strings.audioRetrying : null,
        onPressed: () => unawaited(_retryAudio()),
      ),
    ),
  );

  /// What is wrong with the sound, right above the controls, wherever the page is scrolled to. A screen reader says it
  /// by itself: without a button the two lines are one thing to say.
  Widget _soundNotice(AppColors colors, {required String title, required String body, Widget? action}) => Semantics(
    container: true,
    liveRegion: true,
    explicitChildNodes: action != null,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.rule, width: Strokes.hairline),
        ),
      ),
      child: ReadingColumn(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: Space.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
              Text(body, style: AppText.body.copyWith(color: colors.pencil)),
              if (action != null) ...[const SizedBox(height: Space.x3), action],
            ],
          ),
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
    // A screen reader is offered a tap only where a tap does something, and is told what.
    final tapTranslates = translation != null && widget.translationMode == TranslationMode.onTap;
    // One thing to read for each sentence: its words are reached in its sheet, which is why the sheet is also among the
    // named actions. Not every screen reader offers a long press as one.
    // Half of the space between two sentences belongs to each of them, so that a single line can be hit as well.
    return Semantics(
      container: true,
      excludeSemantics: true,
      attributedLabel: learnedLabel(
        context,
        sentence.text,
        around: showsTranslation ? (text) => '$text $translation' : null,
      ),
      onTap: tapTranslates ? () => _toggleTranslation(sentence) : null,
      onTapHint: !tapTranslates
          ? null
          : showsTranslation
          ? widget.strings.hideTranslation
          : widget.strings.showTranslation,
      onLongPress: () => _openSheet(sentence),
      onLongPressHint: widget.strings.openSentence,
      customSemanticsActions: {CustomSemanticsAction(label: widget.strings.openSentence): () => _openSheet(sentence)},
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onSentenceBlankTap(sentence),
        onLongPress: () => _openSheet(sentence),
        child: Container(
          constraints: const BoxConstraints(minHeight: Sizes.tapTarget),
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
                    markerColor: colors.markerLive(widget.marker),
                    onMarkerColor: colors.onMarker,
                    activeToken: _controller.activeToken,
                    selection: words.selection,
                    onTokenTap: (token, rect) => words.show(TokenRef(sentence.index, token), rect),
                    onBlankTap: () => _onSentenceBlankTap(sentence),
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
