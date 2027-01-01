import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/review_scheduler.dart';

void main() {
  const scheduler = BoxScheduler();
  const today = LocalDay.stored('2027-01-10');
  WordState inBox(int box, {String? due = '2027-01-10'}) =>
      WordState(box: box, dueDay: due == null ? null : LocalDay.stored(due));

  test('a word comes into the first box and is asked tomorrow', () {
    expect(scheduler.enter(today), inBox(1, due: '2027-01-11'));
  });

  group('a right answer moves a word one box on', () {
    for (final (from, to, due) in [
      (1, 2, '2027-01-12'),
      (2, 3, '2027-01-14'),
      (3, 4, '2027-01-18'),
      (4, 5, '2027-01-26'),
      (5, 6, null),
      (6, 6, null),
    ]) {
      test('from $from to $to', () {
        final next = scheduler.answer(inBox(from), correct: true, today: today);
        expect((next.box, next.dueDay, next.lastAskedDay), (to, due, today));
      });
    }
  });

  test('a wrong answer brings it back to the first box from everywhere', () {
    for (var box = 1; box <= 6; box++) {
      final next = scheduler.answer(inBox(box), correct: false, today: today);
      expect((next.box, next.dueDay, next.lastAskedDay), (1, '2027-01-11', today), reason: 'box $box');
    }
  });

  test('no word is asked twice on one day', () {
    for (var box = 1; box <= 6; box++) {
      for (final correct in [true, false]) {
        expect(scheduler.answer(inBox(box), correct: correct, today: today).isDue(today), isFalse);
      }
    }
  });

  test('looking a word up changes nothing unless it was learned', () {
    for (var box = 1; box <= 5; box++) {
      expect(scheduler.lookUp(inBox(box), today), inBox(box));
    }
    expect(scheduler.lookUp(inBox(6, due: null), today), inBox(3, due: '2027-01-14'));
  });

  test('what the reader is told about a word follows from the list of the boxes', () {
    const last = 5;
    expect(BoxScheduler.days, hasLength(last));
    expect(BoxScheduler.learned, last + 1);
    expect(
      [for (var box = 1; box <= BoxScheduler.learned; box++) WordGroup.ofBox(box)],
      [WordGroup.fresh, WordGroup.learning, WordGroup.learning, WordGroup.learning, WordGroup.firm, WordGroup.learned],
    );
  });

  test('a word is due from its day on, and never when it is learned', () {
    expect(inBox(1).isDue(today), isTrue);
    expect(inBox(1, due: '2026-12-01').isDue(today), isTrue);
    expect(inBox(1, due: '2027-01-11').isDue(today), isFalse);
    expect(inBox(6, due: null).isDue(today), isFalse);
  });
}
