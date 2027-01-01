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

  /// Which step of how many of the welcome this is, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'{steps} adımdan {step}.'**
  String onboarding_step(int step, int steps);

  /// Arrow to the page before
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get back;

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

  /// A daily goal
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dakika'**
  String minutes(int minutes);

  /// Button of the third step
  ///
  /// In tr, this message translates to:
  /// **'Okumaya başla'**
  String get onboarding_goal_action;

  /// Said to a screen reader while the first story is got ready, after the last button of the welcome was pressed
  ///
  /// In tr, this message translates to:
  /// **'Hazırlanıyor'**
  String get onboarding_goal_busy;

  /// Shown when the phone could not write down what the reader chose
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi. Yeniden dene.'**
  String get save_failed;

  /// Tab and title of the list of stories
  ///
  /// In tr, this message translates to:
  /// **'Kütüphane'**
  String get library_title;

  /// Title of the sheet with the levels
  ///
  /// In tr, this message translates to:
  /// **'Seviye'**
  String get level_title;

  /// Button with the level, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Seviye {code}, değiştir'**
  String library_level(String code);

  /// How much of the daily goal is reached
  ///
  /// In tr, this message translates to:
  /// **'Bugün {done} / {goal} dakika'**
  String daily_goal_today(int done, int goal);

  /// The same, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü hedef {goal} dakika, {done} dakikası tamam'**
  String daily_goal_label(int done, int goal);

  /// The daily goal is reached
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü hedef tamam'**
  String get daily_goal_done;

  /// Above the story that was left half way
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get library_continue;

  /// Above the first story that has not been read
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki'**
  String get library_next;

  /// A story that has been read, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Bitti'**
  String get library_story_read;

  /// How many sentences of a story are read
  ///
  /// In tr, this message translates to:
  /// **'{done} / {total}'**
  String library_story_position(int done, int total);

  /// How much of a story is read, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'{total} cümleden {done} tanesi okundu'**
  String story_position_label(int done, int total);

  /// A story on its way to the phone, said to a screen reader; a tap on its row stops it
  ///
  /// In tr, this message translates to:
  /// **'İndiriliyor. Durdurmak için dokun.'**
  String get library_story_downloading;

  /// A story that is not on the phone, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'İndirilmemiş'**
  String get library_story_not_downloaded;

  /// A story that is not on the phone while there is no connection, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Okumak için internet gerekir'**
  String get library_story_unavailable;

  /// What a long press on a story opens, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Seçenekler'**
  String get library_story_options;

  /// Shortly shown when a story could not be fetched
  ///
  /// In tr, this message translates to:
  /// **'Hikâye indirilemedi. Yeniden dene.'**
  String get story_failed;

  /// Shortly shown when there is no connection to fetch a story
  ///
  /// In tr, this message translates to:
  /// **'Bu hikâyeyi okumak için internete bağlan.'**
  String get story_failed_offline;

  /// Shortly shown when the phone could not keep a story
  ///
  /// In tr, this message translates to:
  /// **'Hikâye indirilemedi. Telefonda yer aç.'**
  String get story_failed_full;

  /// In the sheet of a story that was left half way
  ///
  /// In tr, this message translates to:
  /// **'Baştan başla'**
  String get library_story_restart;

  /// In the sheet of a story
  ///
  /// In tr, this message translates to:
  /// **'Kelimeleri gör'**
  String get library_story_words;

  /// In the sheet of a story that is on the phone
  ///
  /// In tr, this message translates to:
  /// **'İndirileni sil'**
  String get library_story_remove;

  /// Shortly shown when a story was removed from the phone
  ///
  /// In tr, this message translates to:
  /// **'İndirilen silindi.'**
  String get library_story_removed;

  /// Shortly shown when a story could not be removed from the phone
  ///
  /// In tr, this message translates to:
  /// **'Hikâye silinemedi. Yeniden dene.'**
  String get library_story_remove_failed;

  /// Above the new words of a story
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelimeler'**
  String get library_words_title;

  /// Said to a screen reader while the words of a story are fetched
  ///
  /// In tr, this message translates to:
  /// **'Kelimeler yükleniyor'**
  String get library_words_loading;

  /// The words of a story could not be fetched
  ///
  /// In tr, this message translates to:
  /// **'Kelimeler yüklenemedi'**
  String get library_words_failed_title;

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

  /// Above every advertisement.
  ///
  /// In tr, this message translates to:
  /// **'Reklam'**
  String get ad_label;

  /// Row of the settings, only where the reader had to be asked about ads
  ///
  /// In tr, this message translates to:
  /// **'Reklam tercihleri'**
  String get ad_choices;

  /// Row of the settings that opens the page in the browser
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik politikası'**
  String get privacy_policy;

  /// The name of that page on our site, in this language; site/ has a file of the same name
  ///
  /// In tr, this message translates to:
  /// **'gizlilik'**
  String get privacy_policy_page;

  /// Shortly shown when the phone has not opened a page in its browser
  ///
  /// In tr, this message translates to:
  /// **'Sayfa açılamadı. Tarayıcında aç: {address}'**
  String page_failed(String address);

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

  /// There is no catalog on the phone, because it has no room for one
  ///
  /// In tr, this message translates to:
  /// **'Telefonda yer açıp yeniden dene.'**
  String get catalog_failed_full;

  /// Button that tries again what has failed
  ///
  /// In tr, this message translates to:
  /// **'Yeniden dene'**
  String get try_again;

  /// The database of the phone could not be read
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı kapatıp yeniden aç.'**
  String get catalog_unreadable_body;

  /// Button that leaves a page which fills the screen
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get close;

  /// Said to a screen reader while a story is on its way
  ///
  /// In tr, this message translates to:
  /// **'Hikâye açılıyor'**
  String get story_opening;

  /// The story could not be opened at all
  ///
  /// In tr, this message translates to:
  /// **'Hikâye açılamadı'**
  String get story_not_opened_title;

  /// Shown above the play button to somebody who opens a story for the first time
  ///
  /// In tr, this message translates to:
  /// **'Dinlemek için oynat; anlamı için kelimeye dokun, cümleye basılı tut.'**
  String get reader_hint;

  /// Shown above the controls while the story waits for a tap between two sentences
  ///
  /// In tr, this message translates to:
  /// **'Sonraki cümle için boş bir yere dokun.'**
  String get reader_tap_to_read_on;

  /// Button of the reader
  ///
  /// In tr, this message translates to:
  /// **'Önceki cümle'**
  String get reader_previous;

  /// Button of the reader
  ///
  /// In tr, this message translates to:
  /// **'Oynat'**
  String get reader_play;

  /// Button of the reader
  ///
  /// In tr, this message translates to:
  /// **'Duraklat'**
  String get reader_pause;

  /// Button of the reader
  ///
  /// In tr, this message translates to:
  /// **'Sonraki cümle'**
  String get reader_next;

  /// State of the translation button: under every sentence
  ///
  /// In tr, this message translates to:
  /// **'Çeviri açık'**
  String get reader_translation_shown;

  /// State of the translation button: under a sentence that is tapped. Each word has to fit under the button of the smallest phone
  ///
  /// In tr, this message translates to:
  /// **'Çeviri dokunuşla'**
  String get reader_translation_on_tap;

  /// State of the translation button: nowhere
  ///
  /// In tr, this message translates to:
  /// **'Çeviri kapalı'**
  String get reader_translation_hidden;

  /// Button that scrolls back to the sentence that is read
  ///
  /// In tr, this message translates to:
  /// **'Okunan yere dön'**
  String get reader_back_to_reading;

  /// Under the title of the story that has just been finished
  ///
  /// In tr, this message translates to:
  /// **'Bitti.'**
  String get story_end_finished;

  /// How long the story was read and how many words were looked up
  ///
  /// In tr, this message translates to:
  /// **'{minutes, plural, =0{Bir dakikadan az okudun} other{{minutes} dakika okudun}}{words, plural, =0{.} other{, {words} kelimeye baktın.}}'**
  String story_end_summary(int minutes, int words);

  /// Above the words that were looked up in the story
  ///
  /// In tr, this message translates to:
  /// **'Baktığın kelimeler'**
  String get story_end_words;

  /// Goes on to the questions about the story
  ///
  /// In tr, this message translates to:
  /// **'Teste geç'**
  String get story_end_quiz;

  /// Begins the second round of the story, without the translations
  ///
  /// In tr, this message translates to:
  /// **'Çevirisiz tekrar oku'**
  String get story_end_reread;

  /// Under the word that says the story is finished, when the end of the story could not be written down, on a full phone for example
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeyi bitirdiğin kaydedilemedi.'**
  String get story_end_not_kept;

  /// Said by a screen reader while the end of the story is written down once more
  ///
  /// In tr, this message translates to:
  /// **'Kaydediliyor'**
  String get story_end_keeping;

  /// Leaves for the list of the stories
  ///
  /// In tr, this message translates to:
  /// **'Kütüphaneye dön'**
  String get back_to_library;

  /// What a long press on a sentence does, said by a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Cümleyi aç'**
  String get reader_open_sentence;

  /// What a tap on a sentence does while translations wait for a tap, said by a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Çeviriyi göster'**
  String get reader_show_translation;

  /// What a tap on a sentence does when its translation is open, said by a screen reader
  ///
  /// In tr, this message translates to:
  /// **'Çeviriyi gizle'**
  String get reader_hide_translation;

  /// Button beside the meaning of a word
  ///
  /// In tr, this message translates to:
  /// **'Kelimeyi dinle'**
  String get reader_speak_word;

  /// Stops a sentence that is being heard
  ///
  /// In tr, this message translates to:
  /// **'Durdur'**
  String get listen_stop;

  /// Plays one sentence
  ///
  /// In tr, this message translates to:
  /// **'Cümleyi dinle'**
  String get listen_sentence;

  /// Plays one sentence slowly
  ///
  /// In tr, this message translates to:
  /// **'Yavaş dinle'**
  String get reader_listen_slowly;

  /// The story can be read but not heard
  ///
  /// In tr, this message translates to:
  /// **'Ses açılamadı'**
  String get reader_audio_failed_title;

  /// The story can be read but not heard
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeyi yeniden indirmeyi dene.'**
  String get reader_audio_failed_body;

  /// Button that fetches the story once more
  ///
  /// In tr, this message translates to:
  /// **'Yeniden indir'**
  String get reader_audio_failed_action;

  /// Said by a screen reader while the story is fetched once more
  ///
  /// In tr, this message translates to:
  /// **'Yeniden indiriliyor'**
  String get reader_audio_fetching;

  /// The phone does not let the story be heard now, as during a call
  ///
  /// In tr, this message translates to:
  /// **'Ses şu an çalınamıyor'**
  String get reader_sound_refused_title;

  /// The phone does not let the story be heard now, as during a call
  ///
  /// In tr, this message translates to:
  /// **'Telefondaki arama ya da başka bir ses bitince yeniden dene.'**
  String get reader_sound_refused_body;

  /// In the bubble of a word, when the recording of the word could not be played
  ///
  /// In tr, this message translates to:
  /// **'Kelimenin sesi çalınamadı.'**
  String get reader_word_silent;

  /// The dictionary form of a word and its kind, such as: get, fiil
  ///
  /// In tr, this message translates to:
  /// **'{lemma}, {pos}'**
  String word_dictionary_line(String lemma, String pos);

  /// The kind of a word by its code in the published files; empty for one that this app does not know
  ///
  /// In tr, this message translates to:
  /// **'{pos, select, ADJ{sıfat} ADP{edat} ADV{zarf} AUX{yardımcı fiil} CCONJ{bağlaç} DET{belirleyici} INTJ{ünlem} NOUN{isim} NUM{sayı} PART{yardımcı kelime} PRON{zamir} PROPN{özel ad} SCONJ{bağlaç} VERB{fiil} other{}}'**
  String word_pos(String pos);

  /// Button that opens the settings of reading, and their title
  ///
  /// In tr, this message translates to:
  /// **'Okuma ayarları'**
  String get reading_settings;

  /// Setting
  ///
  /// In tr, this message translates to:
  /// **'Yazı boyutu'**
  String get reading_size;

  /// The letter at both ends of the slider for the text size, drawn small and large
  ///
  /// In tr, this message translates to:
  /// **'A'**
  String get reading_size_letter;

  /// The chosen size, said to a screen reader
  ///
  /// In tr, this message translates to:
  /// **'{step} / {steps}'**
  String reading_size_value(int step, int steps);

  /// Setting
  ///
  /// In tr, this message translates to:
  /// **'Ses'**
  String get reading_voice;

  /// A voice
  ///
  /// In tr, this message translates to:
  /// **'Kadın'**
  String get reading_voice_female;

  /// A voice
  ///
  /// In tr, this message translates to:
  /// **'Erkek'**
  String get reading_voice_male;

  /// Under the voices while the chosen one is on its way
  ///
  /// In tr, this message translates to:
  /// **'Bu ses indiriliyor.'**
  String get reading_voice_loading;

  /// Under the voices when the chosen one could not be fetched without a connection
  ///
  /// In tr, this message translates to:
  /// **'Bu ses internet gelince inecek.'**
  String get reading_voice_offline;

  /// Under the voices when the chosen one could not be fetched for another reason
  ///
  /// In tr, this message translates to:
  /// **'Bu ses indirilemedi. Hikâyeyi kapatıp yeniden aç.'**
  String get reading_voice_failed;

  /// Setting
  ///
  /// In tr, this message translates to:
  /// **'Hız'**
  String get reading_speed;

  /// A speed
  ///
  /// In tr, this message translates to:
  /// **'Yavaş'**
  String get reading_speed_slow;

  /// A speed
  ///
  /// In tr, this message translates to:
  /// **'Sakin'**
  String get reading_speed_calm;

  /// A speed
  ///
  /// In tr, this message translates to:
  /// **'Normal'**
  String get reading_speed_normal;

  /// Setting: how long the voice waits after a sentence
  ///
  /// In tr, this message translates to:
  /// **'Cümle arası'**
  String get reading_pause;

  /// A pause between sentences
  ///
  /// In tr, this message translates to:
  /// **'Yok'**
  String get reading_pause_none;

  /// A pause between sentences
  ///
  /// In tr, this message translates to:
  /// **'1 sn'**
  String get reading_pause_one;

  /// A pause between sentences
  ///
  /// In tr, this message translates to:
  /// **'2 sn'**
  String get reading_pause_two;

  /// A pause between sentences that ends with a touch
  ///
  /// In tr, this message translates to:
  /// **'Dokununca'**
  String get reading_pause_tap;

  /// Setting: the paper
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get reading_theme;

  /// A paper
  ///
  /// In tr, this message translates to:
  /// **'Beyaz'**
  String get reading_theme_white;

  /// A paper
  ///
  /// In tr, this message translates to:
  /// **'Saman'**
  String get reading_theme_straw;

  /// A paper
  ///
  /// In tr, this message translates to:
  /// **'Gece'**
  String get reading_theme_night;

  /// Setting: the colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Kalem'**
  String get reading_marker;

  /// A colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Sarı'**
  String get reading_marker_yellow;

  /// A colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Yeşil'**
  String get reading_marker_green;

  /// A colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Pembe'**
  String get reading_marker_pink;

  /// A colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Turuncu'**
  String get reading_marker_orange;

  /// A colour of the marker
  ///
  /// In tr, this message translates to:
  /// **'Mavi'**
  String get reading_marker_blue;

  /// How far the quiz is, said to a screen reader; the dot makes the number an ordinal
  ///
  /// In tr, this message translates to:
  /// **'{total} sorudan {number}.'**
  String quiz_progress(int number, int total);

  /// The number of the question or word, or of the right answers, out of all
  ///
  /// In tr, this message translates to:
  /// **'{number} / {total}'**
  String position(int number, int total);

  /// Above a sentence with a marked word
  ///
  /// In tr, this message translates to:
  /// **'Bu cümlede işaretli kelimenin anlamı ne?'**
  String get quiz_word_question;

  /// Said to a screen reader after a sentence with a marked word
  ///
  /// In tr, this message translates to:
  /// **'İşaretli kelime: {word}'**
  String marked_word(String word);

  /// Above the button that plays a sentence
  ///
  /// In tr, this message translates to:
  /// **'Hangi cümleyi duydun?'**
  String get quiz_listening_question;

  /// Said to a screen reader for the right answer
  ///
  /// In tr, this message translates to:
  /// **'Doğru'**
  String get answer_right;

  /// Said to a screen reader for a wrong answer
  ///
  /// In tr, this message translates to:
  /// **'Yanlış'**
  String get answer_wrong;

  /// Button to what comes next: the next step of the welcome, the next question, the next word
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get go_on;

  /// Asked when somebody closes a quiz that is not finished
  ///
  /// In tr, this message translates to:
  /// **'Testten çıkılsın mı?'**
  String get quiz_leave_title;

  /// Asked when somebody closes a quiz that is not finished
  ///
  /// In tr, this message translates to:
  /// **'Yanıtların kaydedilmez.'**
  String get quiz_leave_body;

  /// Button that leaves the quiz
  ///
  /// In tr, this message translates to:
  /// **'Çık'**
  String get quiz_leave;

  /// Button that goes on with the quiz
  ///
  /// In tr, this message translates to:
  /// **'Teste dön'**
  String get quiz_stay;

  /// The result when nothing was wrong
  ///
  /// In tr, this message translates to:
  /// **'Hepsi doğru.'**
  String get quiz_result_all;

  /// Shortly shown when the sentence of a listening question cannot be heard now
  ///
  /// In tr, this message translates to:
  /// **'Ses şu an çalınamıyor. Birazdan yeniden dinle.'**
  String get quiz_audio_failed;

  /// Under the number of right answers, such as: 4 / 5
  ///
  /// In tr, this message translates to:
  /// **'doğru'**
  String get quiz_result_right;

  /// Under the result of a quiz whose answers the phone could not write down; a button below tries again
  ///
  /// In tr, this message translates to:
  /// **'Yanıtların kaydedilmedi.'**
  String get quiz_result_unwritten;

  /// Above the questions that were answered wrong
  ///
  /// In tr, this message translates to:
  /// **'Yanlış yaptığın'**
  String get quiz_result_missed;

  /// Above the words that the story has brought into the review
  ///
  /// In tr, this message translates to:
  /// **'Tekrar listene eklendi'**
  String get quiz_result_words;

  /// Advice after a quiz: a harder level
  ///
  /// In tr, this message translates to:
  /// **'Bu seviye sana kolay geliyor olabilir. {code} seviyesini denemek ister misin?'**
  String level_too_easy(String code);

  /// Advice after a quiz: an easier level
  ///
  /// In tr, this message translates to:
  /// **'Bu seviye biraz zor olabilir. {code} seviyesine dönmek ister misin?'**
  String level_too_hard(String code);

  /// Button below the advice
  ///
  /// In tr, this message translates to:
  /// **'{code} seviyesine geç'**
  String level_take(String code);

  /// Button below the advice: no change
  ///
  /// In tr, this message translates to:
  /// **'Burada kal'**
  String get level_keep;

  /// Short message after the level was changed
  ///
  /// In tr, this message translates to:
  /// **'Seviyen artık {code}.'**
  String level_taken(String code);

  /// Button that opens the story after this one
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki hikâye'**
  String get next_story;

  /// Tab and title of the word review
  ///
  /// In tr, this message translates to:
  /// **'Tekrar'**
  String get review_title;

  /// No word has come into the review yet
  ///
  /// In tr, this message translates to:
  /// **'Henüz kelimen yok'**
  String get review_empty_title;

  /// No word has come into the review yet
  ///
  /// In tr, this message translates to:
  /// **'Okurken bir kelimeye dokunduğunda buraya eklenir.'**
  String get review_empty_body;

  /// Button of the empty review
  ///
  /// In tr, this message translates to:
  /// **'Kütüphaneye git'**
  String get review_to_library;

  /// The database of the phone could not be read
  ///
  /// In tr, this message translates to:
  /// **'Kelimelerin açılamadı'**
  String get review_failed_title;

  /// Above the number of words in each group
  ///
  /// In tr, this message translates to:
  /// **'Kelimelerin'**
  String get review_words;

  /// Below the large number of words that are asked today
  ///
  /// In tr, this message translates to:
  /// **'kelime bugün seni bekliyor'**
  String get review_waiting;

  /// Button that begins the review of today
  ///
  /// In tr, this message translates to:
  /// **'Tekrara başla'**
  String get review_start;

  /// No word is left to be asked today
  ///
  /// In tr, this message translates to:
  /// **'Bugünlük bu kadar.'**
  String get review_done;

  /// How many words are asked tomorrow
  ///
  /// In tr, this message translates to:
  /// **'Yarın {count} kelime seni bekliyor.'**
  String review_tomorrow(int count);

  /// Which word is asked, for a screen reader
  ///
  /// In tr, this message translates to:
  /// **'{total} kelimeden {number}.'**
  String review_progress(int number, int total);

  /// Shortly shown when the sentence of a word cannot be heard; the word can still be answered
  ///
  /// In tr, this message translates to:
  /// **'Ses açılamadı. Cümleyi okuyup yanıtla.'**
  String get review_audio_failed;

  /// Button of a word without options to choose from
  ///
  /// In tr, this message translates to:
  /// **'Anlamı göster'**
  String get review_reveal;

  /// The reader says that they knew the word
  ///
  /// In tr, this message translates to:
  /// **'Bildim'**
  String get review_knew;

  /// The reader says that they did not know the word
  ///
  /// In tr, this message translates to:
  /// **'Bilemedim'**
  String get review_did_not_know;

  /// All words of today have been asked
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime tekrar ettin.'**
  String review_end(int count);

  /// At the end of the review, when every answer was right
  ///
  /// In tr, this message translates to:
  /// **'Hepsini bildin.'**
  String get review_end_all;

  /// At the end of the review, how many answers were right
  ///
  /// In tr, this message translates to:
  /// **'{known} tanesini bildin.'**
  String review_end_known(int known);

  /// Above the words that were not known in the review
  ///
  /// In tr, this message translates to:
  /// **'Yarın yeniden sorulacaklar'**
  String get review_end_missed;

  /// Button that leaves the review
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get review_finish;

  /// How well words are known
  ///
  /// In tr, this message translates to:
  /// **'{group, select, fresh{Yeni} learning{Öğreniliyor} firm{Sağlam} learned{Öğrenildi} other{}}'**
  String review_group(String group);

  /// Setting: how many minutes a day
  ///
  /// In tr, this message translates to:
  /// **'Günlük hedef'**
  String get daily_goal;

  /// Setting: a notification once a day. Also its name in the settings of the phone
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma'**
  String get reminder_title;

  /// What the daily reminder does. Not at the very time: Android may take up to an hour longer
  ///
  /// In tr, this message translates to:
  /// **'Her gün, seçtiğin saatten sonra bir kez haber verir. O gün hedefini tuttuysan vermez.'**
  String get reminder_about;

  /// There is no daily reminder
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get reminder_off;

  /// There is a daily reminder
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get reminder_on;

  /// Above the full hours at which the reminder can come
  ///
  /// In tr, this message translates to:
  /// **'Saat'**
  String get reminder_time;

  /// The reader wants the reminder, but the phone does not let the app show it
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni kapalı. Telefon ayarlarından açabilirsin.'**
  String get reminder_blocked;

  /// The daily reminder itself. Calm, and always the same
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü hikâyen hazır.'**
  String get reminder_text;

  /// Title of the settings and of the button that opens them
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settings_title;

  /// Setting
  ///
  /// In tr, this message translates to:
  /// **'Seviye'**
  String get settings_level;

  /// Setting: the stories on the phone
  ///
  /// In tr, this message translates to:
  /// **'İndirilenler'**
  String get downloads_title;

  /// The room that the stories take
  ///
  /// In tr, this message translates to:
  /// **'{megabytes} MB'**
  String downloads_size(int megabytes);

  /// How many stories are on the phone and what they take, such as: 12 hikâye, 38 MB
  ///
  /// In tr, this message translates to:
  /// **'{stories} hikâye, {size}'**
  String downloads_summary(int stories, String size);

  /// There is no story on the phone
  ///
  /// In tr, this message translates to:
  /// **'İndirilmiş hikâye yok.'**
  String get downloads_none;

  /// In the sheet of the stories on the phone, when the database of the phone could not be read
  ///
  /// In tr, this message translates to:
  /// **'İndirilenler okunamadı. Uygulamayı kapatıp yeniden aç.'**
  String get downloads_unreadable;

  /// Throws the stories on the phone away
  ///
  /// In tr, this message translates to:
  /// **'Hepsini sil'**
  String get downloads_remove;

  /// Asked before the stories on the phone are thrown away
  ///
  /// In tr, this message translates to:
  /// **'İndirilen hikâyeler silinsin mi?'**
  String get downloads_remove_title;

  /// Asked before the stories on the phone are thrown away
  ///
  /// In tr, this message translates to:
  /// **'İlerlemen silinmez.'**
  String get downloads_remove_body;

  /// Button that throws the stories on the phone away
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get downloads_remove_agree;

  /// The stories on the phone could not be thrown away
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeler silinemedi. Yeniden dene.'**
  String get downloads_remove_failed;

  /// Button that leaves everything as it is
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// Title of the page about the app and of the setting that opens it
  ///
  /// In tr, this message translates to:
  /// **'Hakkında'**
  String get about_title;

  /// The version of the app
  ///
  /// In tr, this message translates to:
  /// **'Sürüm {name} ({build})'**
  String about_version(String name, int build);

  /// How the stories are made
  ///
  /// In tr, this message translates to:
  /// **'Hikâyeler yapay zekâ yardımıyla yazılır ve seslendirilir, insan tarafından denetlenir.'**
  String get about_stories;

  /// Opens the licences of the software in the app
  ///
  /// In tr, this message translates to:
  /// **'Açık kaynak lisansları'**
  String get about_licenses;

  /// Read by a screen reader while the licences are read
  ///
  /// In tr, this message translates to:
  /// **'Lisanslar açılıyor'**
  String get licenses_loading;

  /// The licences in the app could not be read
  ///
  /// In tr, this message translates to:
  /// **'Lisanslar açılamadı'**
  String get licenses_failed_title;

  /// Above the works of others that the content uses
  ///
  /// In tr, this message translates to:
  /// **'İçerik ve atıflar'**
  String get about_credits;

  /// Whose typefaces are used
  ///
  /// In tr, this message translates to:
  /// **'Yazı tipleri: Literata ve Figtree, SIL Open Font License 1.1.'**
  String get about_credits_fonts;

  /// What the voices are made with
  ///
  /// In tr, this message translates to:
  /// **'Sesler: Kokoro-82M modeli, Apache License 2.0.'**
  String get about_credits_voices;

  /// Whose word list says at which level a word is known; its makers ask for the version and the address
  ///
  /// In tr, this message translates to:
  /// **'Kelime seviyeleri: The CEFR-J Wordlist Version 1.6. Derleyen: Yukio Tono, Tokyo University of Foreign Studies. 31.12.2026’da alındığı yer: https://www.cefr-j.org/download.html'**
  String get about_credits_words;

  /// Below the word list; its makers ask for this sentence
  ///
  /// In tr, this message translates to:
  /// **'CEFR-J projesi bu uygulamayı resmî olarak onaylamaz, denetlemez ve önermez.'**
  String get about_credits_words_note;

  /// The mode in which the staff see stories that are not published
  ///
  /// In tr, this message translates to:
  /// **'Önizleme kipi'**
  String get preview_title;

  /// What the preview mode is for
  ///
  /// In tr, this message translates to:
  /// **'Yayınlanmamış hikâyeleri açar. Jetonu yönetim panelinden alırsın.'**
  String get preview_body;

  /// Field for the token of the staff
  ///
  /// In tr, this message translates to:
  /// **'Jeton'**
  String get preview_token;

  /// The server does not know the token
  ///
  /// In tr, this message translates to:
  /// **'Jeton geçersiz. Yönetim panelinden yenisini al.'**
  String get preview_token_wrong;

  /// No connection when the preview was to be opened
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını denetleyip yeniden dene.'**
  String get preview_offline;

  /// The preview could not be opened for another reason
  ///
  /// In tr, this message translates to:
  /// **'Önizleme açılamadı. Biraz sonra yeniden dene.'**
  String get preview_failed;

  /// Button that opens the preview mode
  ///
  /// In tr, this message translates to:
  /// **'Önizlemeyi aç'**
  String get preview_open;

  /// Said while the preview mode is being opened
  ///
  /// In tr, this message translates to:
  /// **'Önizleme açılıyor'**
  String get preview_opening;

  /// This version of the app does not work any more
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı güncelle'**
  String get update_title;

  /// This version of the app does not work any more
  ///
  /// In tr, this message translates to:
  /// **'Bu sürüm artık desteklenmiyor. Okumaya devam etmek için güncelle.'**
  String get update_body;

  /// Button of a version that does not work any more: opens the page of our site that leads to the shops
  ///
  /// In tr, this message translates to:
  /// **'Güncelle'**
  String get update_action;

  /// The name of that page on our site, in this language; site/ has a file of the same name
  ///
  /// In tr, this message translates to:
  /// **'guncelle'**
  String get update_page;

  /// Tab and title of the reader's progress
  ///
  /// In tr, this message translates to:
  /// **'İlerleme'**
  String get progress_title;

  /// Title above the minutes of today
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get progress_today;

  /// Stands after how much of the daily goal is reached, such as 6 / 10
  ///
  /// In tr, this message translates to:
  /// **'{goal, plural, other{dakika}}'**
  String progress_minutes(int goal);

  /// Title above the number of days in a row on which the goal was reached
  ///
  /// In tr, this message translates to:
  /// **'Seri'**
  String get progress_streak;

  /// Stands after a number of days in a row
  ///
  /// In tr, this message translates to:
  /// **'{days, plural, other{gün}}'**
  String progress_days(int days);

  /// Said to a screen reader for the marks of the last seven days
  ///
  /// In tr, this message translates to:
  /// **'{days, plural, =0{Son yedi günde tamamlanan hedef yok} other{Son yedi günün {days} gününde hedef tamam}}'**
  String progress_week(int days);

  /// How many stories of the level are read
  ///
  /// In tr, this message translates to:
  /// **'{read} / {all} hikâye'**
  String progress_stories(int read, int all);

  /// How many words were looked up, and how many of them are learned by now
  ///
  /// In tr, this message translates to:
  /// **'{learned, plural, =0{{words} kelimeye baktın.} other{{words} kelimeye baktın, {learned} tanesini öğrendin.}}'**
  String progress_words(int words, int learned);

  /// The progress on this phone cannot be read
  ///
  /// In tr, this message translates to:
  /// **'İlerlemen açılamadı'**
  String get progress_failed_title;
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
