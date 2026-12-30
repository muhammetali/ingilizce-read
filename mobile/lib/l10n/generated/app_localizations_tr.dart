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
  String get level_title => 'Seviye';

  @override
  String library_level(String code) {
    return 'Seviye $code, değiştir';
  }

  @override
  String library_goal(int done, int goal) {
    return 'Bugün $done / $goal dakika';
  }

  @override
  String library_goal_label(int done, int goal) {
    return 'Bugünkü hedef $goal dakika, $done dakikası tamam';
  }

  @override
  String get library_goal_done => 'Bugünkü hedef tamam';

  @override
  String get library_continue => 'Devam et';

  @override
  String get library_next => 'Sıradaki';

  @override
  String get library_story_read => 'Bitti';

  @override
  String library_story_position(int done, int total) {
    return '$done / $total';
  }

  @override
  String library_story_position_label(int done, int total) {
    return '$total cümleden $done tanesi okundu';
  }

  @override
  String get library_story_downloading => 'İndiriliyor';

  @override
  String get library_story_not_downloaded => 'İndirilmemiş';

  @override
  String get library_story_unavailable => 'Okumak için internet gerekir';

  @override
  String get library_story_options => 'Seçenekler';

  @override
  String get library_download_failed => 'Hikâye indirilemedi. Yeniden dene.';

  @override
  String get library_download_offline => 'Bu hikâyeyi okumak için internete bağlan.';

  @override
  String get library_download_full => 'Hikâye indirilemedi. Telefonda yer aç.';

  @override
  String get library_story_restart => 'Baştan başla';

  @override
  String get library_story_words => 'Kelimeleri gör';

  @override
  String get library_story_remove => 'İndirileni sil';

  @override
  String get library_words_title => 'Yeni kelimeler';

  @override
  String get library_words_loading => 'Kelimeler yükleniyor';

  @override
  String get library_words_failed_title => 'Kelimeler yüklenemedi';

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
