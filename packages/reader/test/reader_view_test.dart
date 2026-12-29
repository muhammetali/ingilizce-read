import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'support.dart';

const strings = ReaderStrings(
  close: 'Kapat',
  controls: ReaderControlLabels(
    previous: 'Önceki',
    play: 'Oynat',
    pause: 'Duraklat',
    next: 'Sonraki',
    settings: 'Ayarlar',
  ),
  translationShown: 'Çeviri açık',
  translationOnTap: 'Dokununca',
  translationHidden: 'Çeviri kapalı',
  speakWord: 'Kelimeyi dinle',
  backToReading: 'Okunan yere dön',
  listenSentence: 'Cümleyi dinle',
  listenSlowly: 'Yavaş dinle',
  audioErrorTitle: 'Ses açılamadı',
  audioErrorBody: 'Hikâyeyi yeniden indirmeyi dene.',
  audioRetry: 'Yeniden indir',
  progress: _progress,
  dictionaryLine: _dictionaryLine,
);

String _progress(int done, int total) => '$done / $total';
String _dictionaryLine(String lemma, String pos) => '$lemma, $pos';

void main() {
  late FakeAudioEngine engine;
  late FakeClipPlayer words;
  late ReaderController controller;
  late List<TokenRef> tapped;
  late List<int> revealed;
  var mode = TranslationMode.shown;

  Future<void> pumpReader(
    WidgetTester tester, {
    TranslationMode translation = TranslationMode.shown,
    String? hint,
    PauseMode pauseMode = PauseMode.oneSecond,
    bool failToLoad = false,
  }) async {
    mode = translation;
    engine = FakeAudioEngine()..failToLoad = failToLoad;
    words = FakeClipPlayer();
    controller = ReaderController(engine: engine, words: words, pauseMode: pauseMode);
    tapped = [];
    revealed = [];
    await controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: StatefulBuilder(
          builder: (context, setState) => ReaderView(
            controller: controller,
            strings: strings,
            readingStep: AppText.defaultReadingStep,
            marker: MarkerColor.yellow,
            translationMode: mode,
            onTranslationModeChanged: (value) => setState(() => mode = value),
            onClose: () {},
            onSettings: () {},
            onRetryAudio: () {},
            onWordTapped: tapped.add,
            onTranslationRevealed: revealed.add,
            hint: hint,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Where a character of a sentence is on screen.
  Offset charCentre(WidgetTester tester, String sentence, int character) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == sentence),
    );
    final box = paragraph
        .getBoxesForSelection(TextSelection(baseOffset: character, extentOffset: character + 1))
        .first
        .toRect();
    return paragraph.localToGlobal(box.center);
  }

  testWidgets('tapping a word opens its bubble and pauses', (tester) async {
    await pumpReader(tester);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    expect(engine.playing, isTrue);

    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsOneWidget);
    expect(find.text('anlam Dogs'), findsOneWidget);
    expect(find.text('dogs, NOUN'), findsOneWidget);
    expect(tapped, [const TokenRef(1, 0)]);
    expect(engine.playing, isFalse);
  });

  testWidgets('the bubble moves to another word and a blank tap closes it', (tester) async {
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    await tester.tapAt(charCentre(tester, 'Cats sleep.', 7));
    await tester.pumpAndSettle();
    expect(find.text('anlam sleep'), findsOneWidget);
    expect(find.text('anlam Dogs'), findsNothing);

    // The full stop is not part of any word.
    final stop = charCentre(tester, 'Cats sleep.', 10);
    await tester.tapAt(stop + const Offset(12, 0));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsNothing);
  });

  testWidgets('play with an open bubble starts from that word\'s sentence', (tester) async {
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Cats sleep.', 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    expect(find.byType(WordBubble), findsNothing);
    expect(controller.activeSentence.value, 2);
    expect(engine.at, const Duration(milliseconds: 2360));
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('the speaker in the bubble plays the word', (tester) async {
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 6));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pump();
    expect(words.sounding, controller.story!.sentences[1].tokens[1].clip);
    expect(engine.playing, isFalse);
    expect(find.byType(WordBubble), findsOneWidget);
  });

  testWidgets('the page does not move under an open bubble', (tester) async {
    // The last sentence is visible but low: following it would scroll.
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Cats sleep.', 1));
    await tester.pumpAndSettle();
    final word = charCentre(tester, 'Cats sleep.', 1);
    expect(word.dy, inExclusiveRange(300, 520), reason: 'the word must be low on the screen');

    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    // Frames one by one: a scroll animation needs more than one to move.
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(charCentre(tester, 'Cats sleep.', 1), word);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('changing the translation mode closes the bubble', (tester) async {
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çeviri açık'));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsNothing);
  });

  testWidgets('each frame moves the marker while playing', (tester) async {
    await pumpReader(tester);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    engine.at = const Duration(milliseconds: 650);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.activeToken.value, const TokenRef(0, 1));
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('the translation button cycles the three modes', (tester) async {
    await pumpReader(tester);
    expect(find.text('çeviri 0'), findsOneWidget);
    await tester.tap(find.text('Çeviri açık'));
    await tester.pumpAndSettle();
    expect(find.text('çeviri 0'), findsNothing);
    expect(find.text('Dokununca'), findsOneWidget);
    await tester.tap(find.text('Dokununca'));
    await tester.pumpAndSettle();
    expect(find.text('Çeviri kapalı'), findsOneWidget);
  });

  testWidgets('in tap mode a blank tap opens and closes one translation', (tester) async {
    await pumpReader(tester, translation: TranslationMode.onTap);
    final blank = charCentre(tester, 'Dogs run.', 8) + const Offset(40, 0);
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(find.text('çeviri 1'), findsOneWidget);
    expect(find.text('çeviri 0'), findsNothing);
    expect(revealed, [1]);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.text('çeviri 1'), findsNothing);
  });

  testWidgets('a long press opens the sentence sheet', (tester) async {
    await pumpReader(tester, translation: TranslationMode.hidden);
    await tester.longPressAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    expect(find.text('Cümleyi dinle'), findsOneWidget);
    expect(find.text('çeviri 1'), findsOneWidget);
    await tester.tap(find.text('Yavaş dinle'));
    await tester.pump();
    expect(engine.speed, 0.75);
    expect(engine.playing, isTrue);
    unawaited(controller.pause());
    await tester.pump();
  });

  testWidgets('the sentence sheet starts right under its grip', (tester) async {
    await pumpReader(tester);
    await tester.longPressAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    final sheet = find.byType(SentenceSheet);
    final paper = tester.getRect(find.ancestor(of: sheet, matching: find.byType(Material)).first);
    final text = tester.getRect(find.descendant(of: sheet, matching: find.byType(SentenceText)));
    expect(text.top - paper.top, lessThan(60));

    // A bubble opened here must stay inside the sheet, not be cut off.
    await tester.tapAt(text.topLeft + const Offset(12, 14));
    await tester.pumpAndSettle();
    final bubble = tester.getRect(find.byType(WordBubble));
    final layer = tester.getRect(find.descendant(of: sheet, matching: find.byType(WordLayer)));
    expect(layer.expandToInclude(bubble), layer, reason: 'bubble $bubble outside $layer');
  });

  testWidgets('scrolling by hand offers a way back to the sentence being read', (tester) async {
    tester.view.physicalSize = const Size(400, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester);
    expect(find.text('Okunan yere dön'), findsNothing);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsOneWidget);
    final scrolled = charCentre(tester, 'Birds sing.', 1).dy;

    await tester.tap(find.text('Okunan yere dön'));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsNothing);
    expect(charCentre(tester, 'Birds sing.', 1).dy, greaterThan(scrolled));
  });

  testWidgets('waiting for a tap, a blank tap on the page reads on', (tester) async {
    await pumpReader(tester, pauseMode: PauseMode.tap);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    engine.at = const Duration(milliseconds: 1060);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(controller.phase, ReaderPhase.waitingForTap);

    await tester.tapAt(const Offset(12, 400));
    await tester.pump();
    expect(controller.phase, ReaderPhase.playing);
    expect(controller.activeSentence.value, 1);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('going to the background pauses', (tester) async {
    await pumpReader(tester);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    expect(engine.playing, isTrue);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(controller.phase, ReaderPhase.paused);
    expect(engine.playing, isFalse);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('when the audio cannot be opened the text is still readable', (tester) async {
    await pumpReader(tester, failToLoad: true);
    expect(find.text('Ses açılamadı'), findsOneWidget);
    expect(find.text('Yeniden indir'), findsOneWidget);
    expect(find.text('çeviri 0'), findsOneWidget);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    expect(find.text('anlam Dogs'), findsOneWidget);
  });

  testWidgets('the first-time hint goes away once the story plays', (tester) async {
    await pumpReader(tester, hint: 'İpucu');
    expect(find.text('İpucu'), findsOneWidget);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    expect(find.text('İpucu'), findsNothing);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('the first-time hint never covers the way back to the text', (tester) async {
    await pumpReader(tester, hint: 'Oynat düğmesine bas');
    expect(find.text('Oynat düğmesine bas'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsOneWidget);
    expect(find.text('Oynat düğmesine bas'), findsNothing);

    await tester.tap(find.text('Okunan yere dön'));
    await tester.pumpAndSettle();
    expect(find.text('Oynat düğmesine bas'), findsOneWidget);
  });

  testWidgets('a screen reader can press the translation button', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester);
    tester.semantics.tap(find.semantics.byLabel('Çeviri açık'));
    await tester.pumpAndSettle();
    expect(mode, TranslationMode.onTap);
    semantics.dispose();
  });

  testWidgets('going on to the next sentence rebuilds only the two sentences that change', (tester) async {
    await pumpReader(tester);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();

    final rebuilt = <int>[];
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element.widget case SentenceText(:final sentence)) rebuilt.add(sentence.index);
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    engine.at = const Duration(milliseconds: 1100);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.phase, ReaderPhase.waitingBetweenSentences);
    expect(rebuilt, isEmpty, reason: 'a finished sentence changes the progress line, not the text');

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.activeSentence.value, 1);
    expect(rebuilt..sort(), [0, 1]);

    rebuilt.clear();
    await tester.tap(find.byTooltip('Sonraki'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(rebuilt..sort(), [1, 2], reason: 'jumping');

    // Words cannot be tapped while the page travels.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 400));
    rebuilt.clear();
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(WordBubble), findsOneWidget);
    expect(rebuilt, isEmpty, reason: 'opening a bubble');
    debugOnRebuildDirtyWidget = null;
  });
}
