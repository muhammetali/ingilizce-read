import 'package:api_client/api_client.dart';
import 'package:litline/core/content/story_files.dart';

/// The published catalog and the files of its first stories travel inside the app: whoever opens it for the
/// first time can read, even without a network. `make seed` puts them there, byte for byte.
const seedFolder = 'assets/seed';

/// How many stories. The others are in the catalog and are fetched when they are opened.
const seedStories = 3;

const seedPointer = 'current.json';

/// The name of a published file inside the app and in the folder of the app on the phone. The files lie side by
/// side; their names stay different, for they carry the hash of the file.
String fileName(FileRef file) => file.path.split('/').last;

/// The first stories with what they need. Other voices are fetched when the reader chooses one.
Map<CatalogStory, List<NeededFile>> seedOf(CatalogManifest catalog) => {
  for (final story in catalog.stories.take(seedStories))
    story: story.files.neededFor(story.files.voiceFor(standard: catalog.standardVoice)),
};
