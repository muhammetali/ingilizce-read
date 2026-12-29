// Written by tool/published.dart from contracts/openapi.json; not edited by hand.

/// The newest form of the published files that these classes can read.
const publishedSchema = 1;

/// The file that says which catalog is in use.
String catalogPointerPath(String course) => 'v1/courses/$course/current.json';
