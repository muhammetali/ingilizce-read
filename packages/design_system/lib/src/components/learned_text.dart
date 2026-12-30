import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// Which language is being learned below here. A screen reader needs it: what it is not told, it reads as if it were in
/// the language of the interface.
class LearnedLanguage extends InheritedWidget {
  const LearnedLanguage({super.key, required this.locale, required super.child});

  /// Null while it is not known.
  final Locale? locale;

  static Locale? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LearnedLanguage>()?.locale;

  @override
  bool updateShouldNotify(LearnedLanguage oldWidget) => locale != oldWidget.locale;
}

/// A text in the language being learned.
class LearnedText extends StatelessWidget {
  const LearnedText(this.text, {super.key, required this.style, this.textScaler, this.around});

  final String text;
  final TextStyle style;
  final TextScaler? textScaler;

  /// Puts what is in the reader's language around it, such as the meaning of a word behind the word.
  final String Function(String text)? around;

  @override
  Widget build(BuildContext context) {
    final locale = LearnedLanguage.of(context);
    final (before, after) = _around(around);
    return Text.rich(
      TextSpan(
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(text: text, locale: locale),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
      style: style,
      textScaler: textScaler,
    );
  }
}

/// The same for a label that only a screen reader has.
AttributedString learnedLabel(BuildContext context, String text, {String Function(String text)? around}) {
  final locale = LearnedLanguage.of(context);
  final (before, after) = _around(around);
  return AttributedString(
    '$before$text$after',
    attributes: [
      if (locale != null && text.isNotEmpty)
        LocaleStringAttribute(
          range: TextRange(start: before.length, end: before.length + text.length),
          locale: locale,
        ),
    ],
  );
}

/// What [around] puts before and behind a text. It is asked with a sign that no text contains, because a short word
/// could be found in the words around it as well.
(String before, String after) _around(String Function(String text)? around) {
  if (around == null) return ('', '');
  const place = '\uFFFC';
  final [before, after] = around(place).split(place);
  return (before, after);
}
