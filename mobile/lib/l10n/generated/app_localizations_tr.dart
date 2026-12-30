// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String onboarding_step(int step) {
    return '3 adımdan $step.';
  }

  @override
  String get onboarding_back => 'Geri';

  @override
  String get onboarding_welcome_title => 'Kısa hikâyeler oku, dinle, satır satır anla.';

  @override
  String get onboarding_welcome_action => 'Başla';

  @override
  String get onboarding_level_title => 'Hangisini rahat okuyorsun?';

  @override
  String get onboarding_level_body => 'Emin değilsen kolay olanı seç. Sonra değiştirebilirsin.';

  @override
  String get onboarding_level_action => 'Devam et';

  @override
  String get onboarding_goal_title => 'Günde kaç dakika ayırırsın?';

  @override
  String get onboarding_goal_body => 'Az ama her gün, çok ama arada bir okumaktan iyidir.';

  @override
  String onboarding_goal_choice(int minutes) {
    return '$minutes dakika';
  }

  @override
  String get onboarding_goal_action => 'Okumaya başla';

  @override
  String get save_failed => 'Kaydedilemedi. Yeniden dene.';

  @override
  String get library_title => 'Kütüphane';

  @override
  String get catalog_loading => 'Hikâyeler yükleniyor';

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
  String get catalog_update_app => 'Yeni hikâyeler için uygulamayı güncelle.';

  @override
  String get library_empty_title => 'Bu seviyede henüz hikâye yok';

  @override
  String get library_empty_body => 'Yakında eklenecek.';

  @override
  String get catalog_failed_title => 'Hikâyeler yüklenemedi';

  @override
  String get catalog_failed_body => 'İnternet bağlantını denetleyip yeniden dene.';

  @override
  String get catalog_failed_action => 'Yeniden dene';

  @override
  String get catalog_unreadable_body => 'Uygulamayı kapatıp yeniden aç.';

  @override
  String get review_title => 'Tekrar';

  @override
  String get progress_title => 'İlerleme';
}
