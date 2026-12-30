import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:litline/features/review/application/wrong_meanings.dart';

void main() {
  group('two meanings could be taken for each other or not, as the publisher sees it:', () {
    final file = File('../contracts/behaviour/meanings.json');
    final cases = (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['cases']! as List<Object?>;
    for (final {'one': one as String, 'other': other as String, 'alike': alike, 'because': because}
        in cases.cast<Map<String, Object?>>()) {
      test('"$one" and "$other"', () {
        expect(meanAlike(one, other), alike, reason: '$because');
        expect(meanAlike(other, one), alike, reason: '$because');
      });
    }
  });

  group('wrong meanings', () {
    test('are never like the right one or like each other', () {
      for (var seed = 0; seed < 50; seed++) {
        final wrong = wrongMeanings(
          ['almak', 'binmek'],
          sources: [
            ['satın almak', 'inmek', 'bakmak', 'bakmak; görmek', 'açmak'],
          ],
          random: Random(seed),
        )!;
        expect(wrong, hasLength(2));
        expect(wrong, contains('açmak'));
        expect(wrong.last, isNot(wrong.first));
        expect(wrong.any((meaning) => meaning.contains('almak') || meaning.contains('inmek')), isFalse);
      }
    });

    test('come from a later source only when the first one does not give enough', () {
      List<String>? from(List<List<String>> sources) => wrongMeanings(['ev'], sources: sources, random: Random(1));
      expect(
        from([
          ['yol', 'kapı'],
          ['otobüs'],
        ]),
        unorderedEquals(['yol', 'kapı']),
      );
      expect(
        from([
          ['yol'],
          ['otobüs'],
        ]),
        ['yol', 'otobüs'],
      );
      expect(
        from([
          ['yol'],
          ['yol'],
        ]),
        isNull,
      );
    });
  });
}
