import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

/// A sentence that is read without a sound: the pen goes from word to word, again and again. It is the sentence of the
/// reader itself, so it looks exactly like what comes after the welcome.
class LiveSentence extends StatefulWidget {
  const LiveSentence({super.key, required this.sentence});

  final ReaderSentence sentence;

  static const perWord = Duration(milliseconds: 450);
  static const atTheEnd = Duration(milliseconds: 1500);

  @override
  State<LiveSentence> createState() => _LiveSentenceState();
}

class _LiveSentenceState extends State<LiveSentence> {
  late final _word = ValueNotifier<TokenRef?>(TokenRef(widget.sentence.index, 0));
  final _nothing = ValueNotifier(const <TokenRef>{});
  Timer? _next;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _next?.cancel();
    // Whoever does not want movement sees the pen on the first word.
    if (MediaQuery.disableAnimationsOf(context)) {
      _word.value = TokenRef(widget.sentence.index, 0);
    } else {
      _wait();
    }
  }

  void _wait() {
    final isLast = _word.value!.token == widget.sentence.tokens.length - 1;
    _next = Timer(isLast ? LiveSentence.perWord + LiveSentence.atTheEnd : LiveSentence.perWord, () {
      _word.value = TokenRef(widget.sentence.index, isLast ? 0 : _word.value!.token + 1);
      _wait();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _word.dispose();
    _nothing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final step = AppText.readingSteps[AppText.defaultReadingStep];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SentenceText(
          sentence: widget.sentence,
          style: AppText.english(step.englishSize, step.englishHeight, color: colors.ink),
          markerColor: colors.markerLive(MarkerColor.yellow),
          onMarkerColor: colors.onMarker,
          activeToken: _word,
          selection: _nothing,
        ),
        if (widget.sentence.translation case final translation?)
          Padding(
            padding: const EdgeInsets.only(top: Space.beforeTranslation),
            child: Text(
              translation,
              textScaler: TextScaler.noScaling,
              style: AppText.ui(step.supportSize, step.supportHeight, color: colors.pen),
            ),
          ),
      ],
    );
  }
}
