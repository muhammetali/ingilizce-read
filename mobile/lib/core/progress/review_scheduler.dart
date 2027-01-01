import 'package:flutter/foundation.dart';
import 'package:litline/core/progress/local_day.dart';

/// Where a word stands in the review.
@immutable
class WordState {
  const WordState({required this.box, required this.dueDay, this.lastAskedDay});

  final int box;

  /// Null when it is not asked any more.
  final LocalDay? dueDay;
  final LocalDay? lastAskedDay;

  bool isDue(LocalDay today) => dueDay != null && !dueDay!.isAfter(today);

  @override
  bool operator ==(Object other) =>
      other is WordState && other.box == box && other.dueDay == dueDay && other.lastAskedDay == lastAskedDay;

  @override
  int get hashCode => Object.hash(box, dueDay, lastAskedDay);

  @override
  String toString() => 'WordState(box $box, due $dueDay, asked $lastAskedDay)';
}

/// How well a word is known, as the reader sees it.
enum WordGroup {
  fresh,
  learning,
  firm,
  learned;

  /// New in the first box, firm in the last one, learned after it.
  factory WordGroup.ofBox(int box) {
    final last = BoxScheduler.days.length;
    if (box > last) return learned;
    if (box == last) return firm;
    return box == 1 ? fresh : learning;
  }
}

/// Decides when a word is asked again.
abstract interface class ReviewScheduler {
  /// The word comes into the review.
  WordState enter(LocalDay today);

  /// The reader answered a question about the word.
  WordState answer(WordState word, {required bool correct, required LocalDay today});

  /// The reader looked up a word that is in the review already.
  WordState lookUp(WordState word, LocalDay today);
}

/// Spaced repetition with boxes. Every right answer moves a word one box on, a wrong one back to the first.
class BoxScheduler implements ReviewScheduler {
  const BoxScheduler();

  /// How many days until a word in box 1, 2, 3 ... is asked again. There are as many boxes as entries; everything
  /// else that is said about the boxes follows from this list.
  static const days = [1, 2, 4, 8, 16];

  /// After the last box: learned.
  static final learned = days.length + 1;

  /// Where a word goes that was learned and had to be looked up again.
  static const forgotten = 3;

  static WordState _into(int box, LocalDay today, {LocalDay? lastAskedDay}) =>
      WordState(box: box, dueDay: box == learned ? null : today.plus(days[box - 1]), lastAskedDay: lastAskedDay);

  @override
  WordState enter(LocalDay today) => _into(1, today);

  @override
  WordState answer(WordState word, {required bool correct, required LocalDay today}) =>
      _into(correct ? (word.box == learned ? learned : word.box + 1) : 1, today, lastAskedDay: today);

  @override
  WordState lookUp(WordState word, LocalDay today) =>
      word.box == learned ? _into(forgotten, today, lastAskedDay: word.lastAskedDay) : word;
}
