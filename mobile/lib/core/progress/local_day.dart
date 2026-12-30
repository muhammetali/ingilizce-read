import 'package:drift/drift.dart';

/// A day of the reader. It ends at four in the morning, so that reading past midnight still counts for the evening.
extension type const LocalDay._(String iso) implements String {
  /// Of the calendar and clock where the phone is.
  factory LocalDay.of(DateTime moment) {
    final local = moment.toLocal();
    // On the clock on the wall, not in elapsed hours: where the clocks change at night, both differ.
    return LocalDay._write(DateTime.utc(local.year, local.month, local.day, local.hour - lateHours));
  }

  /// As it stands in the database: YYYY-MM-DD, which sorts like the days themselves.
  const LocalDay.stored(this.iso);

  factory LocalDay._write(DateTime day) => LocalDay._(day.toIso8601String().substring(0, 10));

  /// How long after midnight the day before still goes on.
  static const lateHours = 4;

  LocalDay plus(int days) {
    final day = DateTime.parse(iso);
    return LocalDay._write(DateTime.utc(day.year, day.month, day.day + days));
  }

  /// From 1 for Monday to 7 for Sunday.
  int get weekday => DateTime.parse(iso).weekday;

  bool isAfter(LocalDay other) => iso.compareTo(other.iso) > 0;
}

class LocalDayConverter extends TypeConverter<LocalDay, String> {
  const LocalDayConverter();

  @override
  LocalDay fromSql(String fromDb) => LocalDay.stored(fromDb);

  @override
  String toSql(LocalDay value) => value.iso;
}
