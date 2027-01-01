import 'dart:math';

/// How many wrong answers stand beside the right one.
const wrongMeaningCount = 2;

/// Chooses from [sources] meanings that nobody could take for one of [right] or for each other. A later source is only
/// asked when those before it do not give enough. Null when all of them do not.
List<String>? wrongMeanings(List<String> right, {required List<Iterable<String>> sources, required Random random}) {
  final wrong = <String>[];
  for (final source in sources) {
    for (final meaning in source.toList()..shuffle(random)) {
      if ([...right, ...wrong].any((taken) => meanAlike(meaning, taken))) continue;
      wrong.add(meaning);
      if (wrong.length == wrongMeaningCount) return wrong;
    }
  }
  return null;
}

/// Whether one of them could be taken for the other: a part of it is in a part of the other.
///
/// The publisher chooses the wrong answers of the quiz by the same rule (apps/assessment/meanings.py); both are tested
/// with contracts/behaviour/meanings.json.
bool meanAlike(String one, String other) =>
    _parts(one).any((a) => _parts(other).any((b) => a.contains(b) || b.contains(a)));

final _separators = RegExp('[;,/()]');

List<String> _parts(String text) => [
  for (final part in _folded(text).split(_separators))
    if (part.trim().isNotEmpty) part.trim(),
];

/// The text without what capitals and small letters tell apart, as the publisher folds it there with `str.casefold`.
/// A phone has no such rule, so it is put together here, and the two must stay alike.
///
/// Capitals first: the small letters that share a capital are one letter (the long s and s, the two shapes of the Greek
/// s). Then the letters that stand for several. The four letters i of Turkish become one on both sides: no single rule
/// turns capitals into small letters for every language.
String _folded(String text) => text
    .toUpperCase()
    .toLowerCase()
    .replaceAllMapped(_severalInOne, (found) => _several[found[0]]!)
    .replaceAll('\u0307', '')
    .replaceAll('ı', 'i');

/// The letters of Latin script that fold into several. Other scripts have such letters too (old Greek, Armenian); no
/// language of a reader is written in them yet.
const _several = {
  'ß': 'ss',
  'ẞ': 'ss',
  'ŉ': '\u02bcn',
  'ǰ': 'j\u030c',
  'ẖ': 'h\u0331',
  'ẗ': 't\u0308',
  'ẘ': 'w\u030a',
  'ẙ': 'y\u030a',
  'ẚ': 'a\u02be',
  // What is printed as one: ff, fi, fl, ffi, ffl, and st in its two shapes.
  '\ufb00': 'ff',
  '\ufb01': 'fi',
  '\ufb02': 'fl',
  '\ufb03': 'ffi',
  '\ufb04': 'ffl',
  '\ufb05': 'st',
  '\ufb06': 'st',
};

final _severalInOne = RegExp('[${_several.keys.join()}]');
