import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'support.dart';

const sentence = ReaderSentence(
  index: 0,
  text: 'We get on.',
  startMs: 0,
  endMs: 900,
  tokens: [
    ReaderToken(index: 0, start: 0, end: 2, startMs: 0, endMs: 200, clip: noClip, lemma: 'we', pos: 'PRON'),
    ReaderToken(index: 1, start: 3, end: 6, startMs: 300, endMs: 500, clip: noClip, lemma: 'get', pos: 'VERB'),
    ReaderToken(index: 2, start: 7, end: 9, startMs: 600, endMs: 900, clip: noClip, lemma: 'on', pos: 'ADP'),
  ],
);

void main() {
  Future<Finder> pump(WidgetTester tester, Set<TokenRef> selected) async {
    final active = ValueNotifier<TokenRef?>(null);
    final selection = ValueNotifier(selected);
    addTearDown(active.dispose);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SentenceText(
              sentence: sentence,
              style: const TextStyle(fontSize: 20),
              markerColor: const Color(0x4DFFE94A),
              activeToken: active,
              selection: selection,
            ),
          ),
        ),
      ),
    );
    return find.descendant(of: find.byType(SentenceText), matching: find.byType(CustomPaint));
  }

  testWidgets('one chosen word gets one stroke', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 1)});
    expect(painted, paintsExactlyCountTimes(#drawRRect, 1));
  });

  // Two overlapping strokes would darken where they meet on a see-through pen.
  testWidgets('neighbouring chosen words get one continuous stroke', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 1), const TokenRef(0, 2)});
    expect(painted, paintsExactlyCountTimes(#drawRRect, 1));
  });

  testWidgets('words chosen apart are stroked apart', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 0), const TokenRef(0, 2)});
    expect(painted, paintsExactlyCountTimes(#drawRRect, 2));
  });

  testWidgets('a sentence that is only shown offers a screen reader nothing to do', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const {});
    final said = tester.getSemantics(find.text(sentence.text, findRichText: true)).getSemanticsData();
    expect(said.hasAction(SemanticsAction.tap), isFalse);
    expect(said.hasAction(SemanticsAction.longPress), isFalse);
    semantics.dispose();
  });
}
