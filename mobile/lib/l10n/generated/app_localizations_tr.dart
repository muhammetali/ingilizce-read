// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String onboarding_step(int step, int steps) {
    return '$steps adımdan $step.';
  }

  @override
  String get back => 'Geri';

  @override
  String get onboarding_welcome_title => 'Kısa hikâyeler oku, dinle, satır satır anla.';

  @override
  String get onboarding_welcome_action => 'Başla';

  @override
  String get onboarding_level_title => 'Hangisini rahat okuyorsun?';

  @override
  String get onboarding_level_body => 'Emin değilsen kolay olanı seç. Sonra değiştirebilirsin.';

  @override
  String get onboarding_goal_title => 'Günde kaç dakika ayırırsın?';

  @override
  String get onboarding_goal_body => 'Az ama her gün, çok ama arada bir okumaktan iyidir.';

  @override
  String minutes(int minutes) {
    return '$minutes dakika';
  }

  @override
  String get onboarding_goal_action => 'Okumaya başla';

  @override
  String get onboarding_goal_busy => 'Hazırlanıyor';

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
  String daily_goal_today(int done, int goal) {
    return 'Bugün $done / $goal dakika';
  }

  @override
  String daily_goal_label(int done, int goal) {
    return 'Bugünkü hedef $goal dakika, $done dakikası tamam';
  }

  @override
  String get daily_goal_done => 'Bugünkü hedef tamam';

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
  String story_position_label(int done, int total) {
    return '$total cümleden $done tanesi okundu';
  }

  @override
  String get library_story_downloading => 'İndiriliyor. Durdurmak için dokun.';

  @override
  String get library_story_not_downloaded => 'İndirilmemiş';

  @override
  String get library_story_unavailable => 'Okumak için internet gerekir';

  @override
  String get library_story_options => 'Seçenekler';

  @override
  String get story_failed => 'Hikâye indirilemedi. Yeniden dene.';

  @override
  String get story_failed_offline => 'Bu hikâyeyi okumak için internete bağlan.';

  @override
  String get story_failed_full => 'Hikâye indirilemedi. Telefonda yer aç.';

  @override
  String get library_story_restart => 'Baştan başla';

  @override
  String get library_story_words => 'Kelimeleri gör';

  @override
  String get library_story_remove => 'İndirileni sil';

  @override
  String get library_story_removed => 'İndirilen silindi.';

  @override
  String get library_story_remove_failed => 'Hikâye silinemedi. Yeniden dene.';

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
  String get ad_label => 'Reklam';

  @override
  String get ad_choices => 'Reklam tercihleri';

  @override
  String get privacy_policy => 'Gizlilik politikası';

  @override
  String get privacy_policy_page => 'gizlilik';

  @override
  String page_failed(String address) {
    return 'Sayfa açılamadı. Tarayıcında aç: $address';
  }

  @override
  String get library_empty_title => 'Bu seviyede henüz hikâye yok';

  @override
  String get library_empty_body => 'Yakında eklenecek.';

  @override
  String get catalog_failed_title => 'Hikâyeler yüklenemedi';

  @override
  String get catalog_failed_body => 'İnternet bağlantını denetleyip yeniden dene.';

  @override
  String get catalog_failed_full => 'Telefonda yer açıp yeniden dene.';

  @override
  String get try_again => 'Yeniden dene';

  @override
  String get catalog_unreadable_body => 'Uygulamayı kapatıp yeniden aç.';

  @override
  String get close => 'Kapat';

  @override
  String get story_opening => 'Hikâye açılıyor';

  @override
  String get story_not_opened_title => 'Hikâye açılamadı';

  @override
  String get reader_hint => 'Dinlemek için oynat; anlamı için kelimeye dokun, cümleye basılı tut.';

  @override
  String get reader_tap_to_read_on => 'Sonraki cümle için boş bir yere dokun.';

  @override
  String get reader_previous => 'Önceki cümle';

  @override
  String get reader_play => 'Oynat';

  @override
  String get reader_pause => 'Duraklat';

  @override
  String get reader_next => 'Sonraki cümle';

  @override
  String get reader_translation_shown => 'Çeviri açık';

  @override
  String get reader_translation_on_tap => 'Çeviri dokunuşla';

  @override
  String get reader_translation_hidden => 'Çeviri kapalı';

  @override
  String get reader_back_to_reading => 'Okunan yere dön';

  @override
  String get story_end_finished => 'Bitti.';

  @override
  String story_end_summary(int minutes, int words) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes dakika okudun',
      zero: 'Bir dakikadan az okudun',
    );
    String _temp1 = intl.Intl.pluralLogic(words, locale: localeName, other: ', $words kelimeye baktın.', zero: '.');
    return '$_temp0$_temp1';
  }

  @override
  String get story_end_words => 'Baktığın kelimeler';

  @override
  String get story_end_quiz => 'Teste geç';

  @override
  String get story_end_reread => 'Çevirisiz tekrar oku';

  @override
  String get story_end_not_kept => 'Hikâyeyi bitirdiğin kaydedilemedi.';

  @override
  String get story_end_keeping => 'Kaydediliyor';

  @override
  String get back_to_library => 'Kütüphaneye dön';

  @override
  String get reader_open_sentence => 'Cümleyi aç';

  @override
  String get reader_show_translation => 'Çeviriyi göster';

  @override
  String get reader_hide_translation => 'Çeviriyi gizle';

  @override
  String get reader_speak_word => 'Kelimeyi dinle';

  @override
  String get listen_stop => 'Durdur';

  @override
  String get listen_sentence => 'Cümleyi dinle';

  @override
  String get reader_listen_slowly => 'Yavaş dinle';

  @override
  String get reader_audio_failed_title => 'Ses açılamadı';

  @override
  String get reader_audio_failed_body => 'Hikâyeyi yeniden indirmeyi dene.';

  @override
  String get reader_audio_failed_action => 'Yeniden indir';

  @override
  String get reader_audio_fetching => 'Yeniden indiriliyor';

  @override
  String get reader_sound_refused_title => 'Ses şu an çalınamıyor';

  @override
  String get reader_sound_refused_body => 'Telefondaki arama ya da başka bir ses bitince yeniden dene.';

  @override
  String get reader_word_silent => 'Kelimenin sesi çalınamadı.';

  @override
  String word_dictionary_line(String lemma, String pos) {
    return '$lemma, $pos';
  }

  @override
  String word_pos(String pos) {
    String _temp0 = intl.Intl.selectLogic(pos, {
      'ADJ': 'sıfat',
      'ADP': 'edat',
      'ADV': 'zarf',
      'AUX': 'yardımcı fiil',
      'CCONJ': 'bağlaç',
      'DET': 'belirleyici',
      'INTJ': 'ünlem',
      'NOUN': 'isim',
      'NUM': 'sayı',
      'PART': 'yardımcı kelime',
      'PRON': 'zamir',
      'PROPN': 'özel ad',
      'SCONJ': 'bağlaç',
      'VERB': 'fiil',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get reading_settings => 'Okuma ayarları';

  @override
  String get reading_size => 'Yazı boyutu';

  @override
  String get reading_size_letter => 'A';

  @override
  String reading_size_value(int step, int steps) {
    return '$step / $steps';
  }

  @override
  String get reading_voice => 'Ses';

  @override
  String get reading_voice_female => 'Kadın';

  @override
  String get reading_voice_male => 'Erkek';

  @override
  String get reading_voice_loading => 'Bu ses indiriliyor.';

  @override
  String get reading_voice_offline => 'Bu ses internet gelince inecek.';

  @override
  String get reading_voice_failed => 'Bu ses indirilemedi. Hikâyeyi kapatıp yeniden aç.';

  @override
  String get reading_speed => 'Hız';

  @override
  String get reading_speed_slow => 'Yavaş';

  @override
  String get reading_speed_calm => 'Sakin';

  @override
  String get reading_speed_normal => 'Normal';

  @override
  String get reading_pause => 'Cümle arası';

  @override
  String get reading_pause_none => 'Yok';

  @override
  String get reading_pause_one => '1 sn';

  @override
  String get reading_pause_two => '2 sn';

  @override
  String get reading_pause_tap => 'Dokununca';

  @override
  String get reading_theme => 'Tema';

  @override
  String get reading_theme_white => 'Beyaz';

  @override
  String get reading_theme_straw => 'Saman';

  @override
  String get reading_theme_night => 'Gece';

  @override
  String get reading_marker => 'Kalem';

  @override
  String get reading_marker_yellow => 'Sarı';

  @override
  String get reading_marker_green => 'Yeşil';

  @override
  String get reading_marker_pink => 'Pembe';

  @override
  String get reading_marker_orange => 'Turuncu';

  @override
  String get reading_marker_blue => 'Mavi';

  @override
  String quiz_progress(int number, int total) {
    return '$total sorudan $number.';
  }

  @override
  String position(int number, int total) {
    return '$number / $total';
  }

  @override
  String get quiz_word_question => 'Bu cümlede işaretli kelimenin anlamı ne?';

  @override
  String marked_word(String word) {
    return 'İşaretli kelime: $word';
  }

  @override
  String get quiz_listening_question => 'Hangi cümleyi duydun?';

  @override
  String get answer_right => 'Doğru';

  @override
  String get answer_wrong => 'Yanlış';

  @override
  String get go_on => 'Devam et';

  @override
  String get quiz_leave_title => 'Testten çıkılsın mı?';

  @override
  String get quiz_leave_body => 'Yanıtların kaydedilmez.';

  @override
  String get quiz_leave => 'Çık';

  @override
  String get quiz_stay => 'Teste dön';

  @override
  String get quiz_result_all => 'Hepsi doğru.';

  @override
  String get quiz_audio_failed => 'Ses şu an çalınamıyor. Birazdan yeniden dinle.';

  @override
  String get quiz_result_right => 'doğru';

  @override
  String get quiz_result_unwritten => 'Yanıtların kaydedilmedi.';

  @override
  String get quiz_result_missed => 'Yanlış yaptığın';

  @override
  String get quiz_result_words => 'Tekrar listene eklendi';

  @override
  String level_too_easy(String code) {
    return 'Bu seviye sana kolay geliyor olabilir. $code seviyesini denemek ister misin?';
  }

  @override
  String level_too_hard(String code) {
    return 'Bu seviye biraz zor olabilir. $code seviyesine dönmek ister misin?';
  }

  @override
  String level_take(String code) {
    return '$code seviyesine geç';
  }

  @override
  String get level_keep => 'Burada kal';

  @override
  String level_taken(String code) {
    return 'Seviyen artık $code.';
  }

  @override
  String get next_story => 'Sıradaki hikâye';

  @override
  String get review_title => 'Tekrar';

  @override
  String get review_empty_title => 'Henüz kelimen yok';

  @override
  String get review_empty_body => 'Okurken bir kelimeye dokunduğunda buraya eklenir.';

  @override
  String get review_to_library => 'Kütüphaneye git';

  @override
  String get review_failed_title => 'Kelimelerin açılamadı';

  @override
  String get review_words => 'Kelimelerin';

  @override
  String get review_waiting => 'kelime bugün seni bekliyor';

  @override
  String get review_start => 'Tekrara başla';

  @override
  String get review_done => 'Bugünlük bu kadar.';

  @override
  String review_tomorrow(int count) {
    return 'Yarın $count kelime seni bekliyor.';
  }

  @override
  String review_progress(int number, int total) {
    return '$total kelimeden $number.';
  }

  @override
  String get review_audio_failed => 'Ses açılamadı. Cümleyi okuyup yanıtla.';

  @override
  String get review_reveal => 'Anlamı göster';

  @override
  String get review_knew => 'Bildim';

  @override
  String get review_did_not_know => 'Bilemedim';

  @override
  String review_end(int count) {
    return '$count kelime tekrar ettin.';
  }

  @override
  String get review_end_all => 'Hepsini bildin.';

  @override
  String review_end_known(int known) {
    return '$known tanesini bildin.';
  }

  @override
  String get review_end_missed => 'Yarın yeniden sorulacaklar';

  @override
  String get review_finish => 'Bitir';

  @override
  String review_group(String group) {
    String _temp0 = intl.Intl.selectLogic(group, {
      'fresh': 'Yeni',
      'learning': 'Öğreniliyor',
      'firm': 'Sağlam',
      'learned': 'Öğrenildi',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get daily_goal => 'Günlük hedef';

  @override
  String get reminder_title => 'Hatırlatma';

  @override
  String get reminder_about => 'Her gün, seçtiğin saatten sonra bir kez haber verir. O gün hedefini tuttuysan vermez.';

  @override
  String get reminder_off => 'Kapalı';

  @override
  String get reminder_on => 'Açık';

  @override
  String get reminder_time => 'Saat';

  @override
  String get reminder_blocked => 'Bildirim izni kapalı. Telefon ayarlarından açabilirsin.';

  @override
  String get reminder_text => 'Bugünkü hikâyen hazır.';

  @override
  String get settings_title => 'Ayarlar';

  @override
  String get settings_level => 'Seviye';

  @override
  String get downloads_title => 'İndirilenler';

  @override
  String downloads_size(int megabytes) {
    return '$megabytes MB';
  }

  @override
  String downloads_summary(int stories, String size) {
    return '$stories hikâye, $size';
  }

  @override
  String get downloads_none => 'İndirilmiş hikâye yok.';

  @override
  String get downloads_unreadable => 'İndirilenler okunamadı. Uygulamayı kapatıp yeniden aç.';

  @override
  String get downloads_remove => 'Hepsini sil';

  @override
  String get downloads_remove_title => 'İndirilen hikâyeler silinsin mi?';

  @override
  String get downloads_remove_body => 'İlerlemen silinmez.';

  @override
  String get downloads_remove_agree => 'Sil';

  @override
  String get downloads_remove_failed => 'Hikâyeler silinemedi. Yeniden dene.';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get about_title => 'Hakkında';

  @override
  String about_version(String name, int build) {
    return 'Sürüm $name ($build)';
  }

  @override
  String get about_stories => 'Hikâyeler yapay zekâ yardımıyla yazılır ve seslendirilir, insan tarafından denetlenir.';

  @override
  String get about_licenses => 'Açık kaynak lisansları';

  @override
  String get licenses_loading => 'Lisanslar açılıyor';

  @override
  String get licenses_failed_title => 'Lisanslar açılamadı';

  @override
  String get about_credits => 'İçerik ve atıflar';

  @override
  String get about_credits_fonts => 'Yazı tipleri: Literata ve Figtree, SIL Open Font License 1.1.';

  @override
  String get about_credits_voices => 'Sesler: Kokoro-82M modeli, Apache License 2.0.';

  @override
  String get about_credits_words =>
      'Kelime seviyeleri: The CEFR-J Wordlist Version 1.6. Derleyen: Yukio Tono, Tokyo University of Foreign Studies. 31.12.2026’da alındığı yer: https://www.cefr-j.org/download.html';

  @override
  String get about_credits_words_note => 'CEFR-J projesi bu uygulamayı resmî olarak onaylamaz, denetlemez ve önermez.';

  @override
  String get preview_title => 'Önizleme kipi';

  @override
  String get preview_body => 'Yayınlanmamış hikâyeleri açar. Jetonu yönetim panelinden alırsın.';

  @override
  String get preview_token => 'Jeton';

  @override
  String get preview_token_wrong => 'Jeton geçersiz. Yönetim panelinden yenisini al.';

  @override
  String get preview_offline => 'Sunucuya ulaşılamadı. Bağlantını denetleyip yeniden dene.';

  @override
  String get preview_failed => 'Önizleme açılamadı. Biraz sonra yeniden dene.';

  @override
  String get preview_open => 'Önizlemeyi aç';

  @override
  String get preview_opening => 'Önizleme açılıyor';

  @override
  String get update_title => 'Uygulamayı güncelle';

  @override
  String get update_body => 'Bu sürüm artık desteklenmiyor. Okumaya devam etmek için güncelle.';

  @override
  String get update_action => 'Güncelle';

  @override
  String get update_page => 'guncelle';

  @override
  String get progress_title => 'İlerleme';

  @override
  String get progress_today => 'Bugün';

  @override
  String progress_minutes(int goal) {
    String _temp0 = intl.Intl.pluralLogic(goal, locale: localeName, other: 'dakika');
    return '$_temp0';
  }

  @override
  String get progress_streak => 'Seri';

  @override
  String progress_days(int days) {
    String _temp0 = intl.Intl.pluralLogic(days, locale: localeName, other: 'gün');
    return '$_temp0';
  }

  @override
  String progress_week(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Son yedi günün $days gününde hedef tamam',
      zero: 'Son yedi günde tamamlanan hedef yok',
    );
    return '$_temp0';
  }

  @override
  String progress_stories(int read, int all) {
    return '$read / $all hikâye';
  }

  @override
  String progress_words(int words, int learned) {
    String _temp0 = intl.Intl.pluralLogic(
      learned,
      locale: localeName,
      other: '$words kelimeye baktın, $learned tanesini öğrendin.',
      zero: '$words kelimeye baktın.',
    );
    return '$_temp0';
  }

  @override
  String get progress_failed_title => 'İlerlemen açılamadı';
}
