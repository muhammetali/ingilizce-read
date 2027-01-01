import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The licences of the software in the app, by the name of each piece of it. They are in the app itself: what cannot be
/// read once cannot be read a moment later.
final licensesProvider = FutureProvider.autoDispose<Map<String, List<LicenseEntry>>>((ref) async {
  final found = <String, List<LicenseEntry>>{};
  await for (final entry in LicenseRegistry.licenses) {
    for (final package in entry.packages) {
      (found[package] ??= []).add(entry);
    }
  }
  final names = [...found.keys]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {for (final name in names) name: found[name]!};
}, retry: (_, _) => null);
