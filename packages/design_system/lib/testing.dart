/// For the tests of this package and of those that use it.
library;

import 'package:flutter/semantics.dart';

/// The parts of a label that a screen reader is told to read in another language than that of the interface, with the
/// code of that language.
List<(String language, String text)> partsInOtherLanguages(AttributedString label) => [
  for (final attribute in label.attributes)
    if (attribute is LocaleStringAttribute)
      (attribute.locale.toLanguageTag(), attribute.range.textInside(label.string)),
];
