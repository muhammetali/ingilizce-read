import 'package:reader/src/models.dart';

/// Which sentence and word are being spoken at [positionMs].
///
/// The sentence is the last one that has started; the word is the last one in
/// it that has started, so the marker stays on a word until the next begins.
({int? sentence, int? token}) locate(List<ReaderSentence> sentences, int positionMs) {
  final sentence = lastStarted(sentences.length, (i) => sentences[i].startMs, positionMs);
  if (sentence == null) return (sentence: null, token: null);
  return (sentence: sentence, token: tokenAt(sentences[sentence], positionMs));
}

int? tokenAt(ReaderSentence sentence, int positionMs) =>
    lastStarted(sentence.tokens.length, (i) => sentence.tokens[i].startMs, positionMs);

/// Index of the last item whose start is at or before [value], or null.
int? lastStarted(int length, int Function(int index) startOf, int value) {
  var low = 0;
  var high = length - 1;
  int? found;
  while (low <= high) {
    final middle = (low + high) >> 1;
    if (startOf(middle) <= value) {
      found = middle;
      low = middle + 1;
    } else {
      high = middle - 1;
    }
  }
  return found;
}
