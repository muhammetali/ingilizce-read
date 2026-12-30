import 'dart:convert';
import 'dart:io';

/// Writes what the app must know before it can read the first published file. With --check it only compares.
/// `make gen` and `make gen-check` run this in packages/api_client.
void main(List<String> arguments) {
  final contract = jsonDecode(File('../../contracts/openapi.json').readAsStringSync()) as Map<String, Object?>;
  final published = contract['x-published']! as Map<String, Object?>;
  final pointer = (published['pointer']! as String).replaceAll('{course}', r'$course');
  final operations = [
    for (final MapEntry(key: path, value: methods) in (contract['paths']! as Map<String, Object?>).entries)
      for (final operation in (methods! as Map<String, Object?>).values)
        _operation(path, (operation! as Map<String, Object?>)['operationId']! as String),
  ];
  final text =
      '''
// Written by tool/published.dart from contracts/openapi.json; not edited by hand.

/// The newest form of the published files that these classes can read.
const publishedSchema = ${published['schema']};

/// The file that says which catalog is in use.
String catalogPointerPath(String course) => '$pointer';

// The addresses of the API, called after their operations.

${operations.join('\n')}
''';
  final output = File('lib/src/published.g.dart');
  if (!arguments.contains('--check')) {
    output.writeAsStringSync(text);
  } else if (!output.existsSync() || output.readAsStringSync() != text) {
    stderr.writeln('${output.path} is not what the contract says.');
    exitCode = 1;
  }
}

/// A constant, or a function when the address has parts to fill in.
String _operation(String path, String id) {
  final parts = [for (final match in RegExp('{(.*?)}').allMatches(path)) match.group(1)!];
  if (parts.isEmpty) return "const ${_camel(id)}Path = '$path';";
  final filled = parts.fold(path, (filled, part) => filled.replaceAll('{$part}', '\$${_camel(part)}'));
  return "String ${_camel(id)}Path(${parts.map((part) => 'String ${_camel(part)}').join(', ')}) => '$filled';";
}

String _camel(String name) => name.replaceAllMapped(RegExp('_([a-z])'), (match) => match.group(1)!.toUpperCase());
