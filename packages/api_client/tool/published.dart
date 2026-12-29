import 'dart:convert';
import 'dart:io';

/// Writes what the app must know before it can read the first published file. With --check it only compares.
/// `make gen` and `make gen-check` run this in packages/api_client.
void main(List<String> arguments) {
  final contract = jsonDecode(File('../../contracts/openapi.json').readAsStringSync()) as Map<String, Object?>;
  final published = contract['x-published']! as Map<String, Object?>;
  final pointer = (published['pointer']! as String).replaceAll('{course}', r'$course');
  final text =
      '''
// Written by tool/published.dart from contracts/openapi.json; not edited by hand.

/// The newest form of the published files that these classes can read.
const publishedSchema = ${published['schema']};

/// The file that says which catalog is in use.
String catalogPointerPath(String course) => '$pointer';
''';
  final output = File('lib/src/published.g.dart');
  if (!arguments.contains('--check')) {
    output.writeAsStringSync(text);
  } else if (!output.existsSync() || output.readAsStringSync() != text) {
    stderr.writeln('${output.path} is not what the contract says.');
    exitCode = 1;
  }
}
