import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('tr')];

  /// Which step of the welcome this is, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'3 adımdan {step}.'**
  String onboarding_step(int step);

  /// Arrow to the step before
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get onboarding_back;

  /// First step: what the app is for
  ///
  /// In tr, this message translates to:
  /// **'Kısa hikâyeler oku, dinle, satır satır anla.'**
  String get onboarding_welcome_title;

  /// Button of the first step
  ///
  /// In tr, this message translates to:
  /// **'Başla'**
  String get onboarding_welcome_action;

  /// Second step: the reader chooses the text that is easy to read
  ///
  /// In tr, this message translates to:
  /// **'Hangisini rahat okuyorsun?'**
  String get onboarding_level_title;

  /// Second step, below the question
  ///
  /// In tr, this message translates to:
  /// **'Emin değilsen kolay olanı seç. Sonra değiştirebilirsin.'**
  String get onboarding_level_body;

  /// Button of the second step
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get onboarding_level_action;

  /// Third step: the daily goal
  ///
  /// In tr, this message translates to:
  /// **'Günde kaç dakika ayırırsın?'**
  String get onboarding_goal_title;

  /// Third step, below the question
  ///
  /// In tr, this message translates to:
  /// **'Az ama her gün, çok ama arada bir okumaktan iyidir.'**
  String get onboarding_goal_body;

  /// One of the daily goals
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dakika'**
  String onboarding_goal_choice(int minutes);

  /// Button of the third step
  ///
  /// In tr, this message translates to:
  /// **'Okumaya başla'**
  String get onboarding_goal_action;

  /// Shortly shown when the phone could not write down what the reader chose
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi. Yeniden dene.'**
  String get save_failed;

  /// Tab and title of the list of stories
  ///
  /// In tr, this message translates to:
  /// **'Kütüphane'**
  String get library_title;

  /// Said to a screen reader while the first catalog is on its way
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeler yükleniyor'**
  String get catalog_loading;

  /// How long a story is
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dakika, {words} kelime'**
  String library_story_info(int minutes, int words);

  /// How much of a unit is read, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'{total} hikâyeden {read} tanesi okundu'**
  String library_unit_progress(int read, int total);

  /// Line above the list when the catalog could not be checked
  ///
  /// In tr, this message translates to:
  /// **'Çevrimdışısın. İndirdiğin hikâyeleri okuyabilirsin.'**
  String get library_offline;

  /// Line above the list when the catalog is too new for this app
  ///
  /// In tr, this message translates to:
  /// **'Yeni hikâyeler için uygulamayı güncelle.'**
  String get catalog_update_app;

  /// The level has no stories
  ///
  /// In tr, this message translates to:
  /// **'Bu seviyede henüz hikâye yok'**
  String get library_empty_title;

  /// The level has no stories
  ///
  /// In tr, this message translates to:
  /// **'Yakında eklenecek.'**
  String get library_empty_body;

  /// There is no catalog on the phone and none could be fetched
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeler yüklenemedi'**
  String get catalog_failed_title;

  /// There is no catalog on the phone and none could be fetched
  ///
  /// In tr, this message translates to:
  /// **'İnternet bağlantını denetleyip yeniden dene.'**
  String get catalog_failed_body;

  /// Button that looks for the catalog again
  ///
  /// In tr, this message translates to:
  /// **'Yeniden dene'**
  String get catalog_failed_action;

  /// The database of the phone could not be read
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı kapatıp yeniden aç.'**
  String get catalog_unreadable_body;

  /// Tab and title of the word review
  ///
  /// In tr, this message translates to:
  /// **'Tekrar'**
  String get review_title;

  /// Tab and title of the reader's progress
  ///
  /// In tr, this message translates to:
  /// **'İlerleme'**
  String get progress_title;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
