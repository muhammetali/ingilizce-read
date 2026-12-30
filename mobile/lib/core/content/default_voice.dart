import 'package:api_client/api_client.dart';

extension DefaultVoice on CatalogManifest {
  /// How a story sounds as long as the reader has not chosen a voice.
  /// A story that is being corrected may not have the default voice yet.
  NarrationFiles defaultNarration(CatalogStory story) {
    final voice = voices.firstWhere((voice) => voice.isDefault, orElse: () => voices.first);
    return story.files.narrations[voice.code] ?? story.files.narrations.values.first;
  }
}
