import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/learned_language.dart';

void main() {
  test('the code of a language becomes a locale and the same code again', () {
    for (final code in ['en', 'pt-BR', 'zh-Hans', 'zh-Hant-TW', 'es-419', 'fil']) {
      expect(localeOf(code).toLanguageTag(), code);
    }
    expect(localeOf('en'), const Locale('en'));
  });
}
