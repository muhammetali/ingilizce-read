import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';

/// Something the database knows by a name that does not change when the code is renamed.
abstract interface class Coded {
  String get code;
}

class CodeConverter<T extends Coded> extends TypeConverter<T, String> {
  const CodeConverter(this.values);

  final List<T> values;

  @override
  T fromSql(String fromDb) => values.firstWhere((value) => value.code == fromDb);

  @override
  String toSql(T value) => value.code;
}

/// A moment as milliseconds since 1970, UTC.
class MomentConverter extends TypeConverter<DateTime, int> {
  const MomentConverter();

  @override
  DateTime fromSql(int fromDb) => DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);

  @override
  int toSql(DateTime value) => value.millisecondsSinceEpoch;
}

final TypeConverter<List<String>, String> textsConverter = TypeConverter.json2(
  fromJson: (json) => (json! as List<Object?>).cast<String>(),
  toJson: (texts) => texts,
);

final TypeConverter<Map<String, Object?>, String> payloadConverter = TypeConverter.json2(
  fromJson: (json) => json! as Map<String, Object?>,
  toJson: (payload) => payload,
);

final TypeConverter<StoryFiles, String> storyFilesConverter = TypeConverter.json2(
  fromJson: (json) => StoryFiles.fromJson(json! as Map<String, Object?>),
  toJson: (files) => files.toJson(),
);
