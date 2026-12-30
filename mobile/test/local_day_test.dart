import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/local_day.dart';

void main() {
  group('a day ends at four in the morning', () {
    for (final (moment, day) in [
      (DateTime(2027, 1, 2, 3, 59, 59), '2027-01-01'),
      (DateTime(2027, 1, 2, 4), '2027-01-02'),
      (DateTime(2027, 1, 2, 23, 59), '2027-01-02'),
      (DateTime(2027, 1, 3), '2027-01-02'),
      (DateTime(2027, 1, 1, 0, 30), '2026-12-31'),
      (DateTime(2028, 3, 1, 1), '2028-02-29'),
    ]) {
      test('$moment', () => expect(LocalDay.of(moment), day));
    }

    test('on the clock of the reader, also when the moment is given in UTC', () {
      expect(LocalDay.of(DateTime(2027, 1, 2, 4).toUtc()), '2027-01-02');
      expect(LocalDay.of(DateTime(2027, 1, 2, 3, 59).toUtc()), '2027-01-01');
    });

    test('at every half hour of a year, also when the clocks are changed', () {
      // Some of these times do not exist everywhere, others come twice; so it goes by moments, not by the clock.
      for (var half = 0; half < 365 * 48; half++) {
        final moment = DateTime(2027).add(Duration(minutes: 30 * half));
        final date = DateTime.utc(moment.year, moment.month, moment.hour < 4 ? moment.day - 1 : moment.day);
        expect(LocalDay.of(moment), date.toIso8601String().substring(0, 10), reason: '$moment');
      }
    });
  });

  test('counts on over the end of a month and a year', () {
    expect(const LocalDay.stored('2026-12-31').plus(1), '2027-01-01');
    expect(const LocalDay.stored('2028-02-28').plus(2), '2028-03-01');
    expect(const LocalDay.stored('2027-10-20').plus(16), '2027-11-05');
  });

  test('knows which day is later', () {
    expect(const LocalDay.stored('2027-01-02').isAfter(const LocalDay.stored('2026-12-31')), isTrue);
    expect(const LocalDay.stored('2027-01-02').isAfter(const LocalDay.stored('2027-01-02')), isFalse);
  });
}
