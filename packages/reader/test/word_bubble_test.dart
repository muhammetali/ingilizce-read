import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

void main() {
  testWidgets('every line of the bubble has the same space on both sides', (tester) async {
    const long = 'Bu satır balonun izin verdiği genişlikten daha uzun olduğu için iki satıra bölünür.';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: Center(
          child: WordBubble(
            gloss: 'anlam $long',
            chunk: (text: 'get on', gloss: 'öbek $long'),
            note: 'not $long',
            lemma: 'get',
            dictionaryLine: (lemma) => '$lemma, fiil',
            speakLabel: 'Kelimeyi dinle',
            onSpeak: () {},
          ),
        ),
      ),
    );
    final bubble = tester.getRect(find.byType(WordBubble));
    for (final line in ['anlam', 'öbek', 'not']) {
      final box = tester.getRect(find.textContaining('$line '));
      expect(box.left - bubble.left, Space.x4, reason: line);
      expect(bubble.right - box.right, greaterThanOrEqualTo(Space.x4), reason: line);
    }
  });

  testWidgets('says that its word could not be heard, in a way that a screen reader says by itself', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<void> pumpBubble({String? silentNote}) => tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: Material(
          child: Center(
            child: WordBubble(
              gloss: 'binmek',
              lemma: 'get',
              dictionaryLine: (lemma) => '$lemma, fiil',
              speakLabel: 'Kelimeyi dinle',
              onSpeak: () {},
              silentNote: silentNote,
            ),
          ),
        ),
      ),
    );

    await pumpBubble();
    expect(find.text('Kelimenin sesi çalınamadı.'), findsNothing);
    await pumpBubble(silentNote: 'Kelimenin sesi çalınamadı.');
    expect(tester.getSemantics(find.text('Kelimenin sesi çalınamadı.')), isSemantics(isLiveRegion: true));
    semantics.dispose();
  });

  group('a screen reader reads in the language of the story', () {
    Future<List<(String, String)>> said(WidgetTester tester, WordBubble bubble) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(AppColors.white),
          home: LearnedLanguage(
            locale: const Locale('en'),
            child: Material(
              child: Center(child: MergeSemantics(child: bubble)),
            ),
          ),
        ),
      );
      final parts = partsInOtherLanguages(tester.getSemantics(find.byType(WordBubble)).attributedLabel);
      semantics.dispose();
      return parts;
    }

    WordBubble bubble({String? gloss, ({String text, String gloss})? chunk}) => WordBubble(
      gloss: gloss,
      chunk: chunk,
      lemma: 'i',
      dictionaryLine: (lemma) => 'fiil: $lemma',
      speakLabel: 'Kelimeyi dinle',
      onSpeak: () {},
    );

    testWidgets('the word and what belongs to it, but not their meaning', (tester) async {
      final parts = await said(tester, bubble(gloss: 'binmek', chunk: (text: 'get on', gloss: 'binmek')));
      expect(parts, [('en', 'get on'), ('en', 'i')]);
    });

    testWidgets('the word itself where there is no meaning', (tester) async {
      expect(await said(tester, bubble()), [('en', 'i'), ('en', 'i')]);
    });
  });
}
