import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader/reader.dart';

/// Makes the player of a narration.
final audioEngineProvider = Provider<AudioEngine Function()>((ref) => JustAudioEngine.new);

/// Makes the player of the recordings of single words.
final clipPlayerProvider = Provider<ClipPlayer Function()>((ref) => JustAudioClipPlayer.new);
