import 'package:api_client/api_client.dart';
import 'package:litline/core/content/default_voice.dart';

/// The published catalog and the files of its first stories travel inside the app: whoever opens it for the
/// first time can read, even without a network. `make seed` puts them there, byte for byte.
const seedFolder = 'assets/seed';

/// How many stories. The others are in the catalog and are fetched when they are opened.
const seedStories = 3;

const seedPointer = 'current.json';

/// The name of a published file in [seedFolder]. All of them lie side by side: Flutter does not take the folders
/// below an asset folder along. The names stay different, for they carry the hash of the file.
String seedName(FileRef file) => file.path.split('/').last;

/// The catalog itself and what its first stories need. Other voices are fetched when the reader chooses one.
List<FileRef> seedFiles(FileRef manifest, CatalogManifest catalog) => [
  manifest,
  for (final story in catalog.stories.take(seedStories)) ...[
    story.files.base2,
    story.files.support,
    ..._filesOf(catalog.defaultNarration(story)),
  ],
];

List<FileRef> _filesOf(NarrationFiles narration) => [
  narration.audio,
  narration.timings,
  narration.wordsAudio,
  narration.words,
];
