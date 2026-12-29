/// Interface texts of the trial app. The real app keeps them in l10n files.
library;

import 'package:design_system/design_system.dart';
import 'package:reader/reader.dart';

const appName = 'Litline';
const firstTimeHint = 'Dinlemek için oynat, anlamı için kelimeye dokun.';
const loadFailed = 'Hikâye açılamadı.';

const settingSize = 'Yazı boyutu';
const settingVoice = 'Ses';
const settingSpeed = 'Hız';
const settingPause = 'Cümle arası';
const settingTheme = 'Tema';
const settingMarker = 'Kalem';
// Only for trying values on a phone; not part of the real app.
const settingLead = 'Vurgu sesten önde (deneme)';

const voiceFemale = 'Kadın';
const voiceMale = 'Erkek';
const speedSlow = 'Yavaş';
const speedCalm = 'Sakin';
const speedNormal = 'Normal';
const pauseNone = 'Yok';
const pauseOne = '1 sn';
const pauseTwo = '2 sn';
const pauseTap = 'Dokununca';
const themeWhite = 'Beyaz';
const themeStraw = 'Saman';
const themeNight = 'Gece';

const markerNames = {
  MarkerColor.yellow: 'Sarı',
  MarkerColor.green: 'Yeşil',
  MarkerColor.pink: 'Pembe',
  MarkerColor.orange: 'Turuncu',
  MarkerColor.blue: 'Mavi',
};

const _posNames = {
  'ADJ': 'sıfat',
  'ADP': 'edat',
  'ADV': 'zarf',
  'AUX': 'yardımcı fiil',
  'CCONJ': 'bağlaç',
  'DET': 'belirleyici',
  'INTJ': 'ünlem',
  'NOUN': 'isim',
  'NUM': 'sayı',
  'PART': 'ek sözcük',
  'PRON': 'zamir',
  'PROPN': 'özel ad',
  'SCONJ': 'bağlaç',
  'VERB': 'fiil',
};

String dictionaryLine(String lemma, String pos) {
  final name = _posNames[pos];
  return name == null ? lemma : '$lemma, $name';
}

String sentencesDone(int done, int total) => '$done / $total cümle';

const readerStrings = ReaderStrings(
  close: 'Kapat',
  controls: ReaderControlLabels(
    previous: 'Önceki cümle',
    play: 'Oynat',
    pause: 'Duraklat',
    next: 'Sonraki cümle',
    settings: 'Okuma ayarları',
  ),
  translationShown: 'Çeviri açık',
  translationOnTap: 'Dokununca',
  translationHidden: 'Çeviri kapalı',
  speakWord: 'Kelimeyi dinle',
  backToReading: 'Okunan yere dön',
  listenSentence: 'Cümleyi dinle',
  listenSlowly: 'Yavaş dinle',
  audioErrorTitle: 'Ses açılamadı',
  audioErrorBody: 'Hikâyeyi yeniden indirmeyi dene.',
  audioRetry: 'Yeniden indir',
  progress: sentencesDone,
  dictionaryLine: dictionaryLine,
);
