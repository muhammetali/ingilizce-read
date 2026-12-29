/// Where the narration of a story lives.
sealed class AudioLocation {
  const AudioLocation(this.path);
  final String path;
}

class AssetAudio extends AudioLocation {
  const AssetAudio(super.path);
}

class FileAudio extends AudioLocation {
  const FileAudio(super.path);
}

/// The only clock of the reader: what the audio player says.
abstract interface class AudioEngine {
  Future<void> load(AudioLocation location);

  Duration get position;

  /// Returns once playback has been asked to start, not when it ends.
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);

  /// Playback speed; the pitch is kept.
  Future<void> setSpeed(double speed);

  /// Fires when the audio reaches its end.
  Stream<void> get completed;

  /// Fires when playback must stop: a call, another app, headphones removed.
  Stream<void> get interrupted;

  Future<void> dispose();
}
