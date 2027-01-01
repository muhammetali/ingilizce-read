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

  // The publisher folds the letters (str.casefold in apps/assessment/meanings.py); a phone has nothing of the kind. The
  // answers below are the publisher's.
  group('letters fall together as they do for the publisher:', () {
    for (final (one, other, alike, because) in [
      ('Straße', 'STRASSE', true, 'the sharp s is two in capitals'),
      ('Straße', 'Strafe', false, 'and no other letter'),
      ('o\ufb00en', 'OFFEN', true, 'two letters that are printed as one are still two'),
      ('\ufb01yat', 'fiyat', true, 'the same with f and i, and an i that keeps its dot'),
      ('Wa\u017f\u017fer', 'WASSER', true, 'the long s is an s'),
      ('δρόμος', 'ΔΡΌΜΟΣ', true, 'the last s of a Greek word has a shape of its own'),
      ('\u00b5m', '\u039cM', true, 'the sign for a millionth is a Greek m'),
      ('kitap', 'KİTAP', true, 'the letters of Turkish still do'),
      ('ılık', 'ILIK', true, 'the letters of Turkish still do'),
    ]) {
      test('"$one" and "$other"', () {
        expect(meanAlike(one, other), alike, reason: because);
        expect(meanAlike(other, one), alike, reason: because);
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
