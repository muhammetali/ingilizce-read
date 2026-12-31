import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a page in the browser of the phone. Says whether that worked.
final openWebPageProvider = Provider<Future<bool> Function(Uri address)>(
  (ref) => (address) async {
    try {
      return await launchUrl(address, mode: LaunchMode.externalApplication);
    } on Object catch (error, stack) {
      logError(error, stack);
      return false;
    }
  },
);
