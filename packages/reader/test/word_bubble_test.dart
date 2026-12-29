import 'package:design_system/design_system.dart';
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
            chunkLine: 'öbek $long',
            note: 'not $long',
            dictionaryLine: 'get, fiil',
            speakLabel: 'Kelimeyi dinle',
            onSpeak: () {},
          ),
        ),
      ),
    );
    final bubble = tester.getRect(find.byType(WordBubble));
    for (final line in ['anlam', 'öbek', 'not']) {
      final box = tester.getRect(find.textContaining('$line '));
      expect(box.left - bubble.left, Space.s4, reason: line);
      expect(bubble.right - box.right, greaterThanOrEqualTo(Space.s4), reason: line);
    }
  });
}
