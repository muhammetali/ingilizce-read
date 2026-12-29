// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get library_title => 'Kütüphane';

  @override
  String get library_loading => 'Hikâyeler yükleniyor';

  @override
  String library_story_info(int minutes, int words) {
    return '$minutes dakika, $words kelime';
  }

  @override
  String library_unit_progress(int read, int total) {
    return '$total hikâyeden $read tanesi okundu';
  }

  @override
  String get library_offline => 'Çevrimdışısın. İndirdiğin hikâyeleri okuyabilirsin.';

  @override
  String get library_update_app => 'Yeni hikâyeler için uygulamayı güncelle.';

  @override
  String get library_empty_title => 'Bu seviyede henüz hikâye yok';

  @override
  String get library_empty_body => 'Yakında eklenecek.';

  @override
  String get library_failed_title => 'Hikâyeler yüklenemedi';

  @override
  String get library_failed_body => 'İnternet bağlantını denetleyip yeniden dene.';

  @override
  String get library_failed_action => 'Yeniden dene';

  @override
  String get library_unreadable_body => 'Uygulamayı kapatıp yeniden aç.';

  @override
  String get review_title => 'Tekrar';

  @override
  String get progress_title => 'İlerleme';
}
