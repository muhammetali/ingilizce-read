/// A time on the clock on the wall, as it stands in the database: HH:MM.
extension type const ClockTime.stored(String text) implements String {
  factory ClockTime({required int hour, required int minute}) => ClockTime.stored('${_two(hour)}:${_two(minute)}');

  static String _two(int number) => number.toString().padLeft(2, '0');

  int get hour => int.parse(text.substring(0, 2));
  int get minute => int.parse(text.substring(3));
}
