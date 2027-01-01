import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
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
  openSentence: 'Cümleyi aç',
  listenSentence: 'Cümleyi dinle',
  listenSlowly: 'Yavaş dinle',
  audioErrorTitle: 'Ses açılamadı',
  audioErrorBody: 'Hikâyeyi yeniden indirmeyi dene.',
  audioRetry: 'Yeniden indir',
  audioRetrying: 'Yeniden indiriliyor',
  soundRefusedTitle: 'Ses şu an çalınamıyor',
  soundRefusedBody: 'Arama bitince yeniden dene.',
  wordSilent: 'Kelimenin sesi çalınamadı.',
  showTranslation: 'Çeviriyi göster',
  hideTranslation: 'Çeviriyi gizle',
  tapToReadOn: 'Sonraki cümle için boş bir yere dokun.',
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

  /// What fetching the story anew waits for, and how often it was asked for.
  Completer<void>? fetched;
  var fetches = 0;

  Future<void> pumpReader(
    WidgetTester tester, {
    TranslationMode translation = TranslationMode.shown,
    String? hint,
    PauseMode pauseMode = PauseMode.oneSecond,
    bool failToLoad = false,
    bool reduceMotion = false,
  }) async {
    mode = translation;
    engine = FakeAudioEngine()..failToLoad = failToLoad;
    words = FakeClipPlayer();
    controller = ReaderController(engine: engine, words: words, pauseMode: pauseMode);
    tapped = [];
    revealed = [];
    fetched = null;
    fetches = 0;
    await controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: LearnedLanguage(locale: const Locale('en'), child: app!),
        ),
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
            onRetryAudio: () async {
              fetches++;
              await fetched?.future;
            },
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
    expect(controller.activeSentence.value, 2);
    // The bubble takes a moment to leave.
    await tester.pump(Motion.quick + const Duration(milliseconds: 1));
    await tester.pump();
    expect(find.byType(WordBubble), findsNothing);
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
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.text('çeviri 1'), findsOneWidget);
    expect(revealed, [1], reason: 'only the first time counts');
  });

  testWidgets('another voice leaves the opened translations open', (tester) async {
    await pumpReader(tester, translation: TranslationMode.onTap);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(40, 0));
    await tester.pumpAndSettle();
    await controller.load(sampleStory(), const AssetAudio('other.m4a'), words: const AssetAudio('words.m4a'));
    await tester.pumpAndSettle();
    expect(find.text('çeviri 1'), findsOneWidget);
  });

  testWidgets('a screen reader reads the story in its language, and the translation in that of the interface', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester);
    List<(String, String)> said(String label) =>
        partsInOtherLanguages(tester.getSemantics(find.bySemanticsLabel(label)).attributedLabel);
    expect(said('Dogs run. çeviri 1'), [('en', 'Dogs run.')]);
    expect(said(sampleStory().title), [('en', sampleStory().title)]);
    semantics.dispose();
  });

  testWidgets('every sentence is easy to hit and says what a long press does', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, translation: TranslationMode.hidden);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Dogs run.')),
      isSemantics(
        onLongPressHint: 'Cümleyi aç',
        customActions: [const CustomSemanticsAction(label: 'Cümleyi aç')],
      ),
    );
    // Between two sentences there is no gap that belongs to neither.
    final sentences = [
      for (final text in ['Birds sing.', 'Dogs run.']) tester.getSemantics(find.bySemanticsLabel(text)),
    ];
    final [first, second] = [
      for (final node in sentences) MatrixUtils.transformRect(node.transform ?? Matrix4.identity(), node.rect),
    ];
    expect(first.bottom, second.top);
    semantics.dispose();
  });

  group('with a screen reader', () {
    const openSentence = CustomSemanticsAction(label: 'Cümleyi aç');

    testWidgets('a sentence says what a tap does while the translations wait for one, and the tap does it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpReader(tester, translation: TranslationMode.onTap);
      final hidden = find.semantics.byLabel('Dogs run.');
      expect(
        hidden.evaluate().single,
        isSemantics(
          hasTapAction: true,
          onTapHint: 'Çeviriyi göster',
          onLongPressHint: 'Cümleyi aç',
          customActions: [openSentence],
        ),
      );
      tester.semantics.tap(hidden);
      await tester.pumpAndSettle();
      expect(find.text('çeviri 1'), findsOneWidget);
      expect(revealed, [1]);
      expect(
        tester.takeAnnouncements(),
        contains(isAccessibilityAnnouncement('çeviri 1')),
        reason: 'what was asked for is said, not only shown',
      );
      final shown = find.semantics.byLabel('Dogs run. çeviri 1');
      expect(
        shown.evaluate().single,
        isSemantics(
          hasTapAction: true,
          onTapHint: 'Çeviriyi gizle',
          onLongPressHint: 'Cümleyi aç',
          customActions: [openSentence],
        ),
      );
      tester.semantics.tap(shown);
      await tester.pumpAndSettle();
      expect(find.text('çeviri 1'), findsNothing);
      expect(tester.takeAnnouncements(), isEmpty);
      semantics.dispose();
    });

    testWidgets('a sentence offers no tap where a tap does nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (mode, label) in [
        (TranslationMode.shown, 'Dogs run. çeviri 1'),
        (TranslationMode.hidden, 'Dogs run.'),
      ]) {
        await pumpReader(tester, translation: mode);
        expect(find.semantics.byLabel(label).evaluate().single, isSemantics(hasTapAction: false), reason: '$mode');
      }
      semantics.dispose();
    });

    testWidgets('the sheet of a sentence is among the actions of the sentence, not only behind a long press', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpReader(tester, translation: TranslationMode.hidden);
      final sentence = find.semantics.byLabel('Dogs run.');
      expect(
        sentence.evaluate().single,
        isSemantics(hasLongPressAction: true, onLongPressHint: 'Cümleyi aç', customActions: [openSentence]),
      );
      tester.semantics.customAction(sentence, openSentence);
      await tester.pumpAndSettle();
      expect(find.byType(SentenceSheet), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the story is one thing to read for each sentence, not for each word', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpReader(tester, translation: TranslationMode.hidden);
      final said = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal(
          startNode: find.semantics.byLabel('Birds sing.'),
          endNode: find.semantics.byLabel('Cats sleep.'),
        ))
          node.label,
      ];
      expect(said, ['Birds sing.', 'Dogs run.', 'Cats sleep.']);
      semantics.dispose();
    });

    testWidgets('in the sheet of a sentence every word is reached with its meaning, each in its language', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpReader(tester, translation: TranslationMode.hidden);
      await tester.longPressAt(charCentre(tester, 'Dogs run.', 1));
      await tester.pumpAndSettle();
      final first = find.semantics.byLabel('Dogs: anlam Dogs');
      final second = find.semantics.byLabel('run: anlam run');
      // First the sentence, then its words in their order, then what the sheet says below them.
      final said = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal(
          startNode: find.semantics.byLabel('Dogs run.').last,
          endNode: find.semantics.byLabel('çeviri 1'),
        ))
          node.label,
      ];
      expect(said, ['Dogs run.', 'Dogs: anlam Dogs', 'run: anlam run', 'çeviri 1']);
      for (final (word, text) in [(first, 'Dogs'), (second, 'run')]) {
        final node = word.evaluate().single;
        expect(partsInOtherLanguages(node.attributedLabel), [('en', text)], reason: 'the meaning is not English');
        // A word in a sentence is a link in a text: it is as small as the word.
        expect(node, isSemantics(isLink: true, hasTapAction: true));
      }
      // Each word lies where it is written.
      final [dogs, run] = [
        for (final word in [first, second])
          MatrixUtils.transformRect(
            word.evaluate().single.transform ?? Matrix4.identity(),
            word.evaluate().single.rect,
          ),
      ];
      expect(dogs.right, lessThanOrEqualTo(run.left));
      expect(dogs.overlaps(run), isFalse);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      tester.semantics.tap(second);
      await tester.pumpAndSettle();
      expect(find.byType(WordBubble), findsOneWidget);
      expect(find.text('anlam run'), findsOneWidget);
      expect(tapped, [const TokenRef(1, 1)]);
      semantics.dispose();
    });

    testWidgets('a bubble that opens says its word and the meaning by itself, each in its language', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpReader(tester);
      await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
      await tester.pumpAndSettle();
      final said = tester.semantics.find(find.text('anlam Dogs'));
      expect(said, isSemantics(label: 'Dogs: anlam Dogs', isLiveRegion: true));
      expect(partsInOtherLanguages(said.attributedLabel), [('en', 'Dogs')]);
      // Another word is another thing to say.
      await tester.tapAt(charCentre(tester, 'Dogs run.', 6));
      await tester.pumpAndSettle();
      expect(tester.semantics.find(find.text('anlam run')), isSemantics(label: 'run: anlam run', isLiveRegion: true));
      // The way to hear the word is a thing of its own.
      expect(tester.getSemantics(find.byTooltip('Kelimeyi dinle')), isSemantics(hasTapAction: true, isButton: true));
      semantics.dispose();
    });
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

  testWidgets('a finger that slips on the page does not stop the page from following, a drag that is meant does', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester);
    final page = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView)).controller!.position;
    // Where the page is while it follows the last sentence, and the first.
    unawaited(controller.playFromSentence(2));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    final atLast = page.pixels;
    unawaited(controller.playFromSentence(0));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    final atFirst = page.pixels;
    expect(atLast, greaterThan(atFirst + 60), reason: 'the page must have somewhere to follow to');

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -45));
    await tester.pumpAndSettle();
    expect(page.pixels - atFirst, inExclusiveRange(0, 48), reason: 'the page did move under the finger');
    expect(find.text('Okunan yere dön'), findsNothing);
    unawaited(controller.playFromSentence(2));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    expect(page.pixels, atLast, reason: 'the page still follows what is read');

    // A short flick that sends the page far is meant as well: what the page does after the finger has left counts.
    await tester.fling(find.byType(SingleChildScrollView), const Offset(0, 60), 1500);
    expect(atLast - page.pixels, inExclusiveRange(0, 48), reason: 'the finger itself did not take it that far');
    await tester.pumpAndSettle();
    expect(atLast - page.pixels, greaterThan(48));
    expect(find.text('Okunan yere dön'), findsOneWidget);
    final left = page.pixels;
    unawaited(controller.playFromSentence(2));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    expect(page.pixels, left, reason: 'the reader looks at another place now');

    await tester.tap(find.text('Okunan yere dön'));
    await tester.pumpAndSettle();
    expect(page.pixels, atLast);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsOneWidget);
  });

  testWidgets('the page is not pulled out of a hand that holds it, and follows when the hand lets go', (tester) async {
    tester.view.physicalSize = const Size(400, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester);
    final page = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView)).controller!.position;
    unawaited(controller.playFromSentence(2));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    final atLast = page.pixels;
    unawaited(controller.playFromSentence(0));
    await tester.pump();
    unawaited(controller.pause());
    await tester.pumpAndSettle();

    // A finger moves the page a little and stays on it, while the story goes on to another sentence.
    final finger = await tester.startGesture(tester.getCenter(find.byType(SingleChildScrollView)));
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -10));
    await tester.pump();
    final held = page.pixels;
    unawaited(controller.playFromSentence(2));
    await tester.pump();
    unawaited(controller.pause());
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(page.pixels, held, reason: 'the page is in the hand of the reader');
    expect(find.text('Okunan yere dön'), findsNothing);

    await finger.up();
    await tester.pumpAndSettle();
    expect(page.pixels, atLast, reason: 'the sentence that is read now was owed to the reader');
    expect(find.text('Okunan yere dön'), findsNothing);
  });

  testWidgets('the bubble of a word comes and goes in a short fade', (tester) async {
    await pumpReader(tester);
    double shown() => tester
        .widget<FadeTransition>(find.ancestor(of: find.byType(WordBubble), matching: find.byType(FadeTransition)).first)
        .opacity
        .value;
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pump();
    expect(find.byType(WordBubble), findsOneWidget);
    expect(shown(), 0);
    await tester.pump(Motion.standard ~/ 2);
    expect(shown(), inExclusiveRange(0, 1));
    await tester.pump(Motion.standard ~/ 2);
    expect(shown(), 1);

    // It leaves faster than it came, and cannot be pressed while it leaves.
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(12, 0));
    await tester.pump();
    await tester.pump(Motion.quick ~/ 2);
    expect(shown(), inExclusiveRange(0, 1));
    expect(find.byTooltip('Kelimeyi dinle').hitTestable(), findsNothing);
    await tester.pump(Motion.quick ~/ 2 + const Duration(milliseconds: 1));
    await tester.pump();
    expect(find.byType(WordBubble), findsNothing);
  });

  testWidgets('a bubble that moves to another word leaves the one and comes to the other', (tester) async {
    await pumpReader(tester);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    await tester.tapAt(charCentre(tester, 'Cats sleep.', 7));
    await tester.pump();
    await tester.pump(Motion.quick ~/ 2);
    expect(find.byType(WordBubble), findsNWidgets(2));
    // Only the one that comes is said, and only that one can be pressed.
    expect(find.byTooltip('Kelimeyi dinle').hitTestable(), findsOneWidget);
    await tester.pump(Motion.standard);
    await tester.pump();
    expect(find.byType(WordBubble), findsOneWidget);
    expect(find.text('anlam sleep'), findsOneWidget);
  });

  testWidgets('where motion is reduced the bubble is there at once, and gone at once', (tester) async {
    await pumpReader(tester, reduceMotion: true);
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pump();
    expect(find.byType(WordBubble), findsOneWidget);
    expect(
      tester
          .widget<FadeTransition>(
            find.ancestor(of: find.byType(WordBubble), matching: find.byType(FadeTransition)).first,
          )
          .opacity
          .value,
      1,
    );
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(12, 0));
    await tester.pump();
    await tester.pump();
    expect(find.byType(WordBubble), findsNothing);
  });

  testWidgets('waiting for a tap, the page says that a tap reads on, to those who see it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, pauseMode: PauseMode.tap);
    final sign = find.text('Sonraki cümle için boş bir yere dokun.');
    expect(sign, findsNothing);
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    final before = charCentre(tester, 'Dogs run.', 1);
    expect(sign, findsNothing);
    engine.at = const Duration(milliseconds: 1060);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(controller.phase, ReaderPhase.waitingForTap);
    expect(sign, findsOneWidget);
    expect(charCentre(tester, 'Dogs run.', 1), before, reason: 'the text does not move when the sign comes');
    // It lies over the page, above the controls, and takes no tap away from the page.
    expect(tester.getRect(sign).bottom, lessThanOrEqualTo(tester.getRect(find.byType(ReaderControls)).top));
    // A screen reader has the play button for it, whose name says what it does.
    expect(find.semantics.byLabel('Sonraki cümle için boş bir yere dokun.'), findsNothing);

    await tester.tapAt(tester.getCenter(sign));
    await tester.pump();
    expect(controller.phase, ReaderPhase.playing, reason: 'the sign is a blank place too');
    await tester.pump(Motion.standard + const Duration(milliseconds: 1));
    await tester.pump();
    expect(sign, findsNothing);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    expect(sign, findsNothing, reason: 'a story that was paused waits for its button');
    semantics.dispose();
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

  testWidgets('fetching the story anew shows that it is at work, and is not begun twice', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester, failToLoad: true);
    fetched = Completer<void>();
    await tester.tap(find.text('Yeniden indir'));
    await tester.pump();
    expect(find.bySemanticsLabel('Yeniden indiriliyor'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(CircularProgressIndicator));
    await tester.pump();
    expect(fetches, 1);
    // It did not help: the reader can try once more.
    fetched!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Yeniden indir'), findsOneWidget);
    await tester.tap(find.text('Yeniden indir'));
    await tester.pump();
    expect(fetches, 2);
    semantics.dispose();
  });

  testWidgets('a device that does not let the story be heard leaves the play button as it is, and says why', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpReader(tester);
    engine.refuses = true;
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Oynat'), findsOneWidget);
    expect(find.byTooltip('Duraklat'), findsNothing);
    expect(find.text('Ses şu an çalınamıyor').hitTestable(), findsOneWidget);
    expect(find.text('Arama bitince yeniden dene.').hitTestable(), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('Ses şu an çalınamıyor'))),
      isSemantics(isLiveRegion: true),
      reason: 'a screen reader says it by itself',
    );
    // The call is over.
    engine.refuses = false;
    await tester.tap(find.byTooltip('Oynat'));
    await tester.pump();
    expect(find.byTooltip('Duraklat'), findsOneWidget);
    expect(find.text('Ses şu an çalınamıyor'), findsNothing);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('the sheet of a sentence says it too, since it lies over the page', (tester) async {
    await pumpReader(tester);
    await tester.longPressAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    final inSheet = find.descendant(of: find.byType(SentenceSheet), matching: find.text('Ses şu an çalınamıyor'));
    expect(inSheet, findsNothing);
    engine.refuses = true;
    await tester.tap(find.text('Cümleyi dinle'));
    await tester.pumpAndSettle();
    expect(engine.playing, isFalse);
    expect(inSheet.hitTestable(), findsOneWidget);
    engine.refuses = false;
    await tester.tap(find.text('Cümleyi dinle'));
    await tester.pump();
    expect(engine.playing, isTrue);
    expect(inSheet, findsNothing);
    unawaited(controller.pause());
    await tester.pumpAndSettle();
  });

  testWidgets('a word that cannot be heard says so in its bubble, on the page and in the sheet', (tester) async {
    await pumpReader(tester);
    words.refuses = true;
    await tester.tapAt(charCentre(tester, 'Dogs run.', 6));
    await tester.pumpAndSettle();
    expect(find.text('Kelimenin sesi çalınamadı.'), findsNothing);
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pumpAndSettle();
    expect(find.text('Kelimenin sesi çalınamadı.'), findsOneWidget);
    // Another word has not been tried yet.
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    expect(find.text('Kelimenin sesi çalınamadı.'), findsNothing);
    await tester.tapAt(charCentre(tester, 'Birds sing.', 8) + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsNothing);

    await tester.longPressAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    final sheet = find.byType(SentenceSheet);
    final word = tester.getRect(find.descendant(of: sheet, matching: find.byType(SentenceText)));
    await tester.tapAt(word.topLeft + const Offset(12, 14));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet, matching: find.text('Kelimenin sesi çalınamadı.')), findsOneWidget);
    // The call is over: the word is heard, and the bubble has nothing to say about it any more.
    words.refuses = false;
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pumpAndSettle();
    expect(words.sounding, isNotNull);
    expect(find.text('Kelimenin sesi çalınamadı.'), findsNothing);
  });

  testWidgets('a voice that cannot be opened is said wherever the reader is in the story', (tester) async {
    tester.view.physicalSize = const Size(400, 500) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    await pumpReader(tester, hint: 'İpucu');
    engine.failToLoad = true;
    await controller.load(
      sampleStory(),
      const AssetAudio('other.m4a'),
      words: const AssetAudio('words.m4a'),
      startSentence: 2,
    );
    await tester.pumpAndSettle();
    expect(find.text('Ses açılamadı').hitTestable(), findsOneWidget);
    expect(find.text('Yeniden indir').hitTestable(), findsOneWidget);
    expect(find.text('Cats sleep.', findRichText: true).hitTestable(), findsOneWidget);
    expect(find.text('İpucu'), findsNothing, reason: 'there is nothing to play');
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

  testWidgets('the first-time hint stays for a reader who scrolls first, and never covers the way back to the text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester, hint: 'Oynat düğmesine bas');
    expect(find.text('Oynat düğmesine bas'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsOneWidget);
    expect(find.text('Oynat düğmesine bas'), findsOneWidget, reason: 'it has not been read yet');
    final hint = tester.getRect(
      find.ancestor(of: find.text('Oynat düğmesine bas'), matching: find.byType(DecoratedBox)).first,
    );
    final back = tester.getRect(find.widgetWithText(AppButton, 'Okunan yere dön'));
    expect(back.overlaps(hint), isFalse);
    expect(back.bottom, lessThanOrEqualTo(hint.top), reason: 'the way back lies above the hint');
    expect(hint.bottom, lessThanOrEqualTo(tester.getRect(find.byType(ReaderControls)).top));

    await tester.tap(find.text('Okunan yere dön'));
    await tester.pumpAndSettle();
    expect(find.text('Okunan yere dön'), findsNothing);
    expect(find.text('Oynat düğmesine bas'), findsOneWidget);
  });

  testWidgets('the first-time hint gives way to the bubble of a word, and comes back after it', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpReader(tester, hint: 'Oynat düğmesine bas');
    await tester.tapAt(charCentre(tester, 'Dogs run.', 1));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsOneWidget);
    expect(find.text('Oynat düğmesine bas'), findsNothing, reason: 'on a small phone the bubble would lie on it');
    await tester.tapAt(charCentre(tester, 'Dogs run.', 8) + const Offset(12, 0));
    await tester.pumpAndSettle();
    expect(find.byType(WordBubble), findsNothing);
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
