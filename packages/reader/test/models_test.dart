import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

void main() {
  test('a sentence is cut out with a little silence, but never beyond the narration', () {
    ReaderSentence sentence(int index, int startMs, int endMs) =>
        ReaderSentence(index: index, text: '', tokens: const [], startMs: startMs, endMs: endMs);
    final story = ReaderStory(
      title: '',
      paragraphs: const [
        [0, 1, 2],
      ],
      sentences: [sentence(0, 10, 900), sentence(1, 1500, 2400), sentence(2, 3000, 3980)],
      duration: const Duration(seconds: 4),
    );
    AudioClip clip(int from, int to) => AudioClip(
      from: Duration(milliseconds: from),
      to: Duration(milliseconds: to),
    );
    expect([for (var i = 0; i < 3; i++) story.clipOf(i)], [clip(0, 960), clip(1460, 2460), clip(2960, 4000)]);
  });
}
