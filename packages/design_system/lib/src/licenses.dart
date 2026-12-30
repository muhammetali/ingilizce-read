import 'package:design_system/src/typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Puts the licences of the typefaces on the page with all the others. Called once, when the app starts.
void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
  for (final family in [AppFonts.english, AppFonts.ui]) {
    yield LicenseEntryWithLineBreaks([
      family,
    ], await rootBundle.loadString('packages/${AppFonts.package}/assets/fonts/OFL-$family.txt'));
  }
});
