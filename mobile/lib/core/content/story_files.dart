import 'package:api_client/api_client.dart';
import 'package:litline/core/database/tables.dart';

/// A file that a story needs. The text belongs to no voice: there [voice] is empty.
typedef NeededFile = ({DownloadKind kind, String voice, FileRef file});

extension FilesOfAStory on StoryFiles {
  /// Which of its voices a story is read with: [wanted], else [standard], the default one of the course, else the
  /// first it has. A story that is being corrected may lack one.
  String voiceFor({String? wanted, String? standard}) =>
      [wanted, standard].firstWhere(narrations.containsKey, orElse: () => narrations.keys.first)!;

  /// What has to be on the phone to read the story with [voice].
  List<NeededFile> neededFor(String voice) {
    final narration = narrations[voice]!;
    return [
      // The generator calls it so, because `base` is a word of Dart.
      (kind: DownloadKind.base, voice: '', file: base2),
      (kind: DownloadKind.support, voice: '', file: support),
      (kind: DownloadKind.audio, voice: voice, file: narration.audio),
      (kind: DownloadKind.timings, voice: voice, file: narration.timings),
      (kind: DownloadKind.wordsAudio, voice: voice, file: narration.wordsAudio),
      (kind: DownloadKind.words, voice: voice, file: narration.words),
    ];
  }
}

extension StandardVoice on CatalogManifest {
  String? get standardVoice => voices.where((voice) => voice.isDefault).firstOrNull?.code;
}
