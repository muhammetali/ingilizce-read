import 'dart:ui';

import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';

/// The language that the course teaches; null while this phone has no catalog.
final learnedLanguageProvider = queryProvider<Locale?>((ref) {
  final database = ref.watch(databaseProvider);
  final query = database.select(database.catalogState)
    ..where((row) => row.course.equals(ref.watch(envProvider).course));
  return query.watchSingleOrNull().map((row) => row == null ? null : localeOf(row.learningLanguage));
});

/// Reads a BCP 47 code as the panel has it: a language, and then a script or a region or both.
Locale localeOf(String code) {
  final [language, ...rest] = code.split('-');
  const lettersOfScript = 4;
  return Locale.fromSubtags(
    languageCode: language,
    scriptCode: rest.where((part) => part.length == lettersOfScript).firstOrNull,
    countryCode: rest.where((part) => part.length < lettersOfScript).firstOrNull,
  );
}
