// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $EventsTable extends Events with TableInfo<$EventsTable, EventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<EventType, String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<EventType>($EventsTable.$convertertype);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storyIdMeta = const VerificationMeta('storyId');
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Map<String, Object?>, String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<Map<String, Object?>>($EventsTable.$converterpayload);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<DateTime>($EventsTable.$converteroccurredAt);
  @override
  late final GeneratedColumnWithTypeConverter<LocalDay, String> localDay = GeneratedColumn<String>(
    'local_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<LocalDay>($EventsTable.$converterlocalDay);
  static const VerificationMeta _appBuildMeta = const VerificationMeta('appBuild');
  @override
  late final GeneratedColumn<int> appBuild = GeneratedColumn<int>(
    'app_build',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, uuid, type, course, storyId, payload, occurredAt, localDay, appBuild];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'events';
  @override
  VerificationContext validateIntegrity(Insertable<EventRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(_uuidMeta, uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta));
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('story_id')) {
      context.handle(_storyIdMeta, storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta));
    }
    if (data.containsKey('app_build')) {
      context.handle(_appBuildMeta, appBuild.isAcceptableOrUnknown(data['app_build']!, _appBuildMeta));
    } else if (isInserting) {
      context.missing(_appBuildMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      uuid: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}uuid'])!,
      type: $EventsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      ),
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      storyId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}story_id']),
      payload: $EventsTable.$converterpayload.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}payload'])!,
      ),
      occurredAt: $EventsTable.$converteroccurredAt.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}occurred_at'])!,
      ),
      localDay: $EventsTable.$converterlocalDay.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}local_day'])!,
      ),
      appBuild: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}app_build'])!,
    );
  }

  @override
  $EventsTable createAlias(String alias) {
    return $EventsTable(attachedDatabase, alias);
  }

  static TypeConverter<EventType, String> $convertertype = const CodeConverter(EventType.values);
  static TypeConverter<Map<String, Object?>, String> $converterpayload = payloadConverter;
  static TypeConverter<DateTime, int> $converteroccurredAt = const MomentConverter();
  static TypeConverter<LocalDay, String> $converterlocalDay = const LocalDayConverter();
}

class EventRow extends DataClass implements Insertable<EventRow> {
  final int id;
  final String uuid;
  final EventType type;
  final String course;
  final String? storyId;
  final Map<String, Object?> payload;
  final DateTime occurredAt;

  /// YYYY-MM-DD. A day ends at four in the morning.
  final LocalDay localDay;
  final int appBuild;
  const EventRow({
    required this.id,
    required this.uuid,
    required this.type,
    required this.course,
    this.storyId,
    required this.payload,
    required this.occurredAt,
    required this.localDay,
    required this.appBuild,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<String>(uuid);
    {
      map['type'] = Variable<String>($EventsTable.$convertertype.toSql(type));
    }
    map['course'] = Variable<String>(course);
    if (!nullToAbsent || storyId != null) {
      map['story_id'] = Variable<String>(storyId);
    }
    {
      map['payload'] = Variable<String>($EventsTable.$converterpayload.toSql(payload));
    }
    {
      map['occurred_at'] = Variable<int>($EventsTable.$converteroccurredAt.toSql(occurredAt));
    }
    {
      map['local_day'] = Variable<String>($EventsTable.$converterlocalDay.toSql(localDay));
    }
    map['app_build'] = Variable<int>(appBuild);
    return map;
  }

  EventsCompanion toCompanion(bool nullToAbsent) {
    return EventsCompanion(
      id: Value(id),
      uuid: Value(uuid),
      type: Value(type),
      course: Value(course),
      storyId: storyId == null && nullToAbsent ? const Value.absent() : Value(storyId),
      payload: Value(payload),
      occurredAt: Value(occurredAt),
      localDay: Value(localDay),
      appBuild: Value(appBuild),
    );
  }

  factory EventRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventRow(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<String>(json['uuid']),
      type: serializer.fromJson<EventType>(json['type']),
      course: serializer.fromJson<String>(json['course']),
      storyId: serializer.fromJson<String?>(json['storyId']),
      payload: serializer.fromJson<Map<String, Object?>>(json['payload']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      localDay: serializer.fromJson<LocalDay>(json['localDay']),
      appBuild: serializer.fromJson<int>(json['appBuild']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<String>(uuid),
      'type': serializer.toJson<EventType>(type),
      'course': serializer.toJson<String>(course),
      'storyId': serializer.toJson<String?>(storyId),
      'payload': serializer.toJson<Map<String, Object?>>(payload),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'localDay': serializer.toJson<LocalDay>(localDay),
      'appBuild': serializer.toJson<int>(appBuild),
    };
  }

  EventRow copyWith({
    int? id,
    String? uuid,
    EventType? type,
    String? course,
    Value<String?> storyId = const Value.absent(),
    Map<String, Object?>? payload,
    DateTime? occurredAt,
    LocalDay? localDay,
    int? appBuild,
  }) => EventRow(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    type: type ?? this.type,
    course: course ?? this.course,
    storyId: storyId.present ? storyId.value : this.storyId,
    payload: payload ?? this.payload,
    occurredAt: occurredAt ?? this.occurredAt,
    localDay: localDay ?? this.localDay,
    appBuild: appBuild ?? this.appBuild,
  );
  EventRow copyWithCompanion(EventsCompanion data) {
    return EventRow(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      type: data.type.present ? data.type.value : this.type,
      course: data.course.present ? data.course.value : this.course,
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      payload: data.payload.present ? data.payload.value : this.payload,
      occurredAt: data.occurredAt.present ? data.occurredAt.value : this.occurredAt,
      localDay: data.localDay.present ? data.localDay.value : this.localDay,
      appBuild: data.appBuild.present ? data.appBuild.value : this.appBuild,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventRow(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('type: $type, ')
          ..write('course: $course, ')
          ..write('storyId: $storyId, ')
          ..write('payload: $payload, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('localDay: $localDay, ')
          ..write('appBuild: $appBuild')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, uuid, type, course, storyId, payload, occurredAt, localDay, appBuild);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventRow &&
          other.id == this.id &&
          other.uuid == this.uuid &&
          other.type == this.type &&
          other.course == this.course &&
          other.storyId == this.storyId &&
          other.payload == this.payload &&
          other.occurredAt == this.occurredAt &&
          other.localDay == this.localDay &&
          other.appBuild == this.appBuild);
}

class EventsCompanion extends UpdateCompanion<EventRow> {
  final Value<int> id;
  final Value<String> uuid;
  final Value<EventType> type;
  final Value<String> course;
  final Value<String?> storyId;
  final Value<Map<String, Object?>> payload;
  final Value<DateTime> occurredAt;
  final Value<LocalDay> localDay;
  final Value<int> appBuild;
  const EventsCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.type = const Value.absent(),
    this.course = const Value.absent(),
    this.storyId = const Value.absent(),
    this.payload = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.localDay = const Value.absent(),
    this.appBuild = const Value.absent(),
  });
  EventsCompanion.insert({
    this.id = const Value.absent(),
    required String uuid,
    required EventType type,
    required String course,
    this.storyId = const Value.absent(),
    required Map<String, Object?> payload,
    required DateTime occurredAt,
    required LocalDay localDay,
    required int appBuild,
  }) : uuid = Value(uuid),
       type = Value(type),
       course = Value(course),
       payload = Value(payload),
       occurredAt = Value(occurredAt),
       localDay = Value(localDay),
       appBuild = Value(appBuild);
  static Insertable<EventRow> custom({
    Expression<int>? id,
    Expression<String>? uuid,
    Expression<String>? type,
    Expression<String>? course,
    Expression<String>? storyId,
    Expression<String>? payload,
    Expression<int>? occurredAt,
    Expression<String>? localDay,
    Expression<int>? appBuild,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (type != null) 'type': type,
      if (course != null) 'course': course,
      if (storyId != null) 'story_id': storyId,
      if (payload != null) 'payload': payload,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (localDay != null) 'local_day': localDay,
      if (appBuild != null) 'app_build': appBuild,
    });
  }

  EventsCompanion copyWith({
    Value<int>? id,
    Value<String>? uuid,
    Value<EventType>? type,
    Value<String>? course,
    Value<String?>? storyId,
    Value<Map<String, Object?>>? payload,
    Value<DateTime>? occurredAt,
    Value<LocalDay>? localDay,
    Value<int>? appBuild,
  }) {
    return EventsCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      type: type ?? this.type,
      course: course ?? this.course,
      storyId: storyId ?? this.storyId,
      payload: payload ?? this.payload,
      occurredAt: occurredAt ?? this.occurredAt,
      localDay: localDay ?? this.localDay,
      appBuild: appBuild ?? this.appBuild,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (type.present) {
      map['type'] = Variable<String>($EventsTable.$convertertype.toSql(type.value));
    }
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>($EventsTable.$converterpayload.toSql(payload.value));
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>($EventsTable.$converteroccurredAt.toSql(occurredAt.value));
    }
    if (localDay.present) {
      map['local_day'] = Variable<String>($EventsTable.$converterlocalDay.toSql(localDay.value));
    }
    if (appBuild.present) {
      map['app_build'] = Variable<int>(appBuild.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventsCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('type: $type, ')
          ..write('course: $course, ')
          ..write('storyId: $storyId, ')
          ..write('payload: $payload, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('localDay: $localDay, ')
          ..write('appBuild: $appBuild')
          ..write(')'))
        .toString();
  }
}

class $CatalogStateTable extends CatalogState with TableInfo<$CatalogStateTable, CatalogStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatalogStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta('version');
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _learningLanguageMeta = const VerificationMeta('learningLanguage');
  @override
  late final GeneratedColumn<String> learningLanguage = GeneratedColumn<String>(
    'learning_language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manifestSha256Meta = const VerificationMeta('manifestSha256');
  @override
  late final GeneratedColumn<String> manifestSha256 = GeneratedColumn<String>(
    'manifest_sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> fetchedAt = GeneratedColumn<int>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<DateTime>($CatalogStateTable.$converterfetchedAt);
  @override
  List<GeneratedColumn> get $columns => [course, version, learningLanguage, manifestSha256, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catalog_state';
  @override
  VerificationContext validateIntegrity(Insertable<CatalogStateRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('version')) {
      context.handle(_versionMeta, version.isAcceptableOrUnknown(data['version']!, _versionMeta));
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('learning_language')) {
      context.handle(
        _learningLanguageMeta,
        learningLanguage.isAcceptableOrUnknown(data['learning_language']!, _learningLanguageMeta),
      );
    } else if (isInserting) {
      context.missing(_learningLanguageMeta);
    }
    if (data.containsKey('manifest_sha256')) {
      context.handle(
        _manifestSha256Meta,
        manifestSha256.isAcceptableOrUnknown(data['manifest_sha256']!, _manifestSha256Meta),
      );
    } else if (isInserting) {
      context.missing(_manifestSha256Meta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {course};
  @override
  CatalogStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CatalogStateRow(
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      version: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}version'])!,
      learningLanguage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}learning_language'],
      )!,
      manifestSha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manifest_sha256'],
      )!,
      fetchedAt: $CatalogStateTable.$converterfetchedAt.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}fetched_at'])!,
      ),
    );
  }

  @override
  $CatalogStateTable createAlias(String alias) {
    return $CatalogStateTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterfetchedAt = const MomentConverter();
}

class CatalogStateRow extends DataClass implements Insertable<CatalogStateRow> {
  final String course;
  final int version;

  /// Its BCP 47 code.
  final String learningLanguage;
  final String manifestSha256;
  final DateTime fetchedAt;
  const CatalogStateRow({
    required this.course,
    required this.version,
    required this.learningLanguage,
    required this.manifestSha256,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['course'] = Variable<String>(course);
    map['version'] = Variable<int>(version);
    map['learning_language'] = Variable<String>(learningLanguage);
    map['manifest_sha256'] = Variable<String>(manifestSha256);
    {
      map['fetched_at'] = Variable<int>($CatalogStateTable.$converterfetchedAt.toSql(fetchedAt));
    }
    return map;
  }

  CatalogStateCompanion toCompanion(bool nullToAbsent) {
    return CatalogStateCompanion(
      course: Value(course),
      version: Value(version),
      learningLanguage: Value(learningLanguage),
      manifestSha256: Value(manifestSha256),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory CatalogStateRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CatalogStateRow(
      course: serializer.fromJson<String>(json['course']),
      version: serializer.fromJson<int>(json['version']),
      learningLanguage: serializer.fromJson<String>(json['learningLanguage']),
      manifestSha256: serializer.fromJson<String>(json['manifestSha256']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'course': serializer.toJson<String>(course),
      'version': serializer.toJson<int>(version),
      'learningLanguage': serializer.toJson<String>(learningLanguage),
      'manifestSha256': serializer.toJson<String>(manifestSha256),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  CatalogStateRow copyWith({
    String? course,
    int? version,
    String? learningLanguage,
    String? manifestSha256,
    DateTime? fetchedAt,
  }) => CatalogStateRow(
    course: course ?? this.course,
    version: version ?? this.version,
    learningLanguage: learningLanguage ?? this.learningLanguage,
    manifestSha256: manifestSha256 ?? this.manifestSha256,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  CatalogStateRow copyWithCompanion(CatalogStateCompanion data) {
    return CatalogStateRow(
      course: data.course.present ? data.course.value : this.course,
      version: data.version.present ? data.version.value : this.version,
      learningLanguage: data.learningLanguage.present ? data.learningLanguage.value : this.learningLanguage,
      manifestSha256: data.manifestSha256.present ? data.manifestSha256.value : this.manifestSha256,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CatalogStateRow(')
          ..write('course: $course, ')
          ..write('version: $version, ')
          ..write('learningLanguage: $learningLanguage, ')
          ..write('manifestSha256: $manifestSha256, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(course, version, learningLanguage, manifestSha256, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CatalogStateRow &&
          other.course == this.course &&
          other.version == this.version &&
          other.learningLanguage == this.learningLanguage &&
          other.manifestSha256 == this.manifestSha256 &&
          other.fetchedAt == this.fetchedAt);
}

class CatalogStateCompanion extends UpdateCompanion<CatalogStateRow> {
  final Value<String> course;
  final Value<int> version;
  final Value<String> learningLanguage;
  final Value<String> manifestSha256;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const CatalogStateCompanion({
    this.course = const Value.absent(),
    this.version = const Value.absent(),
    this.learningLanguage = const Value.absent(),
    this.manifestSha256 = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CatalogStateCompanion.insert({
    required String course,
    required int version,
    required String learningLanguage,
    required String manifestSha256,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : course = Value(course),
       version = Value(version),
       learningLanguage = Value(learningLanguage),
       manifestSha256 = Value(manifestSha256),
       fetchedAt = Value(fetchedAt);
  static Insertable<CatalogStateRow> custom({
    Expression<String>? course,
    Expression<int>? version,
    Expression<String>? learningLanguage,
    Expression<String>? manifestSha256,
    Expression<int>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (course != null) 'course': course,
      if (version != null) 'version': version,
      if (learningLanguage != null) 'learning_language': learningLanguage,
      if (manifestSha256 != null) 'manifest_sha256': manifestSha256,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CatalogStateCompanion copyWith({
    Value<String>? course,
    Value<int>? version,
    Value<String>? learningLanguage,
    Value<String>? manifestSha256,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return CatalogStateCompanion(
      course: course ?? this.course,
      version: version ?? this.version,
      learningLanguage: learningLanguage ?? this.learningLanguage,
      manifestSha256: manifestSha256 ?? this.manifestSha256,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (learningLanguage.present) {
      map['learning_language'] = Variable<String>(learningLanguage.value);
    }
    if (manifestSha256.present) {
      map['manifest_sha256'] = Variable<String>(manifestSha256.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>($CatalogStateTable.$converterfetchedAt.toSql(fetchedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CatalogStateCompanion(')
          ..write('course: $course, ')
          ..write('version: $version, ')
          ..write('learningLanguage: $learningLanguage, ')
          ..write('manifestSha256: $manifestSha256, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CatalogFilesTable extends CatalogFiles with TableInfo<$CatalogFilesTable, CatalogFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatalogFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<Uint8List> body = GeneratedColumn<Uint8List>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [course, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catalog_files';
  @override
  VerificationContext validateIntegrity(Insertable<CatalogFileRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {course};
  @override
  CatalogFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CatalogFileRow(
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.blob, data['${effectivePrefix}body'])!,
    );
  }

  @override
  $CatalogFilesTable createAlias(String alias) {
    return $CatalogFilesTable(attachedDatabase, alias);
  }
}

class CatalogFileRow extends DataClass implements Insertable<CatalogFileRow> {
  final String course;
  final Uint8List body;
  const CatalogFileRow({required this.course, required this.body});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['course'] = Variable<String>(course);
    map['body'] = Variable<Uint8List>(body);
    return map;
  }

  CatalogFilesCompanion toCompanion(bool nullToAbsent) {
    return CatalogFilesCompanion(course: Value(course), body: Value(body));
  }

  factory CatalogFileRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CatalogFileRow(
      course: serializer.fromJson<String>(json['course']),
      body: serializer.fromJson<Uint8List>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'course': serializer.toJson<String>(course), 'body': serializer.toJson<Uint8List>(body)};
  }

  CatalogFileRow copyWith({String? course, Uint8List? body}) =>
      CatalogFileRow(course: course ?? this.course, body: body ?? this.body);
  CatalogFileRow copyWithCompanion(CatalogFilesCompanion data) {
    return CatalogFileRow(
      course: data.course.present ? data.course.value : this.course,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CatalogFileRow(')
          ..write('course: $course, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(course, $driftBlobEquality.hash(body));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CatalogFileRow && other.course == this.course && $driftBlobEquality.equals(other.body, this.body));
}

class CatalogFilesCompanion extends UpdateCompanion<CatalogFileRow> {
  final Value<String> course;
  final Value<Uint8List> body;
  final Value<int> rowid;
  const CatalogFilesCompanion({
    this.course = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CatalogFilesCompanion.insert({required String course, required Uint8List body, this.rowid = const Value.absent()})
    : course = Value(course),
      body = Value(body);
  static Insertable<CatalogFileRow> custom({
    Expression<String>? course,
    Expression<Uint8List>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (course != null) 'course': course,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CatalogFilesCompanion copyWith({Value<String>? course, Value<Uint8List>? body, Value<int>? rowid}) {
    return CatalogFilesCompanion(course: course ?? this.course, body: body ?? this.body, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (body.present) {
      map['body'] = Variable<Uint8List>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CatalogFilesCompanion(')
          ..write('course: $course, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LevelsTable extends Levels with TableInfo<$LevelsTable, LevelRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LevelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sampleMeta = const VerificationMeta('sample');
  @override
  late final GeneratedColumn<String> sample = GeneratedColumn<String>(
    'sample',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [course, code, sortOrder, title, description, sample];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'levels';
  @override
  VerificationContext validateIntegrity(Insertable<LevelRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('code')) {
      context.handle(_codeMeta, code.isAcceptableOrUnknown(data['code']!, _codeMeta));
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(_descriptionMeta, description.isAcceptableOrUnknown(data['description']!, _descriptionMeta));
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    if (data.containsKey('sample')) {
      context.handle(_sampleMeta, sample.isAcceptableOrUnknown(data['sample']!, _sampleMeta));
    } else if (isInserting) {
      context.missing(_sampleMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {course, code};
  @override
  LevelRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LevelRow(
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      code: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}code'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      description: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      sample: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sample'])!,
    );
  }

  @override
  $LevelsTable createAlias(String alias) {
    return $LevelsTable(attachedDatabase, alias);
  }
}

class LevelRow extends DataClass implements Insertable<LevelRow> {
  final String course;
  final String code;
  final int sortOrder;
  final String title;
  final String description;
  final String sample;
  const LevelRow({
    required this.course,
    required this.code,
    required this.sortOrder,
    required this.title,
    required this.description,
    required this.sample,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['course'] = Variable<String>(course);
    map['code'] = Variable<String>(code);
    map['sort_order'] = Variable<int>(sortOrder);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['sample'] = Variable<String>(sample);
    return map;
  }

  LevelsCompanion toCompanion(bool nullToAbsent) {
    return LevelsCompanion(
      course: Value(course),
      code: Value(code),
      sortOrder: Value(sortOrder),
      title: Value(title),
      description: Value(description),
      sample: Value(sample),
    );
  }

  factory LevelRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LevelRow(
      course: serializer.fromJson<String>(json['course']),
      code: serializer.fromJson<String>(json['code']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      sample: serializer.fromJson<String>(json['sample']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'course': serializer.toJson<String>(course),
      'code': serializer.toJson<String>(code),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'sample': serializer.toJson<String>(sample),
    };
  }

  LevelRow copyWith({
    String? course,
    String? code,
    int? sortOrder,
    String? title,
    String? description,
    String? sample,
  }) => LevelRow(
    course: course ?? this.course,
    code: code ?? this.code,
    sortOrder: sortOrder ?? this.sortOrder,
    title: title ?? this.title,
    description: description ?? this.description,
    sample: sample ?? this.sample,
  );
  LevelRow copyWithCompanion(LevelsCompanion data) {
    return LevelRow(
      course: data.course.present ? data.course.value : this.course,
      code: data.code.present ? data.code.value : this.code,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present ? data.description.value : this.description,
      sample: data.sample.present ? data.sample.value : this.sample,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LevelRow(')
          ..write('course: $course, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('sample: $sample')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(course, code, sortOrder, title, description, sample);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LevelRow &&
          other.course == this.course &&
          other.code == this.code &&
          other.sortOrder == this.sortOrder &&
          other.title == this.title &&
          other.description == this.description &&
          other.sample == this.sample);
}

class LevelsCompanion extends UpdateCompanion<LevelRow> {
  final Value<String> course;
  final Value<String> code;
  final Value<int> sortOrder;
  final Value<String> title;
  final Value<String> description;
  final Value<String> sample;
  final Value<int> rowid;
  const LevelsCompanion({
    this.course = const Value.absent(),
    this.code = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.sample = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LevelsCompanion.insert({
    required String course,
    required String code,
    required int sortOrder,
    required String title,
    required String description,
    required String sample,
    this.rowid = const Value.absent(),
  }) : course = Value(course),
       code = Value(code),
       sortOrder = Value(sortOrder),
       title = Value(title),
       description = Value(description),
       sample = Value(sample);
  static Insertable<LevelRow> custom({
    Expression<String>? course,
    Expression<String>? code,
    Expression<int>? sortOrder,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? sample,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (course != null) 'course': course,
      if (code != null) 'code': code,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (sample != null) 'sample': sample,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LevelsCompanion copyWith({
    Value<String>? course,
    Value<String>? code,
    Value<int>? sortOrder,
    Value<String>? title,
    Value<String>? description,
    Value<String>? sample,
    Value<int>? rowid,
  }) {
    return LevelsCompanion(
      course: course ?? this.course,
      code: code ?? this.code,
      sortOrder: sortOrder ?? this.sortOrder,
      title: title ?? this.title,
      description: description ?? this.description,
      sample: sample ?? this.sample,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (sample.present) {
      map['sample'] = Variable<String>(sample.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LevelsCompanion(')
          ..write('course: $course, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('sample: $sample, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VoicesTable extends Voices with TableInfo<$VoicesTable, VoiceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VoicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _genderMeta = const VerificationMeta('gender');
  @override
  late final GeneratedColumn<String> gender = GeneratedColumn<String>(
    'gender',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accentMeta = const VerificationMeta('accent');
  @override
  late final GeneratedColumn<String> accent = GeneratedColumn<String>(
    'accent',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta('isDefault');
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_default" IN (0, 1))'),
  );
  @override
  List<GeneratedColumn> get $columns => [course, code, sortOrder, name, gender, accent, isDefault];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'voices';
  @override
  VerificationContext validateIntegrity(Insertable<VoiceRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('code')) {
      context.handle(_codeMeta, code.isAcceptableOrUnknown(data['code']!, _codeMeta));
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('gender')) {
      context.handle(_genderMeta, gender.isAcceptableOrUnknown(data['gender']!, _genderMeta));
    } else if (isInserting) {
      context.missing(_genderMeta);
    }
    if (data.containsKey('accent')) {
      context.handle(_accentMeta, accent.isAcceptableOrUnknown(data['accent']!, _accentMeta));
    } else if (isInserting) {
      context.missing(_accentMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(_isDefaultMeta, isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta));
    } else if (isInserting) {
      context.missing(_isDefaultMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {course, code};
  @override
  VoiceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VoiceRow(
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      code: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}code'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      gender: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}gender'])!,
      accent: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}accent'])!,
      isDefault: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_default'])!,
    );
  }

  @override
  $VoicesTable createAlias(String alias) {
    return $VoicesTable(attachedDatabase, alias);
  }
}

class VoiceRow extends DataClass implements Insertable<VoiceRow> {
  final String course;
  final String code;
  final int sortOrder;
  final String name;
  final String gender;
  final String accent;
  final bool isDefault;
  const VoiceRow({
    required this.course,
    required this.code,
    required this.sortOrder,
    required this.name,
    required this.gender,
    required this.accent,
    required this.isDefault,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['course'] = Variable<String>(course);
    map['code'] = Variable<String>(code);
    map['sort_order'] = Variable<int>(sortOrder);
    map['name'] = Variable<String>(name);
    map['gender'] = Variable<String>(gender);
    map['accent'] = Variable<String>(accent);
    map['is_default'] = Variable<bool>(isDefault);
    return map;
  }

  VoicesCompanion toCompanion(bool nullToAbsent) {
    return VoicesCompanion(
      course: Value(course),
      code: Value(code),
      sortOrder: Value(sortOrder),
      name: Value(name),
      gender: Value(gender),
      accent: Value(accent),
      isDefault: Value(isDefault),
    );
  }

  factory VoiceRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VoiceRow(
      course: serializer.fromJson<String>(json['course']),
      code: serializer.fromJson<String>(json['code']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      name: serializer.fromJson<String>(json['name']),
      gender: serializer.fromJson<String>(json['gender']),
      accent: serializer.fromJson<String>(json['accent']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'course': serializer.toJson<String>(course),
      'code': serializer.toJson<String>(code),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'name': serializer.toJson<String>(name),
      'gender': serializer.toJson<String>(gender),
      'accent': serializer.toJson<String>(accent),
      'isDefault': serializer.toJson<bool>(isDefault),
    };
  }

  VoiceRow copyWith({
    String? course,
    String? code,
    int? sortOrder,
    String? name,
    String? gender,
    String? accent,
    bool? isDefault,
  }) => VoiceRow(
    course: course ?? this.course,
    code: code ?? this.code,
    sortOrder: sortOrder ?? this.sortOrder,
    name: name ?? this.name,
    gender: gender ?? this.gender,
    accent: accent ?? this.accent,
    isDefault: isDefault ?? this.isDefault,
  );
  VoiceRow copyWithCompanion(VoicesCompanion data) {
    return VoiceRow(
      course: data.course.present ? data.course.value : this.course,
      code: data.code.present ? data.code.value : this.code,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      name: data.name.present ? data.name.value : this.name,
      gender: data.gender.present ? data.gender.value : this.gender,
      accent: data.accent.present ? data.accent.value : this.accent,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VoiceRow(')
          ..write('course: $course, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('name: $name, ')
          ..write('gender: $gender, ')
          ..write('accent: $accent, ')
          ..write('isDefault: $isDefault')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(course, code, sortOrder, name, gender, accent, isDefault);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VoiceRow &&
          other.course == this.course &&
          other.code == this.code &&
          other.sortOrder == this.sortOrder &&
          other.name == this.name &&
          other.gender == this.gender &&
          other.accent == this.accent &&
          other.isDefault == this.isDefault);
}

class VoicesCompanion extends UpdateCompanion<VoiceRow> {
  final Value<String> course;
  final Value<String> code;
  final Value<int> sortOrder;
  final Value<String> name;
  final Value<String> gender;
  final Value<String> accent;
  final Value<bool> isDefault;
  final Value<int> rowid;
  const VoicesCompanion({
    this.course = const Value.absent(),
    this.code = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.name = const Value.absent(),
    this.gender = const Value.absent(),
    this.accent = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VoicesCompanion.insert({
    required String course,
    required String code,
    required int sortOrder,
    required String name,
    required String gender,
    required String accent,
    required bool isDefault,
    this.rowid = const Value.absent(),
  }) : course = Value(course),
       code = Value(code),
       sortOrder = Value(sortOrder),
       name = Value(name),
       gender = Value(gender),
       accent = Value(accent),
       isDefault = Value(isDefault);
  static Insertable<VoiceRow> custom({
    Expression<String>? course,
    Expression<String>? code,
    Expression<int>? sortOrder,
    Expression<String>? name,
    Expression<String>? gender,
    Expression<String>? accent,
    Expression<bool>? isDefault,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (course != null) 'course': course,
      if (code != null) 'code': code,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (name != null) 'name': name,
      if (gender != null) 'gender': gender,
      if (accent != null) 'accent': accent,
      if (isDefault != null) 'is_default': isDefault,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VoicesCompanion copyWith({
    Value<String>? course,
    Value<String>? code,
    Value<int>? sortOrder,
    Value<String>? name,
    Value<String>? gender,
    Value<String>? accent,
    Value<bool>? isDefault,
    Value<int>? rowid,
  }) {
    return VoicesCompanion(
      course: course ?? this.course,
      code: code ?? this.code,
      sortOrder: sortOrder ?? this.sortOrder,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      accent: accent ?? this.accent,
      isDefault: isDefault ?? this.isDefault,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (gender.present) {
      map['gender'] = Variable<String>(gender.value);
    }
    if (accent.present) {
      map['accent'] = Variable<String>(accent.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VoicesCompanion(')
          ..write('course: $course, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('name: $name, ')
          ..write('gender: $gender, ')
          ..write('accent: $accent, ')
          ..write('isDefault: $isDefault, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UnitsTable extends Units with TableInfo<$UnitsTable, UnitRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UnitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelCodeMeta = const VerificationMeta('levelCode');
  @override
  late final GeneratedColumn<String> levelCode = GeneratedColumn<String>(
    'level_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleSupportMeta = const VerificationMeta('titleSupport');
  @override
  late final GeneratedColumn<String> titleSupport = GeneratedColumn<String>(
    'title_support',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta('summary');
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, course, levelCode, sortOrder, title, titleSupport, summary];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'units';
  @override
  VerificationContext validateIntegrity(Insertable<UnitRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('level_code')) {
      context.handle(_levelCodeMeta, levelCode.isAcceptableOrUnknown(data['level_code']!, _levelCodeMeta));
    } else if (isInserting) {
      context.missing(_levelCodeMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('title_support')) {
      context.handle(_titleSupportMeta, titleSupport.isAcceptableOrUnknown(data['title_support']!, _titleSupportMeta));
    } else if (isInserting) {
      context.missing(_titleSupportMeta);
    }
    if (data.containsKey('summary')) {
      context.handle(_summaryMeta, summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta));
    } else if (isInserting) {
      context.missing(_summaryMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UnitRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnitRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      levelCode: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}level_code'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      titleSupport: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title_support'])!,
      summary: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}summary'])!,
    );
  }

  @override
  $UnitsTable createAlias(String alias) {
    return $UnitsTable(attachedDatabase, alias);
  }
}

class UnitRow extends DataClass implements Insertable<UnitRow> {
  final String id;
  final String course;
  final String levelCode;
  final int sortOrder;
  final String title;
  final String titleSupport;
  final String summary;
  const UnitRow({
    required this.id,
    required this.course,
    required this.levelCode,
    required this.sortOrder,
    required this.title,
    required this.titleSupport,
    required this.summary,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['course'] = Variable<String>(course);
    map['level_code'] = Variable<String>(levelCode);
    map['sort_order'] = Variable<int>(sortOrder);
    map['title'] = Variable<String>(title);
    map['title_support'] = Variable<String>(titleSupport);
    map['summary'] = Variable<String>(summary);
    return map;
  }

  UnitsCompanion toCompanion(bool nullToAbsent) {
    return UnitsCompanion(
      id: Value(id),
      course: Value(course),
      levelCode: Value(levelCode),
      sortOrder: Value(sortOrder),
      title: Value(title),
      titleSupport: Value(titleSupport),
      summary: Value(summary),
    );
  }

  factory UnitRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnitRow(
      id: serializer.fromJson<String>(json['id']),
      course: serializer.fromJson<String>(json['course']),
      levelCode: serializer.fromJson<String>(json['levelCode']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      title: serializer.fromJson<String>(json['title']),
      titleSupport: serializer.fromJson<String>(json['titleSupport']),
      summary: serializer.fromJson<String>(json['summary']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'course': serializer.toJson<String>(course),
      'levelCode': serializer.toJson<String>(levelCode),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'title': serializer.toJson<String>(title),
      'titleSupport': serializer.toJson<String>(titleSupport),
      'summary': serializer.toJson<String>(summary),
    };
  }

  UnitRow copyWith({
    String? id,
    String? course,
    String? levelCode,
    int? sortOrder,
    String? title,
    String? titleSupport,
    String? summary,
  }) => UnitRow(
    id: id ?? this.id,
    course: course ?? this.course,
    levelCode: levelCode ?? this.levelCode,
    sortOrder: sortOrder ?? this.sortOrder,
    title: title ?? this.title,
    titleSupport: titleSupport ?? this.titleSupport,
    summary: summary ?? this.summary,
  );
  UnitRow copyWithCompanion(UnitsCompanion data) {
    return UnitRow(
      id: data.id.present ? data.id.value : this.id,
      course: data.course.present ? data.course.value : this.course,
      levelCode: data.levelCode.present ? data.levelCode.value : this.levelCode,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      title: data.title.present ? data.title.value : this.title,
      titleSupport: data.titleSupport.present ? data.titleSupport.value : this.titleSupport,
      summary: data.summary.present ? data.summary.value : this.summary,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnitRow(')
          ..write('id: $id, ')
          ..write('course: $course, ')
          ..write('levelCode: $levelCode, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('titleSupport: $titleSupport, ')
          ..write('summary: $summary')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, course, levelCode, sortOrder, title, titleSupport, summary);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnitRow &&
          other.id == this.id &&
          other.course == this.course &&
          other.levelCode == this.levelCode &&
          other.sortOrder == this.sortOrder &&
          other.title == this.title &&
          other.titleSupport == this.titleSupport &&
          other.summary == this.summary);
}

class UnitsCompanion extends UpdateCompanion<UnitRow> {
  final Value<String> id;
  final Value<String> course;
  final Value<String> levelCode;
  final Value<int> sortOrder;
  final Value<String> title;
  final Value<String> titleSupport;
  final Value<String> summary;
  final Value<int> rowid;
  const UnitsCompanion({
    this.id = const Value.absent(),
    this.course = const Value.absent(),
    this.levelCode = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.title = const Value.absent(),
    this.titleSupport = const Value.absent(),
    this.summary = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UnitsCompanion.insert({
    required String id,
    required String course,
    required String levelCode,
    required int sortOrder,
    required String title,
    required String titleSupport,
    required String summary,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       course = Value(course),
       levelCode = Value(levelCode),
       sortOrder = Value(sortOrder),
       title = Value(title),
       titleSupport = Value(titleSupport),
       summary = Value(summary);
  static Insertable<UnitRow> custom({
    Expression<String>? id,
    Expression<String>? course,
    Expression<String>? levelCode,
    Expression<int>? sortOrder,
    Expression<String>? title,
    Expression<String>? titleSupport,
    Expression<String>? summary,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (course != null) 'course': course,
      if (levelCode != null) 'level_code': levelCode,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (title != null) 'title': title,
      if (titleSupport != null) 'title_support': titleSupport,
      if (summary != null) 'summary': summary,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UnitsCompanion copyWith({
    Value<String>? id,
    Value<String>? course,
    Value<String>? levelCode,
    Value<int>? sortOrder,
    Value<String>? title,
    Value<String>? titleSupport,
    Value<String>? summary,
    Value<int>? rowid,
  }) {
    return UnitsCompanion(
      id: id ?? this.id,
      course: course ?? this.course,
      levelCode: levelCode ?? this.levelCode,
      sortOrder: sortOrder ?? this.sortOrder,
      title: title ?? this.title,
      titleSupport: titleSupport ?? this.titleSupport,
      summary: summary ?? this.summary,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (levelCode.present) {
      map['level_code'] = Variable<String>(levelCode.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (titleSupport.present) {
      map['title_support'] = Variable<String>(titleSupport.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UnitsCompanion(')
          ..write('id: $id, ')
          ..write('course: $course, ')
          ..write('levelCode: $levelCode, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('titleSupport: $titleSupport, ')
          ..write('summary: $summary, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoriesTable extends Stories with TableInfo<$StoriesTable, StoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitIdMeta = const VerificationMeta('unitId');
  @override
  late final GeneratedColumn<String> unitId = GeneratedColumn<String>(
    'unit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES units (id) ON DELETE CASCADE'),
  );
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelCodeMeta = const VerificationMeta('levelCode');
  @override
  late final GeneratedColumn<String> levelCode = GeneratedColumn<String>(
    'level_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleSupportMeta = const VerificationMeta('titleSupport');
  @override
  late final GeneratedColumn<String> titleSupport = GeneratedColumn<String>(
    'title_support',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta('wordCount');
  @override
  late final GeneratedColumn<int> wordCount = GeneratedColumn<int>(
    'word_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sentenceCountMeta = const VerificationMeta('sentenceCount');
  @override
  late final GeneratedColumn<int> sentenceCount = GeneratedColumn<int>(
    'sentence_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String> newLexemes = GeneratedColumn<String>(
    'new_lexemes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<List<String>>($StoriesTable.$converternewLexemes);
  @override
  late final GeneratedColumnWithTypeConverter<StoryFiles, String> files = GeneratedColumn<String>(
    'files',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<StoryFiles>($StoriesTable.$converterfiles);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    unitId,
    course,
    levelCode,
    sortOrder,
    title,
    titleSupport,
    wordCount,
    sentenceCount,
    durationMs,
    newLexemes,
    files,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stories';
  @override
  VerificationContext validateIntegrity(Insertable<StoryRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('unit_id')) {
      context.handle(_unitIdMeta, unitId.isAcceptableOrUnknown(data['unit_id']!, _unitIdMeta));
    } else if (isInserting) {
      context.missing(_unitIdMeta);
    }
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('level_code')) {
      context.handle(_levelCodeMeta, levelCode.isAcceptableOrUnknown(data['level_code']!, _levelCodeMeta));
    } else if (isInserting) {
      context.missing(_levelCodeMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('title_support')) {
      context.handle(_titleSupportMeta, titleSupport.isAcceptableOrUnknown(data['title_support']!, _titleSupportMeta));
    } else if (isInserting) {
      context.missing(_titleSupportMeta);
    }
    if (data.containsKey('word_count')) {
      context.handle(_wordCountMeta, wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta));
    } else if (isInserting) {
      context.missing(_wordCountMeta);
    }
    if (data.containsKey('sentence_count')) {
      context.handle(
        _sentenceCountMeta,
        sentenceCount.isAcceptableOrUnknown(data['sentence_count']!, _sentenceCountMeta),
      );
    } else if (isInserting) {
      context.missing(_sentenceCountMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(_durationMsMeta, durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta));
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoryRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      unitId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}unit_id'])!,
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      levelCode: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}level_code'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      titleSupport: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title_support'])!,
      wordCount: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}word_count'])!,
      sentenceCount: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sentence_count'])!,
      durationMs: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}duration_ms'])!,
      newLexemes: $StoriesTable.$converternewLexemes.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}new_lexemes'])!,
      ),
      files: $StoriesTable.$converterfiles.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}files'])!,
      ),
    );
  }

  @override
  $StoriesTable createAlias(String alias) {
    return $StoriesTable(attachedDatabase, alias);
  }

  static TypeConverter<List<String>, String> $converternewLexemes = textsConverter;
  static TypeConverter<StoryFiles, String> $converterfiles = storyFilesConverter;
}

class StoryRow extends DataClass implements Insertable<StoryRow> {
  final String id;
  final String unitId;
  final String course;
  final String levelCode;
  final int sortOrder;
  final String title;
  final String titleSupport;
  final int wordCount;
  final int sentenceCount;
  final int durationMs;
  final List<String> newLexemes;
  final StoryFiles files;
  const StoryRow({
    required this.id,
    required this.unitId,
    required this.course,
    required this.levelCode,
    required this.sortOrder,
    required this.title,
    required this.titleSupport,
    required this.wordCount,
    required this.sentenceCount,
    required this.durationMs,
    required this.newLexemes,
    required this.files,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['unit_id'] = Variable<String>(unitId);
    map['course'] = Variable<String>(course);
    map['level_code'] = Variable<String>(levelCode);
    map['sort_order'] = Variable<int>(sortOrder);
    map['title'] = Variable<String>(title);
    map['title_support'] = Variable<String>(titleSupport);
    map['word_count'] = Variable<int>(wordCount);
    map['sentence_count'] = Variable<int>(sentenceCount);
    map['duration_ms'] = Variable<int>(durationMs);
    {
      map['new_lexemes'] = Variable<String>($StoriesTable.$converternewLexemes.toSql(newLexemes));
    }
    {
      map['files'] = Variable<String>($StoriesTable.$converterfiles.toSql(files));
    }
    return map;
  }

  StoriesCompanion toCompanion(bool nullToAbsent) {
    return StoriesCompanion(
      id: Value(id),
      unitId: Value(unitId),
      course: Value(course),
      levelCode: Value(levelCode),
      sortOrder: Value(sortOrder),
      title: Value(title),
      titleSupport: Value(titleSupport),
      wordCount: Value(wordCount),
      sentenceCount: Value(sentenceCount),
      durationMs: Value(durationMs),
      newLexemes: Value(newLexemes),
      files: Value(files),
    );
  }

  factory StoryRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoryRow(
      id: serializer.fromJson<String>(json['id']),
      unitId: serializer.fromJson<String>(json['unitId']),
      course: serializer.fromJson<String>(json['course']),
      levelCode: serializer.fromJson<String>(json['levelCode']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      title: serializer.fromJson<String>(json['title']),
      titleSupport: serializer.fromJson<String>(json['titleSupport']),
      wordCount: serializer.fromJson<int>(json['wordCount']),
      sentenceCount: serializer.fromJson<int>(json['sentenceCount']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      newLexemes: serializer.fromJson<List<String>>(json['newLexemes']),
      files: serializer.fromJson<StoryFiles>(json['files']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'unitId': serializer.toJson<String>(unitId),
      'course': serializer.toJson<String>(course),
      'levelCode': serializer.toJson<String>(levelCode),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'title': serializer.toJson<String>(title),
      'titleSupport': serializer.toJson<String>(titleSupport),
      'wordCount': serializer.toJson<int>(wordCount),
      'sentenceCount': serializer.toJson<int>(sentenceCount),
      'durationMs': serializer.toJson<int>(durationMs),
      'newLexemes': serializer.toJson<List<String>>(newLexemes),
      'files': serializer.toJson<StoryFiles>(files),
    };
  }

  StoryRow copyWith({
    String? id,
    String? unitId,
    String? course,
    String? levelCode,
    int? sortOrder,
    String? title,
    String? titleSupport,
    int? wordCount,
    int? sentenceCount,
    int? durationMs,
    List<String>? newLexemes,
    StoryFiles? files,
  }) => StoryRow(
    id: id ?? this.id,
    unitId: unitId ?? this.unitId,
    course: course ?? this.course,
    levelCode: levelCode ?? this.levelCode,
    sortOrder: sortOrder ?? this.sortOrder,
    title: title ?? this.title,
    titleSupport: titleSupport ?? this.titleSupport,
    wordCount: wordCount ?? this.wordCount,
    sentenceCount: sentenceCount ?? this.sentenceCount,
    durationMs: durationMs ?? this.durationMs,
    newLexemes: newLexemes ?? this.newLexemes,
    files: files ?? this.files,
  );
  StoryRow copyWithCompanion(StoriesCompanion data) {
    return StoryRow(
      id: data.id.present ? data.id.value : this.id,
      unitId: data.unitId.present ? data.unitId.value : this.unitId,
      course: data.course.present ? data.course.value : this.course,
      levelCode: data.levelCode.present ? data.levelCode.value : this.levelCode,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      title: data.title.present ? data.title.value : this.title,
      titleSupport: data.titleSupport.present ? data.titleSupport.value : this.titleSupport,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      sentenceCount: data.sentenceCount.present ? data.sentenceCount.value : this.sentenceCount,
      durationMs: data.durationMs.present ? data.durationMs.value : this.durationMs,
      newLexemes: data.newLexemes.present ? data.newLexemes.value : this.newLexemes,
      files: data.files.present ? data.files.value : this.files,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoryRow(')
          ..write('id: $id, ')
          ..write('unitId: $unitId, ')
          ..write('course: $course, ')
          ..write('levelCode: $levelCode, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('titleSupport: $titleSupport, ')
          ..write('wordCount: $wordCount, ')
          ..write('sentenceCount: $sentenceCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('newLexemes: $newLexemes, ')
          ..write('files: $files')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    unitId,
    course,
    levelCode,
    sortOrder,
    title,
    titleSupport,
    wordCount,
    sentenceCount,
    durationMs,
    newLexemes,
    files,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoryRow &&
          other.id == this.id &&
          other.unitId == this.unitId &&
          other.course == this.course &&
          other.levelCode == this.levelCode &&
          other.sortOrder == this.sortOrder &&
          other.title == this.title &&
          other.titleSupport == this.titleSupport &&
          other.wordCount == this.wordCount &&
          other.sentenceCount == this.sentenceCount &&
          other.durationMs == this.durationMs &&
          other.newLexemes == this.newLexemes &&
          other.files == this.files);
}

class StoriesCompanion extends UpdateCompanion<StoryRow> {
  final Value<String> id;
  final Value<String> unitId;
  final Value<String> course;
  final Value<String> levelCode;
  final Value<int> sortOrder;
  final Value<String> title;
  final Value<String> titleSupport;
  final Value<int> wordCount;
  final Value<int> sentenceCount;
  final Value<int> durationMs;
  final Value<List<String>> newLexemes;
  final Value<StoryFiles> files;
  final Value<int> rowid;
  const StoriesCompanion({
    this.id = const Value.absent(),
    this.unitId = const Value.absent(),
    this.course = const Value.absent(),
    this.levelCode = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.title = const Value.absent(),
    this.titleSupport = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.sentenceCount = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.newLexemes = const Value.absent(),
    this.files = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoriesCompanion.insert({
    required String id,
    required String unitId,
    required String course,
    required String levelCode,
    required int sortOrder,
    required String title,
    required String titleSupport,
    required int wordCount,
    required int sentenceCount,
    required int durationMs,
    required List<String> newLexemes,
    required StoryFiles files,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       unitId = Value(unitId),
       course = Value(course),
       levelCode = Value(levelCode),
       sortOrder = Value(sortOrder),
       title = Value(title),
       titleSupport = Value(titleSupport),
       wordCount = Value(wordCount),
       sentenceCount = Value(sentenceCount),
       durationMs = Value(durationMs),
       newLexemes = Value(newLexemes),
       files = Value(files);
  static Insertable<StoryRow> custom({
    Expression<String>? id,
    Expression<String>? unitId,
    Expression<String>? course,
    Expression<String>? levelCode,
    Expression<int>? sortOrder,
    Expression<String>? title,
    Expression<String>? titleSupport,
    Expression<int>? wordCount,
    Expression<int>? sentenceCount,
    Expression<int>? durationMs,
    Expression<String>? newLexemes,
    Expression<String>? files,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (unitId != null) 'unit_id': unitId,
      if (course != null) 'course': course,
      if (levelCode != null) 'level_code': levelCode,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (title != null) 'title': title,
      if (titleSupport != null) 'title_support': titleSupport,
      if (wordCount != null) 'word_count': wordCount,
      if (sentenceCount != null) 'sentence_count': sentenceCount,
      if (durationMs != null) 'duration_ms': durationMs,
      if (newLexemes != null) 'new_lexemes': newLexemes,
      if (files != null) 'files': files,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? unitId,
    Value<String>? course,
    Value<String>? levelCode,
    Value<int>? sortOrder,
    Value<String>? title,
    Value<String>? titleSupport,
    Value<int>? wordCount,
    Value<int>? sentenceCount,
    Value<int>? durationMs,
    Value<List<String>>? newLexemes,
    Value<StoryFiles>? files,
    Value<int>? rowid,
  }) {
    return StoriesCompanion(
      id: id ?? this.id,
      unitId: unitId ?? this.unitId,
      course: course ?? this.course,
      levelCode: levelCode ?? this.levelCode,
      sortOrder: sortOrder ?? this.sortOrder,
      title: title ?? this.title,
      titleSupport: titleSupport ?? this.titleSupport,
      wordCount: wordCount ?? this.wordCount,
      sentenceCount: sentenceCount ?? this.sentenceCount,
      durationMs: durationMs ?? this.durationMs,
      newLexemes: newLexemes ?? this.newLexemes,
      files: files ?? this.files,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (unitId.present) {
      map['unit_id'] = Variable<String>(unitId.value);
    }
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (levelCode.present) {
      map['level_code'] = Variable<String>(levelCode.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (titleSupport.present) {
      map['title_support'] = Variable<String>(titleSupport.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<int>(wordCount.value);
    }
    if (sentenceCount.present) {
      map['sentence_count'] = Variable<int>(sentenceCount.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (newLexemes.present) {
      map['new_lexemes'] = Variable<String>($StoriesTable.$converternewLexemes.toSql(newLexemes.value));
    }
    if (files.present) {
      map['files'] = Variable<String>($StoriesTable.$converterfiles.toSql(files.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoriesCompanion(')
          ..write('id: $id, ')
          ..write('unitId: $unitId, ')
          ..write('course: $course, ')
          ..write('levelCode: $levelCode, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('title: $title, ')
          ..write('titleSupport: $titleSupport, ')
          ..write('wordCount: $wordCount, ')
          ..write('sentenceCount: $sentenceCount, ')
          ..write('durationMs: $durationMs, ')
          ..write('newLexemes: $newLexemes, ')
          ..write('files: $files, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads with TableInfo<$DownloadsTable, DownloadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta('storyId');
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DownloadKind, String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<DownloadKind>($DownloadsTable.$converterkind);
  static const VerificationMeta _voiceMeta = const VerificationMeta('voice');
  @override
  late final GeneratedColumn<String> voice = GeneratedColumn<String>(
    'voice',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [storyId, kind, voice, sha256, name, bytes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(Insertable<DownloadRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(_storyIdMeta, storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta));
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('voice')) {
      context.handle(_voiceMeta, voice.isAcceptableOrUnknown(data['voice']!, _voiceMeta));
    }
    if (data.containsKey('sha256')) {
      context.handle(_sha256Meta, sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta));
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(_bytesMeta, bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta));
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId, kind, voice};
  @override
  DownloadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRow(
      storyId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}story_id'])!,
      kind: $DownloadsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      ),
      voice: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}voice'])!,
      sha256: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sha256'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      bytes: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}bytes'])!,
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }

  static TypeConverter<DownloadKind, String> $converterkind = const CodeConverter(DownloadKind.values);
}

class DownloadRow extends DataClass implements Insertable<DownloadRow> {
  final String storyId;
  final DownloadKind kind;

  /// Empty for the files that belong to no voice; never null, because nulls are not equal in a key.
  final String voice;
  final String sha256;

  /// Its name in the folder of the app. Not its path: iOS moves the folder with every update of the app.
  final String name;
  final int bytes;
  const DownloadRow({
    required this.storyId,
    required this.kind,
    required this.voice,
    required this.sha256,
    required this.name,
    required this.bytes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    {
      map['kind'] = Variable<String>($DownloadsTable.$converterkind.toSql(kind));
    }
    map['voice'] = Variable<String>(voice);
    map['sha256'] = Variable<String>(sha256);
    map['name'] = Variable<String>(name);
    map['bytes'] = Variable<int>(bytes);
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      storyId: Value(storyId),
      kind: Value(kind),
      voice: Value(voice),
      sha256: Value(sha256),
      name: Value(name),
      bytes: Value(bytes),
    );
  }

  factory DownloadRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      kind: serializer.fromJson<DownloadKind>(json['kind']),
      voice: serializer.fromJson<String>(json['voice']),
      sha256: serializer.fromJson<String>(json['sha256']),
      name: serializer.fromJson<String>(json['name']),
      bytes: serializer.fromJson<int>(json['bytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'kind': serializer.toJson<DownloadKind>(kind),
      'voice': serializer.toJson<String>(voice),
      'sha256': serializer.toJson<String>(sha256),
      'name': serializer.toJson<String>(name),
      'bytes': serializer.toJson<int>(bytes),
    };
  }

  DownloadRow copyWith({
    String? storyId,
    DownloadKind? kind,
    String? voice,
    String? sha256,
    String? name,
    int? bytes,
  }) => DownloadRow(
    storyId: storyId ?? this.storyId,
    kind: kind ?? this.kind,
    voice: voice ?? this.voice,
    sha256: sha256 ?? this.sha256,
    name: name ?? this.name,
    bytes: bytes ?? this.bytes,
  );
  DownloadRow copyWithCompanion(DownloadsCompanion data) {
    return DownloadRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      kind: data.kind.present ? data.kind.value : this.kind,
      voice: data.voice.present ? data.voice.value : this.voice,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      name: data.name.present ? data.name.value : this.name,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRow(')
          ..write('storyId: $storyId, ')
          ..write('kind: $kind, ')
          ..write('voice: $voice, ')
          ..write('sha256: $sha256, ')
          ..write('name: $name, ')
          ..write('bytes: $bytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storyId, kind, voice, sha256, name, bytes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRow &&
          other.storyId == this.storyId &&
          other.kind == this.kind &&
          other.voice == this.voice &&
          other.sha256 == this.sha256 &&
          other.name == this.name &&
          other.bytes == this.bytes);
}

class DownloadsCompanion extends UpdateCompanion<DownloadRow> {
  final Value<String> storyId;
  final Value<DownloadKind> kind;
  final Value<String> voice;
  final Value<String> sha256;
  final Value<String> name;
  final Value<int> bytes;
  final Value<int> rowid;
  const DownloadsCompanion({
    this.storyId = const Value.absent(),
    this.kind = const Value.absent(),
    this.voice = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.name = const Value.absent(),
    this.bytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadsCompanion.insert({
    required String storyId,
    required DownloadKind kind,
    this.voice = const Value.absent(),
    required String sha256,
    required String name,
    required int bytes,
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       kind = Value(kind),
       sha256 = Value(sha256),
       name = Value(name),
       bytes = Value(bytes);
  static Insertable<DownloadRow> custom({
    Expression<String>? storyId,
    Expression<String>? kind,
    Expression<String>? voice,
    Expression<String>? sha256,
    Expression<String>? name,
    Expression<int>? bytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (kind != null) 'kind': kind,
      if (voice != null) 'voice': voice,
      if (sha256 != null) 'sha256': sha256,
      if (name != null) 'name': name,
      if (bytes != null) 'bytes': bytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadsCompanion copyWith({
    Value<String>? storyId,
    Value<DownloadKind>? kind,
    Value<String>? voice,
    Value<String>? sha256,
    Value<String>? name,
    Value<int>? bytes,
    Value<int>? rowid,
  }) {
    return DownloadsCompanion(
      storyId: storyId ?? this.storyId,
      kind: kind ?? this.kind,
      voice: voice ?? this.voice,
      sha256: sha256 ?? this.sha256,
      name: name ?? this.name,
      bytes: bytes ?? this.bytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>($DownloadsTable.$converterkind.toSql(kind.value));
    }
    if (voice.present) {
      map['voice'] = Variable<String>(voice.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('storyId: $storyId, ')
          ..write('kind: $kind, ')
          ..write('voice: $voice, ')
          ..write('sha256: $sha256, ')
          ..write('name: $name, ')
          ..write('bytes: $bytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoryProgressTable extends StoryProgress with TableInfo<$StoryProgressTable, StoryProgressRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoryProgressTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta('storyId');
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StoryState, String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<StoryState>($StoryProgressTable.$converterstate);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> openedAt = GeneratedColumn<int>(
    'opened_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  ).withConverter<DateTime?>($StoryProgressTable.$converteropenedAtn);
  static const VerificationMeta _lastSentenceMeta = const VerificationMeta('lastSentence');
  @override
  late final GeneratedColumn<int> lastSentence = GeneratedColumn<int>(
    'last_sentence',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedCountMeta = const VerificationMeta('completedCount');
  @override
  late final GeneratedColumn<int> completedCount = GeneratedColumn<int>(
    'completed_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bestQuizRatioMeta = const VerificationMeta('bestQuizRatio');
  @override
  late final GeneratedColumn<double> bestQuizRatio = GeneratedColumn<double>(
    'best_quiz_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> completedAt = GeneratedColumn<int>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  ).withConverter<DateTime?>($StoryProgressTable.$convertercompletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    storyId,
    state,
    openedAt,
    lastSentence,
    completedCount,
    bestQuizRatio,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'story_progress';
  @override
  VerificationContext validateIntegrity(Insertable<StoryProgressRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(_storyIdMeta, storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta));
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('last_sentence')) {
      context.handle(_lastSentenceMeta, lastSentence.isAcceptableOrUnknown(data['last_sentence']!, _lastSentenceMeta));
    }
    if (data.containsKey('completed_count')) {
      context.handle(
        _completedCountMeta,
        completedCount.isAcceptableOrUnknown(data['completed_count']!, _completedCountMeta),
      );
    }
    if (data.containsKey('best_quiz_ratio')) {
      context.handle(
        _bestQuizRatioMeta,
        bestQuizRatio.isAcceptableOrUnknown(data['best_quiz_ratio']!, _bestQuizRatioMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId};
  @override
  StoryProgressRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoryProgressRow(
      storyId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}story_id'])!,
      state: $StoryProgressTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}state'])!,
      ),
      openedAt: $StoryProgressTable.$converteropenedAtn.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}opened_at']),
      ),
      lastSentence: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}last_sentence']),
      completedCount: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}completed_count'])!,
      bestQuizRatio: attachedDatabase.typeMapping.read(DriftSqlType.double, data['${effectivePrefix}best_quiz_ratio']),
      completedAt: $StoryProgressTable.$convertercompletedAtn.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}completed_at']),
      ),
    );
  }

  @override
  $StoryProgressTable createAlias(String alias) {
    return $StoryProgressTable(attachedDatabase, alias);
  }

  static TypeConverter<StoryState, String> $converterstate = const CodeConverter(StoryState.values);
  static TypeConverter<DateTime, int> $converteropenedAt = const MomentConverter();
  static TypeConverter<DateTime?, int?> $converteropenedAtn = NullAwareTypeConverter.wrap($converteropenedAt);
  static TypeConverter<DateTime, int> $convertercompletedAt = const MomentConverter();
  static TypeConverter<DateTime?, int?> $convertercompletedAtn = NullAwareTypeConverter.wrap($convertercompletedAt);
}

class StoryProgressRow extends DataClass implements Insertable<StoryProgressRow> {
  final String storyId;
  final StoryState state;

  /// When it was opened last: the story to go on with is the latest of these.
  final DateTime? openedAt;

  /// Where to go on; null when no sentence is finished yet, and when all of them are.
  final int? lastSentence;
  final int completedCount;
  final double? bestQuizRatio;
  final DateTime? completedAt;
  const StoryProgressRow({
    required this.storyId,
    required this.state,
    this.openedAt,
    this.lastSentence,
    required this.completedCount,
    this.bestQuizRatio,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    {
      map['state'] = Variable<String>($StoryProgressTable.$converterstate.toSql(state));
    }
    if (!nullToAbsent || openedAt != null) {
      map['opened_at'] = Variable<int>($StoryProgressTable.$converteropenedAtn.toSql(openedAt));
    }
    if (!nullToAbsent || lastSentence != null) {
      map['last_sentence'] = Variable<int>(lastSentence);
    }
    map['completed_count'] = Variable<int>(completedCount);
    if (!nullToAbsent || bestQuizRatio != null) {
      map['best_quiz_ratio'] = Variable<double>(bestQuizRatio);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>($StoryProgressTable.$convertercompletedAtn.toSql(completedAt));
    }
    return map;
  }

  StoryProgressCompanion toCompanion(bool nullToAbsent) {
    return StoryProgressCompanion(
      storyId: Value(storyId),
      state: Value(state),
      openedAt: openedAt == null && nullToAbsent ? const Value.absent() : Value(openedAt),
      lastSentence: lastSentence == null && nullToAbsent ? const Value.absent() : Value(lastSentence),
      completedCount: Value(completedCount),
      bestQuizRatio: bestQuizRatio == null && nullToAbsent ? const Value.absent() : Value(bestQuizRatio),
      completedAt: completedAt == null && nullToAbsent ? const Value.absent() : Value(completedAt),
    );
  }

  factory StoryProgressRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoryProgressRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      state: serializer.fromJson<StoryState>(json['state']),
      openedAt: serializer.fromJson<DateTime?>(json['openedAt']),
      lastSentence: serializer.fromJson<int?>(json['lastSentence']),
      completedCount: serializer.fromJson<int>(json['completedCount']),
      bestQuizRatio: serializer.fromJson<double?>(json['bestQuizRatio']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'state': serializer.toJson<StoryState>(state),
      'openedAt': serializer.toJson<DateTime?>(openedAt),
      'lastSentence': serializer.toJson<int?>(lastSentence),
      'completedCount': serializer.toJson<int>(completedCount),
      'bestQuizRatio': serializer.toJson<double?>(bestQuizRatio),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  StoryProgressRow copyWith({
    String? storyId,
    StoryState? state,
    Value<DateTime?> openedAt = const Value.absent(),
    Value<int?> lastSentence = const Value.absent(),
    int? completedCount,
    Value<double?> bestQuizRatio = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => StoryProgressRow(
    storyId: storyId ?? this.storyId,
    state: state ?? this.state,
    openedAt: openedAt.present ? openedAt.value : this.openedAt,
    lastSentence: lastSentence.present ? lastSentence.value : this.lastSentence,
    completedCount: completedCount ?? this.completedCount,
    bestQuizRatio: bestQuizRatio.present ? bestQuizRatio.value : this.bestQuizRatio,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  StoryProgressRow copyWithCompanion(StoryProgressCompanion data) {
    return StoryProgressRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      state: data.state.present ? data.state.value : this.state,
      openedAt: data.openedAt.present ? data.openedAt.value : this.openedAt,
      lastSentence: data.lastSentence.present ? data.lastSentence.value : this.lastSentence,
      completedCount: data.completedCount.present ? data.completedCount.value : this.completedCount,
      bestQuizRatio: data.bestQuizRatio.present ? data.bestQuizRatio.value : this.bestQuizRatio,
      completedAt: data.completedAt.present ? data.completedAt.value : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoryProgressRow(')
          ..write('storyId: $storyId, ')
          ..write('state: $state, ')
          ..write('openedAt: $openedAt, ')
          ..write('lastSentence: $lastSentence, ')
          ..write('completedCount: $completedCount, ')
          ..write('bestQuizRatio: $bestQuizRatio, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storyId, state, openedAt, lastSentence, completedCount, bestQuizRatio, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoryProgressRow &&
          other.storyId == this.storyId &&
          other.state == this.state &&
          other.openedAt == this.openedAt &&
          other.lastSentence == this.lastSentence &&
          other.completedCount == this.completedCount &&
          other.bestQuizRatio == this.bestQuizRatio &&
          other.completedAt == this.completedAt);
}

class StoryProgressCompanion extends UpdateCompanion<StoryProgressRow> {
  final Value<String> storyId;
  final Value<StoryState> state;
  final Value<DateTime?> openedAt;
  final Value<int?> lastSentence;
  final Value<int> completedCount;
  final Value<double?> bestQuizRatio;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const StoryProgressCompanion({
    this.storyId = const Value.absent(),
    this.state = const Value.absent(),
    this.openedAt = const Value.absent(),
    this.lastSentence = const Value.absent(),
    this.completedCount = const Value.absent(),
    this.bestQuizRatio = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoryProgressCompanion.insert({
    required String storyId,
    required StoryState state,
    this.openedAt = const Value.absent(),
    this.lastSentence = const Value.absent(),
    this.completedCount = const Value.absent(),
    this.bestQuizRatio = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       state = Value(state);
  static Insertable<StoryProgressRow> custom({
    Expression<String>? storyId,
    Expression<String>? state,
    Expression<int>? openedAt,
    Expression<int>? lastSentence,
    Expression<int>? completedCount,
    Expression<double>? bestQuizRatio,
    Expression<int>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (state != null) 'state': state,
      if (openedAt != null) 'opened_at': openedAt,
      if (lastSentence != null) 'last_sentence': lastSentence,
      if (completedCount != null) 'completed_count': completedCount,
      if (bestQuizRatio != null) 'best_quiz_ratio': bestQuizRatio,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoryProgressCompanion copyWith({
    Value<String>? storyId,
    Value<StoryState>? state,
    Value<DateTime?>? openedAt,
    Value<int?>? lastSentence,
    Value<int>? completedCount,
    Value<double?>? bestQuizRatio,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return StoryProgressCompanion(
      storyId: storyId ?? this.storyId,
      state: state ?? this.state,
      openedAt: openedAt ?? this.openedAt,
      lastSentence: lastSentence ?? this.lastSentence,
      completedCount: completedCount ?? this.completedCount,
      bestQuizRatio: bestQuizRatio ?? this.bestQuizRatio,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (state.present) {
      map['state'] = Variable<String>($StoryProgressTable.$converterstate.toSql(state.value));
    }
    if (openedAt.present) {
      map['opened_at'] = Variable<int>($StoryProgressTable.$converteropenedAtn.toSql(openedAt.value));
    }
    if (lastSentence.present) {
      map['last_sentence'] = Variable<int>(lastSentence.value);
    }
    if (completedCount.present) {
      map['completed_count'] = Variable<int>(completedCount.value);
    }
    if (bestQuizRatio.present) {
      map['best_quiz_ratio'] = Variable<double>(bestQuizRatio.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>($StoryProgressTable.$convertercompletedAtn.toSql(completedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoryProgressCompanion(')
          ..write('storyId: $storyId, ')
          ..write('state: $state, ')
          ..write('openedAt: $openedAt, ')
          ..write('lastSentence: $lastSentence, ')
          ..write('completedCount: $completedCount, ')
          ..write('bestQuizRatio: $bestQuizRatio, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LexemeStateTable extends LexemeState with TableInfo<$LexemeStateTable, LexemeStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LexemeStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _courseMeta = const VerificationMeta('course');
  @override
  late final GeneratedColumn<String> course = GeneratedColumn<String>(
    'course',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lexemeMeta = const VerificationMeta('lexeme');
  @override
  late final GeneratedColumn<String> lexeme = GeneratedColumn<String>(
    'lexeme',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _boxMeta = const VerificationMeta('box');
  @override
  late final GeneratedColumn<int> box = GeneratedColumn<int>(
    'box',
    aliasedName,
    false,
    check: () => ComparableExpr(box).isBetweenValues(1, 6),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<LocalDay?, String> dueDay = GeneratedColumn<String>(
    'due_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  ).withConverter<LocalDay?>($LexemeStateTable.$converterdueDayn);
  @override
  late final GeneratedColumnWithTypeConverter<LocalDay?, String> lastAskedDay = GeneratedColumn<String>(
    'last_asked_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  ).withConverter<LocalDay?>($LexemeStateTable.$converterlastAskedDayn);
  static const VerificationMeta _tapCountMeta = const VerificationMeta('tapCount');
  @override
  late final GeneratedColumn<int> tapCount = GeneratedColumn<int>(
    'tap_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _wrongCountMeta = const VerificationMeta('wrongCount');
  @override
  late final GeneratedColumn<int> wrongCount = GeneratedColumn<int>(
    'wrong_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _storyIdMeta = const VerificationMeta('storyId');
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sentenceIndexMeta = const VerificationMeta('sentenceIndex');
  @override
  late final GeneratedColumn<int> sentenceIndex = GeneratedColumn<int>(
    'sentence_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tokenIndexMeta = const VerificationMeta('tokenIndex');
  @override
  late final GeneratedColumn<int> tokenIndex = GeneratedColumn<int>(
    'token_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sentenceTextMeta = const VerificationMeta('sentenceText');
  @override
  late final GeneratedColumn<String> sentenceText = GeneratedColumn<String>(
    'sentence_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tokenStartMeta = const VerificationMeta('tokenStart');
  @override
  late final GeneratedColumn<int> tokenStart = GeneratedColumn<int>(
    'token_start',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tokenEndMeta = const VerificationMeta('tokenEnd');
  @override
  late final GeneratedColumn<int> tokenEnd = GeneratedColumn<int>(
    'token_end',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contextGlossMeta = const VerificationMeta('contextGloss');
  @override
  late final GeneratedColumn<String> contextGloss = GeneratedColumn<String>(
    'context_gloss',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lexemeGlossMeta = const VerificationMeta('lexemeGloss');
  @override
  late final GeneratedColumn<String> lexemeGloss = GeneratedColumn<String>(
    'lexeme_gloss',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> firstSeenAt = GeneratedColumn<int>(
    'first_seen_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<DateTime>($LexemeStateTable.$converterfirstSeenAt);
  @override
  List<GeneratedColumn> get $columns => [
    course,
    lexeme,
    box,
    dueDay,
    lastAskedDay,
    tapCount,
    wrongCount,
    storyId,
    sentenceIndex,
    tokenIndex,
    sentenceText,
    tokenStart,
    tokenEnd,
    contextGloss,
    lexemeGloss,
    firstSeenAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lexeme_state';
  @override
  VerificationContext validateIntegrity(Insertable<LexemeStateRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('course')) {
      context.handle(_courseMeta, course.isAcceptableOrUnknown(data['course']!, _courseMeta));
    } else if (isInserting) {
      context.missing(_courseMeta);
    }
    if (data.containsKey('lexeme')) {
      context.handle(_lexemeMeta, lexeme.isAcceptableOrUnknown(data['lexeme']!, _lexemeMeta));
    } else if (isInserting) {
      context.missing(_lexemeMeta);
    }
    if (data.containsKey('box')) {
      context.handle(_boxMeta, box.isAcceptableOrUnknown(data['box']!, _boxMeta));
    } else if (isInserting) {
      context.missing(_boxMeta);
    }
    if (data.containsKey('tap_count')) {
      context.handle(_tapCountMeta, tapCount.isAcceptableOrUnknown(data['tap_count']!, _tapCountMeta));
    }
    if (data.containsKey('wrong_count')) {
      context.handle(_wrongCountMeta, wrongCount.isAcceptableOrUnknown(data['wrong_count']!, _wrongCountMeta));
    }
    if (data.containsKey('story_id')) {
      context.handle(_storyIdMeta, storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta));
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('sentence_index')) {
      context.handle(
        _sentenceIndexMeta,
        sentenceIndex.isAcceptableOrUnknown(data['sentence_index']!, _sentenceIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_sentenceIndexMeta);
    }
    if (data.containsKey('token_index')) {
      context.handle(_tokenIndexMeta, tokenIndex.isAcceptableOrUnknown(data['token_index']!, _tokenIndexMeta));
    } else if (isInserting) {
      context.missing(_tokenIndexMeta);
    }
    if (data.containsKey('sentence_text')) {
      context.handle(_sentenceTextMeta, sentenceText.isAcceptableOrUnknown(data['sentence_text']!, _sentenceTextMeta));
    } else if (isInserting) {
      context.missing(_sentenceTextMeta);
    }
    if (data.containsKey('token_start')) {
      context.handle(_tokenStartMeta, tokenStart.isAcceptableOrUnknown(data['token_start']!, _tokenStartMeta));
    } else if (isInserting) {
      context.missing(_tokenStartMeta);
    }
    if (data.containsKey('token_end')) {
      context.handle(_tokenEndMeta, tokenEnd.isAcceptableOrUnknown(data['token_end']!, _tokenEndMeta));
    } else if (isInserting) {
      context.missing(_tokenEndMeta);
    }
    if (data.containsKey('context_gloss')) {
      context.handle(_contextGlossMeta, contextGloss.isAcceptableOrUnknown(data['context_gloss']!, _contextGlossMeta));
    } else if (isInserting) {
      context.missing(_contextGlossMeta);
    }
    if (data.containsKey('lexeme_gloss')) {
      context.handle(_lexemeGlossMeta, lexemeGloss.isAcceptableOrUnknown(data['lexeme_gloss']!, _lexemeGlossMeta));
    } else if (isInserting) {
      context.missing(_lexemeGlossMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {course, lexeme};
  @override
  LexemeStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LexemeStateRow(
      course: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}course'])!,
      lexeme: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}lexeme'])!,
      box: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}box'])!,
      dueDay: $LexemeStateTable.$converterdueDayn.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}due_day']),
      ),
      lastAskedDay: $LexemeStateTable.$converterlastAskedDayn.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}last_asked_day']),
      ),
      tapCount: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}tap_count'])!,
      wrongCount: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}wrong_count'])!,
      storyId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}story_id'])!,
      sentenceIndex: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sentence_index'])!,
      tokenIndex: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}token_index'])!,
      sentenceText: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sentence_text'])!,
      tokenStart: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}token_start'])!,
      tokenEnd: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}token_end'])!,
      contextGloss: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}context_gloss'])!,
      lexemeGloss: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}lexeme_gloss'])!,
      firstSeenAt: $LexemeStateTable.$converterfirstSeenAt.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}first_seen_at'])!,
      ),
    );
  }

  @override
  $LexemeStateTable createAlias(String alias) {
    return $LexemeStateTable(attachedDatabase, alias);
  }

  static TypeConverter<LocalDay, String> $converterdueDay = const LocalDayConverter();
  static TypeConverter<LocalDay?, String?> $converterdueDayn = NullAwareTypeConverter.wrap($converterdueDay);
  static TypeConverter<LocalDay, String> $converterlastAskedDay = const LocalDayConverter();
  static TypeConverter<LocalDay?, String?> $converterlastAskedDayn = NullAwareTypeConverter.wrap(
    $converterlastAskedDay,
  );
  static TypeConverter<DateTime, int> $converterfirstSeenAt = const MomentConverter();
}

class LexemeStateRow extends DataClass implements Insertable<LexemeStateRow> {
  final String course;
  final String lexeme;

  /// The boxes of `BoxScheduler`, and the one after the last: learned. The numbers stand here because a saved schema
  /// cannot follow a list; database_test.dart holds them to it.
  final int box;

  /// Null when it is learned: then it is not asked any more.
  final LocalDay? dueDay;
  final LocalDay? lastAskedDay;
  final int tapCount;
  final int wrongCount;
  final String storyId;
  final int sentenceIndex;
  final int tokenIndex;
  final String sentenceText;
  final int tokenStart;
  final int tokenEnd;
  final String contextGloss;
  final String lexemeGloss;
  final DateTime firstSeenAt;
  const LexemeStateRow({
    required this.course,
    required this.lexeme,
    required this.box,
    this.dueDay,
    this.lastAskedDay,
    required this.tapCount,
    required this.wrongCount,
    required this.storyId,
    required this.sentenceIndex,
    required this.tokenIndex,
    required this.sentenceText,
    required this.tokenStart,
    required this.tokenEnd,
    required this.contextGloss,
    required this.lexemeGloss,
    required this.firstSeenAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['course'] = Variable<String>(course);
    map['lexeme'] = Variable<String>(lexeme);
    map['box'] = Variable<int>(box);
    if (!nullToAbsent || dueDay != null) {
      map['due_day'] = Variable<String>($LexemeStateTable.$converterdueDayn.toSql(dueDay));
    }
    if (!nullToAbsent || lastAskedDay != null) {
      map['last_asked_day'] = Variable<String>($LexemeStateTable.$converterlastAskedDayn.toSql(lastAskedDay));
    }
    map['tap_count'] = Variable<int>(tapCount);
    map['wrong_count'] = Variable<int>(wrongCount);
    map['story_id'] = Variable<String>(storyId);
    map['sentence_index'] = Variable<int>(sentenceIndex);
    map['token_index'] = Variable<int>(tokenIndex);
    map['sentence_text'] = Variable<String>(sentenceText);
    map['token_start'] = Variable<int>(tokenStart);
    map['token_end'] = Variable<int>(tokenEnd);
    map['context_gloss'] = Variable<String>(contextGloss);
    map['lexeme_gloss'] = Variable<String>(lexemeGloss);
    {
      map['first_seen_at'] = Variable<int>($LexemeStateTable.$converterfirstSeenAt.toSql(firstSeenAt));
    }
    return map;
  }

  LexemeStateCompanion toCompanion(bool nullToAbsent) {
    return LexemeStateCompanion(
      course: Value(course),
      lexeme: Value(lexeme),
      box: Value(box),
      dueDay: dueDay == null && nullToAbsent ? const Value.absent() : Value(dueDay),
      lastAskedDay: lastAskedDay == null && nullToAbsent ? const Value.absent() : Value(lastAskedDay),
      tapCount: Value(tapCount),
      wrongCount: Value(wrongCount),
      storyId: Value(storyId),
      sentenceIndex: Value(sentenceIndex),
      tokenIndex: Value(tokenIndex),
      sentenceText: Value(sentenceText),
      tokenStart: Value(tokenStart),
      tokenEnd: Value(tokenEnd),
      contextGloss: Value(contextGloss),
      lexemeGloss: Value(lexemeGloss),
      firstSeenAt: Value(firstSeenAt),
    );
  }

  factory LexemeStateRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LexemeStateRow(
      course: serializer.fromJson<String>(json['course']),
      lexeme: serializer.fromJson<String>(json['lexeme']),
      box: serializer.fromJson<int>(json['box']),
      dueDay: serializer.fromJson<LocalDay?>(json['dueDay']),
      lastAskedDay: serializer.fromJson<LocalDay?>(json['lastAskedDay']),
      tapCount: serializer.fromJson<int>(json['tapCount']),
      wrongCount: serializer.fromJson<int>(json['wrongCount']),
      storyId: serializer.fromJson<String>(json['storyId']),
      sentenceIndex: serializer.fromJson<int>(json['sentenceIndex']),
      tokenIndex: serializer.fromJson<int>(json['tokenIndex']),
      sentenceText: serializer.fromJson<String>(json['sentenceText']),
      tokenStart: serializer.fromJson<int>(json['tokenStart']),
      tokenEnd: serializer.fromJson<int>(json['tokenEnd']),
      contextGloss: serializer.fromJson<String>(json['contextGloss']),
      lexemeGloss: serializer.fromJson<String>(json['lexemeGloss']),
      firstSeenAt: serializer.fromJson<DateTime>(json['firstSeenAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'course': serializer.toJson<String>(course),
      'lexeme': serializer.toJson<String>(lexeme),
      'box': serializer.toJson<int>(box),
      'dueDay': serializer.toJson<LocalDay?>(dueDay),
      'lastAskedDay': serializer.toJson<LocalDay?>(lastAskedDay),
      'tapCount': serializer.toJson<int>(tapCount),
      'wrongCount': serializer.toJson<int>(wrongCount),
      'storyId': serializer.toJson<String>(storyId),
      'sentenceIndex': serializer.toJson<int>(sentenceIndex),
      'tokenIndex': serializer.toJson<int>(tokenIndex),
      'sentenceText': serializer.toJson<String>(sentenceText),
      'tokenStart': serializer.toJson<int>(tokenStart),
      'tokenEnd': serializer.toJson<int>(tokenEnd),
      'contextGloss': serializer.toJson<String>(contextGloss),
      'lexemeGloss': serializer.toJson<String>(lexemeGloss),
      'firstSeenAt': serializer.toJson<DateTime>(firstSeenAt),
    };
  }

  LexemeStateRow copyWith({
    String? course,
    String? lexeme,
    int? box,
    Value<LocalDay?> dueDay = const Value.absent(),
    Value<LocalDay?> lastAskedDay = const Value.absent(),
    int? tapCount,
    int? wrongCount,
    String? storyId,
    int? sentenceIndex,
    int? tokenIndex,
    String? sentenceText,
    int? tokenStart,
    int? tokenEnd,
    String? contextGloss,
    String? lexemeGloss,
    DateTime? firstSeenAt,
  }) => LexemeStateRow(
    course: course ?? this.course,
    lexeme: lexeme ?? this.lexeme,
    box: box ?? this.box,
    dueDay: dueDay.present ? dueDay.value : this.dueDay,
    lastAskedDay: lastAskedDay.present ? lastAskedDay.value : this.lastAskedDay,
    tapCount: tapCount ?? this.tapCount,
    wrongCount: wrongCount ?? this.wrongCount,
    storyId: storyId ?? this.storyId,
    sentenceIndex: sentenceIndex ?? this.sentenceIndex,
    tokenIndex: tokenIndex ?? this.tokenIndex,
    sentenceText: sentenceText ?? this.sentenceText,
    tokenStart: tokenStart ?? this.tokenStart,
    tokenEnd: tokenEnd ?? this.tokenEnd,
    contextGloss: contextGloss ?? this.contextGloss,
    lexemeGloss: lexemeGloss ?? this.lexemeGloss,
    firstSeenAt: firstSeenAt ?? this.firstSeenAt,
  );
  LexemeStateRow copyWithCompanion(LexemeStateCompanion data) {
    return LexemeStateRow(
      course: data.course.present ? data.course.value : this.course,
      lexeme: data.lexeme.present ? data.lexeme.value : this.lexeme,
      box: data.box.present ? data.box.value : this.box,
      dueDay: data.dueDay.present ? data.dueDay.value : this.dueDay,
      lastAskedDay: data.lastAskedDay.present ? data.lastAskedDay.value : this.lastAskedDay,
      tapCount: data.tapCount.present ? data.tapCount.value : this.tapCount,
      wrongCount: data.wrongCount.present ? data.wrongCount.value : this.wrongCount,
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      sentenceIndex: data.sentenceIndex.present ? data.sentenceIndex.value : this.sentenceIndex,
      tokenIndex: data.tokenIndex.present ? data.tokenIndex.value : this.tokenIndex,
      sentenceText: data.sentenceText.present ? data.sentenceText.value : this.sentenceText,
      tokenStart: data.tokenStart.present ? data.tokenStart.value : this.tokenStart,
      tokenEnd: data.tokenEnd.present ? data.tokenEnd.value : this.tokenEnd,
      contextGloss: data.contextGloss.present ? data.contextGloss.value : this.contextGloss,
      lexemeGloss: data.lexemeGloss.present ? data.lexemeGloss.value : this.lexemeGloss,
      firstSeenAt: data.firstSeenAt.present ? data.firstSeenAt.value : this.firstSeenAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LexemeStateRow(')
          ..write('course: $course, ')
          ..write('lexeme: $lexeme, ')
          ..write('box: $box, ')
          ..write('dueDay: $dueDay, ')
          ..write('lastAskedDay: $lastAskedDay, ')
          ..write('tapCount: $tapCount, ')
          ..write('wrongCount: $wrongCount, ')
          ..write('storyId: $storyId, ')
          ..write('sentenceIndex: $sentenceIndex, ')
          ..write('tokenIndex: $tokenIndex, ')
          ..write('sentenceText: $sentenceText, ')
          ..write('tokenStart: $tokenStart, ')
          ..write('tokenEnd: $tokenEnd, ')
          ..write('contextGloss: $contextGloss, ')
          ..write('lexemeGloss: $lexemeGloss, ')
          ..write('firstSeenAt: $firstSeenAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    course,
    lexeme,
    box,
    dueDay,
    lastAskedDay,
    tapCount,
    wrongCount,
    storyId,
    sentenceIndex,
    tokenIndex,
    sentenceText,
    tokenStart,
    tokenEnd,
    contextGloss,
    lexemeGloss,
    firstSeenAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LexemeStateRow &&
          other.course == this.course &&
          other.lexeme == this.lexeme &&
          other.box == this.box &&
          other.dueDay == this.dueDay &&
          other.lastAskedDay == this.lastAskedDay &&
          other.tapCount == this.tapCount &&
          other.wrongCount == this.wrongCount &&
          other.storyId == this.storyId &&
          other.sentenceIndex == this.sentenceIndex &&
          other.tokenIndex == this.tokenIndex &&
          other.sentenceText == this.sentenceText &&
          other.tokenStart == this.tokenStart &&
          other.tokenEnd == this.tokenEnd &&
          other.contextGloss == this.contextGloss &&
          other.lexemeGloss == this.lexemeGloss &&
          other.firstSeenAt == this.firstSeenAt);
}

class LexemeStateCompanion extends UpdateCompanion<LexemeStateRow> {
  final Value<String> course;
  final Value<String> lexeme;
  final Value<int> box;
  final Value<LocalDay?> dueDay;
  final Value<LocalDay?> lastAskedDay;
  final Value<int> tapCount;
  final Value<int> wrongCount;
  final Value<String> storyId;
  final Value<int> sentenceIndex;
  final Value<int> tokenIndex;
  final Value<String> sentenceText;
  final Value<int> tokenStart;
  final Value<int> tokenEnd;
  final Value<String> contextGloss;
  final Value<String> lexemeGloss;
  final Value<DateTime> firstSeenAt;
  final Value<int> rowid;
  const LexemeStateCompanion({
    this.course = const Value.absent(),
    this.lexeme = const Value.absent(),
    this.box = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.lastAskedDay = const Value.absent(),
    this.tapCount = const Value.absent(),
    this.wrongCount = const Value.absent(),
    this.storyId = const Value.absent(),
    this.sentenceIndex = const Value.absent(),
    this.tokenIndex = const Value.absent(),
    this.sentenceText = const Value.absent(),
    this.tokenStart = const Value.absent(),
    this.tokenEnd = const Value.absent(),
    this.contextGloss = const Value.absent(),
    this.lexemeGloss = const Value.absent(),
    this.firstSeenAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LexemeStateCompanion.insert({
    required String course,
    required String lexeme,
    required int box,
    this.dueDay = const Value.absent(),
    this.lastAskedDay = const Value.absent(),
    this.tapCount = const Value.absent(),
    this.wrongCount = const Value.absent(),
    required String storyId,
    required int sentenceIndex,
    required int tokenIndex,
    required String sentenceText,
    required int tokenStart,
    required int tokenEnd,
    required String contextGloss,
    required String lexemeGloss,
    required DateTime firstSeenAt,
    this.rowid = const Value.absent(),
  }) : course = Value(course),
       lexeme = Value(lexeme),
       box = Value(box),
       storyId = Value(storyId),
       sentenceIndex = Value(sentenceIndex),
       tokenIndex = Value(tokenIndex),
       sentenceText = Value(sentenceText),
       tokenStart = Value(tokenStart),
       tokenEnd = Value(tokenEnd),
       contextGloss = Value(contextGloss),
       lexemeGloss = Value(lexemeGloss),
       firstSeenAt = Value(firstSeenAt);
  static Insertable<LexemeStateRow> custom({
    Expression<String>? course,
    Expression<String>? lexeme,
    Expression<int>? box,
    Expression<String>? dueDay,
    Expression<String>? lastAskedDay,
    Expression<int>? tapCount,
    Expression<int>? wrongCount,
    Expression<String>? storyId,
    Expression<int>? sentenceIndex,
    Expression<int>? tokenIndex,
    Expression<String>? sentenceText,
    Expression<int>? tokenStart,
    Expression<int>? tokenEnd,
    Expression<String>? contextGloss,
    Expression<String>? lexemeGloss,
    Expression<int>? firstSeenAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (course != null) 'course': course,
      if (lexeme != null) 'lexeme': lexeme,
      if (box != null) 'box': box,
      if (dueDay != null) 'due_day': dueDay,
      if (lastAskedDay != null) 'last_asked_day': lastAskedDay,
      if (tapCount != null) 'tap_count': tapCount,
      if (wrongCount != null) 'wrong_count': wrongCount,
      if (storyId != null) 'story_id': storyId,
      if (sentenceIndex != null) 'sentence_index': sentenceIndex,
      if (tokenIndex != null) 'token_index': tokenIndex,
      if (sentenceText != null) 'sentence_text': sentenceText,
      if (tokenStart != null) 'token_start': tokenStart,
      if (tokenEnd != null) 'token_end': tokenEnd,
      if (contextGloss != null) 'context_gloss': contextGloss,
      if (lexemeGloss != null) 'lexeme_gloss': lexemeGloss,
      if (firstSeenAt != null) 'first_seen_at': firstSeenAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LexemeStateCompanion copyWith({
    Value<String>? course,
    Value<String>? lexeme,
    Value<int>? box,
    Value<LocalDay?>? dueDay,
    Value<LocalDay?>? lastAskedDay,
    Value<int>? tapCount,
    Value<int>? wrongCount,
    Value<String>? storyId,
    Value<int>? sentenceIndex,
    Value<int>? tokenIndex,
    Value<String>? sentenceText,
    Value<int>? tokenStart,
    Value<int>? tokenEnd,
    Value<String>? contextGloss,
    Value<String>? lexemeGloss,
    Value<DateTime>? firstSeenAt,
    Value<int>? rowid,
  }) {
    return LexemeStateCompanion(
      course: course ?? this.course,
      lexeme: lexeme ?? this.lexeme,
      box: box ?? this.box,
      dueDay: dueDay ?? this.dueDay,
      lastAskedDay: lastAskedDay ?? this.lastAskedDay,
      tapCount: tapCount ?? this.tapCount,
      wrongCount: wrongCount ?? this.wrongCount,
      storyId: storyId ?? this.storyId,
      sentenceIndex: sentenceIndex ?? this.sentenceIndex,
      tokenIndex: tokenIndex ?? this.tokenIndex,
      sentenceText: sentenceText ?? this.sentenceText,
      tokenStart: tokenStart ?? this.tokenStart,
      tokenEnd: tokenEnd ?? this.tokenEnd,
      contextGloss: contextGloss ?? this.contextGloss,
      lexemeGloss: lexemeGloss ?? this.lexemeGloss,
      firstSeenAt: firstSeenAt ?? this.firstSeenAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (course.present) {
      map['course'] = Variable<String>(course.value);
    }
    if (lexeme.present) {
      map['lexeme'] = Variable<String>(lexeme.value);
    }
    if (box.present) {
      map['box'] = Variable<int>(box.value);
    }
    if (dueDay.present) {
      map['due_day'] = Variable<String>($LexemeStateTable.$converterdueDayn.toSql(dueDay.value));
    }
    if (lastAskedDay.present) {
      map['last_asked_day'] = Variable<String>($LexemeStateTable.$converterlastAskedDayn.toSql(lastAskedDay.value));
    }
    if (tapCount.present) {
      map['tap_count'] = Variable<int>(tapCount.value);
    }
    if (wrongCount.present) {
      map['wrong_count'] = Variable<int>(wrongCount.value);
    }
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (sentenceIndex.present) {
      map['sentence_index'] = Variable<int>(sentenceIndex.value);
    }
    if (tokenIndex.present) {
      map['token_index'] = Variable<int>(tokenIndex.value);
    }
    if (sentenceText.present) {
      map['sentence_text'] = Variable<String>(sentenceText.value);
    }
    if (tokenStart.present) {
      map['token_start'] = Variable<int>(tokenStart.value);
    }
    if (tokenEnd.present) {
      map['token_end'] = Variable<int>(tokenEnd.value);
    }
    if (contextGloss.present) {
      map['context_gloss'] = Variable<String>(contextGloss.value);
    }
    if (lexemeGloss.present) {
      map['lexeme_gloss'] = Variable<String>(lexemeGloss.value);
    }
    if (firstSeenAt.present) {
      map['first_seen_at'] = Variable<int>($LexemeStateTable.$converterfirstSeenAt.toSql(firstSeenAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LexemeStateCompanion(')
          ..write('course: $course, ')
          ..write('lexeme: $lexeme, ')
          ..write('box: $box, ')
          ..write('dueDay: $dueDay, ')
          ..write('lastAskedDay: $lastAskedDay, ')
          ..write('tapCount: $tapCount, ')
          ..write('wrongCount: $wrongCount, ')
          ..write('storyId: $storyId, ')
          ..write('sentenceIndex: $sentenceIndex, ')
          ..write('tokenIndex: $tokenIndex, ')
          ..write('sentenceText: $sentenceText, ')
          ..write('tokenStart: $tokenStart, ')
          ..write('tokenEnd: $tokenEnd, ')
          ..write('contextGloss: $contextGloss, ')
          ..write('lexemeGloss: $lexemeGloss, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DailyActivityTable extends DailyActivity with TableInfo<$DailyActivityTable, DailyActivityRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyActivityTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<LocalDay, String> localDay = GeneratedColumn<String>(
    'local_day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<LocalDay>($DailyActivityTable.$converterlocalDay);
  static const VerificationMeta _activeSecondsMeta = const VerificationMeta('activeSeconds');
  @override
  late final GeneratedColumn<int> activeSeconds = GeneratedColumn<int>(
    'active_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _storiesCompletedMeta = const VerificationMeta('storiesCompleted');
  @override
  late final GeneratedColumn<int> storiesCompleted = GeneratedColumn<int>(
    'stories_completed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _reviewsDoneMeta = const VerificationMeta('reviewsDone');
  @override
  late final GeneratedColumn<int> reviewsDone = GeneratedColumn<int>(
    'reviews_done',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [localDay, activeSeconds, storiesCompleted, reviewsDone];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_activity';
  @override
  VerificationContext validateIntegrity(Insertable<DailyActivityRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('active_seconds')) {
      context.handle(
        _activeSecondsMeta,
        activeSeconds.isAcceptableOrUnknown(data['active_seconds']!, _activeSecondsMeta),
      );
    }
    if (data.containsKey('stories_completed')) {
      context.handle(
        _storiesCompletedMeta,
        storiesCompleted.isAcceptableOrUnknown(data['stories_completed']!, _storiesCompletedMeta),
      );
    }
    if (data.containsKey('reviews_done')) {
      context.handle(_reviewsDoneMeta, reviewsDone.isAcceptableOrUnknown(data['reviews_done']!, _reviewsDoneMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localDay};
  @override
  DailyActivityRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyActivityRow(
      localDay: $DailyActivityTable.$converterlocalDay.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}local_day'])!,
      ),
      activeSeconds: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}active_seconds'])!,
      storiesCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stories_completed'],
      )!,
      reviewsDone: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}reviews_done'])!,
    );
  }

  @override
  $DailyActivityTable createAlias(String alias) {
    return $DailyActivityTable(attachedDatabase, alias);
  }

  static TypeConverter<LocalDay, String> $converterlocalDay = const LocalDayConverter();
}

class DailyActivityRow extends DataClass implements Insertable<DailyActivityRow> {
  final LocalDay localDay;
  final int activeSeconds;
  final int storiesCompleted;
  final int reviewsDone;
  const DailyActivityRow({
    required this.localDay,
    required this.activeSeconds,
    required this.storiesCompleted,
    required this.reviewsDone,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['local_day'] = Variable<String>($DailyActivityTable.$converterlocalDay.toSql(localDay));
    }
    map['active_seconds'] = Variable<int>(activeSeconds);
    map['stories_completed'] = Variable<int>(storiesCompleted);
    map['reviews_done'] = Variable<int>(reviewsDone);
    return map;
  }

  DailyActivityCompanion toCompanion(bool nullToAbsent) {
    return DailyActivityCompanion(
      localDay: Value(localDay),
      activeSeconds: Value(activeSeconds),
      storiesCompleted: Value(storiesCompleted),
      reviewsDone: Value(reviewsDone),
    );
  }

  factory DailyActivityRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyActivityRow(
      localDay: serializer.fromJson<LocalDay>(json['localDay']),
      activeSeconds: serializer.fromJson<int>(json['activeSeconds']),
      storiesCompleted: serializer.fromJson<int>(json['storiesCompleted']),
      reviewsDone: serializer.fromJson<int>(json['reviewsDone']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localDay': serializer.toJson<LocalDay>(localDay),
      'activeSeconds': serializer.toJson<int>(activeSeconds),
      'storiesCompleted': serializer.toJson<int>(storiesCompleted),
      'reviewsDone': serializer.toJson<int>(reviewsDone),
    };
  }

  DailyActivityRow copyWith({LocalDay? localDay, int? activeSeconds, int? storiesCompleted, int? reviewsDone}) =>
      DailyActivityRow(
        localDay: localDay ?? this.localDay,
        activeSeconds: activeSeconds ?? this.activeSeconds,
        storiesCompleted: storiesCompleted ?? this.storiesCompleted,
        reviewsDone: reviewsDone ?? this.reviewsDone,
      );
  DailyActivityRow copyWithCompanion(DailyActivityCompanion data) {
    return DailyActivityRow(
      localDay: data.localDay.present ? data.localDay.value : this.localDay,
      activeSeconds: data.activeSeconds.present ? data.activeSeconds.value : this.activeSeconds,
      storiesCompleted: data.storiesCompleted.present ? data.storiesCompleted.value : this.storiesCompleted,
      reviewsDone: data.reviewsDone.present ? data.reviewsDone.value : this.reviewsDone,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyActivityRow(')
          ..write('localDay: $localDay, ')
          ..write('activeSeconds: $activeSeconds, ')
          ..write('storiesCompleted: $storiesCompleted, ')
          ..write('reviewsDone: $reviewsDone')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(localDay, activeSeconds, storiesCompleted, reviewsDone);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyActivityRow &&
          other.localDay == this.localDay &&
          other.activeSeconds == this.activeSeconds &&
          other.storiesCompleted == this.storiesCompleted &&
          other.reviewsDone == this.reviewsDone);
}

class DailyActivityCompanion extends UpdateCompanion<DailyActivityRow> {
  final Value<LocalDay> localDay;
  final Value<int> activeSeconds;
  final Value<int> storiesCompleted;
  final Value<int> reviewsDone;
  final Value<int> rowid;
  const DailyActivityCompanion({
    this.localDay = const Value.absent(),
    this.activeSeconds = const Value.absent(),
    this.storiesCompleted = const Value.absent(),
    this.reviewsDone = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyActivityCompanion.insert({
    required LocalDay localDay,
    this.activeSeconds = const Value.absent(),
    this.storiesCompleted = const Value.absent(),
    this.reviewsDone = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : localDay = Value(localDay);
  static Insertable<DailyActivityRow> custom({
    Expression<String>? localDay,
    Expression<int>? activeSeconds,
    Expression<int>? storiesCompleted,
    Expression<int>? reviewsDone,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localDay != null) 'local_day': localDay,
      if (activeSeconds != null) 'active_seconds': activeSeconds,
      if (storiesCompleted != null) 'stories_completed': storiesCompleted,
      if (reviewsDone != null) 'reviews_done': reviewsDone,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyActivityCompanion copyWith({
    Value<LocalDay>? localDay,
    Value<int>? activeSeconds,
    Value<int>? storiesCompleted,
    Value<int>? reviewsDone,
    Value<int>? rowid,
  }) {
    return DailyActivityCompanion(
      localDay: localDay ?? this.localDay,
      activeSeconds: activeSeconds ?? this.activeSeconds,
      storiesCompleted: storiesCompleted ?? this.storiesCompleted,
      reviewsDone: reviewsDone ?? this.reviewsDone,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localDay.present) {
      map['local_day'] = Variable<String>($DailyActivityTable.$converterlocalDay.toSql(localDay.value));
    }
    if (activeSeconds.present) {
      map['active_seconds'] = Variable<int>(activeSeconds.value);
    }
    if (storiesCompleted.present) {
      map['stories_completed'] = Variable<int>(storiesCompleted.value);
    }
    if (reviewsDone.present) {
      map['reviews_done'] = Variable<int>(reviewsDone.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyActivityCompanion(')
          ..write('localDay: $localDay, ')
          ..write('activeSeconds: $activeSeconds, ')
          ..write('storiesCompleted: $storiesCompleted, ')
          ..write('reviewsDone: $reviewsDone, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemoteConfigStateTable extends RemoteConfigState with TableInfo<$RemoteConfigStateTable, RemoteConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemoteConfigStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => id.equals(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> fetchedAt = GeneratedColumn<int>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<DateTime>($RemoteConfigStateTable.$converterfetchedAt);
  @override
  List<GeneratedColumn> get $columns => [id, body, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'remote_config_state';
  @override
  VerificationContext validateIntegrity(Insertable<RemoteConfigRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RemoteConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemoteConfigRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      fetchedAt: $RemoteConfigStateTable.$converterfetchedAt.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}fetched_at'])!,
      ),
    );
  }

  @override
  $RemoteConfigStateTable createAlias(String alias) {
    return $RemoteConfigStateTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterfetchedAt = const MomentConverter();
}

class RemoteConfigRow extends DataClass implements Insertable<RemoteConfigRow> {
  final int id;

  /// As it came. It is read when it is needed: another version of the app may expect something else of it.
  final String body;
  final DateTime fetchedAt;
  const RemoteConfigRow({required this.id, required this.body, required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['body'] = Variable<String>(body);
    {
      map['fetched_at'] = Variable<int>($RemoteConfigStateTable.$converterfetchedAt.toSql(fetchedAt));
    }
    return map;
  }

  RemoteConfigStateCompanion toCompanion(bool nullToAbsent) {
    return RemoteConfigStateCompanion(id: Value(id), body: Value(body), fetchedAt: Value(fetchedAt));
  }

  factory RemoteConfigRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemoteConfigRow(
      id: serializer.fromJson<int>(json['id']),
      body: serializer.fromJson<String>(json['body']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'body': serializer.toJson<String>(body),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  RemoteConfigRow copyWith({int? id, String? body, DateTime? fetchedAt}) =>
      RemoteConfigRow(id: id ?? this.id, body: body ?? this.body, fetchedAt: fetchedAt ?? this.fetchedAt);
  RemoteConfigRow copyWithCompanion(RemoteConfigStateCompanion data) {
    return RemoteConfigRow(
      id: data.id.present ? data.id.value : this.id,
      body: data.body.present ? data.body.value : this.body,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemoteConfigRow(')
          ..write('id: $id, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, body, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemoteConfigRow && other.id == this.id && other.body == this.body && other.fetchedAt == this.fetchedAt);
}

class RemoteConfigStateCompanion extends UpdateCompanion<RemoteConfigRow> {
  final Value<int> id;
  final Value<String> body;
  final Value<DateTime> fetchedAt;
  const RemoteConfigStateCompanion({
    this.id = const Value.absent(),
    this.body = const Value.absent(),
    this.fetchedAt = const Value.absent(),
  });
  RemoteConfigStateCompanion.insert({this.id = const Value.absent(), required String body, required DateTime fetchedAt})
    : body = Value(body),
      fetchedAt = Value(fetchedAt);
  static Insertable<RemoteConfigRow> custom({
    Expression<int>? id,
    Expression<String>? body,
    Expression<int>? fetchedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (body != null) 'body': body,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
    });
  }

  RemoteConfigStateCompanion copyWith({Value<int>? id, Value<String>? body, Value<DateTime>? fetchedAt}) {
    return RemoteConfigStateCompanion(
      id: id ?? this.id,
      body: body ?? this.body,
      fetchedAt: fetchedAt ?? this.fetchedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>($RemoteConfigStateTable.$converterfetchedAt.toSql(fetchedAt.value));
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemoteConfigStateCompanion(')
          ..write('id: $id, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }
}

class $LastInterstitialTable extends LastInterstitial with TableInfo<$LastInterstitialTable, LastInterstitialRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LastInterstitialTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => id.equals(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> shownAt = GeneratedColumn<int>(
    'shown_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<DateTime>($LastInterstitialTable.$convertershownAt);
  static const VerificationMeta _storiesFinishedMeta = const VerificationMeta('storiesFinished');
  @override
  late final GeneratedColumn<int> storiesFinished = GeneratedColumn<int>(
    'stories_finished',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, shownAt, storiesFinished];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'last_interstitial';
  @override
  VerificationContext validateIntegrity(Insertable<LastInterstitialRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('stories_finished')) {
      context.handle(
        _storiesFinishedMeta,
        storiesFinished.isAcceptableOrUnknown(data['stories_finished']!, _storiesFinishedMeta),
      );
    } else if (isInserting) {
      context.missing(_storiesFinishedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LastInterstitialRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LastInterstitialRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      shownAt: $LastInterstitialTable.$convertershownAt.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}shown_at'])!,
      ),
      storiesFinished: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}stories_finished'])!,
    );
  }

  @override
  $LastInterstitialTable createAlias(String alias) {
    return $LastInterstitialTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertershownAt = const MomentConverter();
}

class LastInterstitialRow extends DataClass implements Insertable<LastInterstitialRow> {
  final int id;
  final DateTime shownAt;

  /// How often a story had been finished by then.
  final int storiesFinished;
  const LastInterstitialRow({required this.id, required this.shownAt, required this.storiesFinished});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    {
      map['shown_at'] = Variable<int>($LastInterstitialTable.$convertershownAt.toSql(shownAt));
    }
    map['stories_finished'] = Variable<int>(storiesFinished);
    return map;
  }

  LastInterstitialCompanion toCompanion(bool nullToAbsent) {
    return LastInterstitialCompanion(id: Value(id), shownAt: Value(shownAt), storiesFinished: Value(storiesFinished));
  }

  factory LastInterstitialRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LastInterstitialRow(
      id: serializer.fromJson<int>(json['id']),
      shownAt: serializer.fromJson<DateTime>(json['shownAt']),
      storiesFinished: serializer.fromJson<int>(json['storiesFinished']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'shownAt': serializer.toJson<DateTime>(shownAt),
      'storiesFinished': serializer.toJson<int>(storiesFinished),
    };
  }

  LastInterstitialRow copyWith({int? id, DateTime? shownAt, int? storiesFinished}) => LastInterstitialRow(
    id: id ?? this.id,
    shownAt: shownAt ?? this.shownAt,
    storiesFinished: storiesFinished ?? this.storiesFinished,
  );
  LastInterstitialRow copyWithCompanion(LastInterstitialCompanion data) {
    return LastInterstitialRow(
      id: data.id.present ? data.id.value : this.id,
      shownAt: data.shownAt.present ? data.shownAt.value : this.shownAt,
      storiesFinished: data.storiesFinished.present ? data.storiesFinished.value : this.storiesFinished,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LastInterstitialRow(')
          ..write('id: $id, ')
          ..write('shownAt: $shownAt, ')
          ..write('storiesFinished: $storiesFinished')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, shownAt, storiesFinished);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LastInterstitialRow &&
          other.id == this.id &&
          other.shownAt == this.shownAt &&
          other.storiesFinished == this.storiesFinished);
}

class LastInterstitialCompanion extends UpdateCompanion<LastInterstitialRow> {
  final Value<int> id;
  final Value<DateTime> shownAt;
  final Value<int> storiesFinished;
  const LastInterstitialCompanion({
    this.id = const Value.absent(),
    this.shownAt = const Value.absent(),
    this.storiesFinished = const Value.absent(),
  });
  LastInterstitialCompanion.insert({
    this.id = const Value.absent(),
    required DateTime shownAt,
    required int storiesFinished,
  }) : shownAt = Value(shownAt),
       storiesFinished = Value(storiesFinished);
  static Insertable<LastInterstitialRow> custom({
    Expression<int>? id,
    Expression<int>? shownAt,
    Expression<int>? storiesFinished,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (shownAt != null) 'shown_at': shownAt,
      if (storiesFinished != null) 'stories_finished': storiesFinished,
    });
  }

  LastInterstitialCompanion copyWith({Value<int>? id, Value<DateTime>? shownAt, Value<int>? storiesFinished}) {
    return LastInterstitialCompanion(
      id: id ?? this.id,
      shownAt: shownAt ?? this.shownAt,
      storiesFinished: storiesFinished ?? this.storiesFinished,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (shownAt.present) {
      map['shown_at'] = Variable<int>($LastInterstitialTable.$convertershownAt.toSql(shownAt.value));
    }
    if (storiesFinished.present) {
      map['stories_finished'] = Variable<int>(storiesFinished.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LastInterstitialCompanion(')
          ..write('id: $id, ')
          ..write('shownAt: $shownAt, ')
          ..write('storiesFinished: $storiesFinished')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<SettingRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(key: serializer.fromJson<String>(json['key']), value: serializer.fromJson<String>(json['value']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'key': serializer.toJson<String>(key), 'value': serializer.toJson<String>(value)};
  }

  SettingRow copyWith({String? key, String? value}) => SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SettingRow && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({required String key, required String value, this.rowid = const Value.absent()})
    : key = Value(key),
      value = Value(value);
  static Insertable<SettingRow> custom({Expression<String>? key, Expression<String>? value, Expression<int>? rowid}) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(key: key ?? this.key, value: value ?? this.value, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $EventsTable events = $EventsTable(this);
  late final Trigger eventsAreNotChanged = Trigger(
    'CREATE TRIGGER events_are_not_changed BEFORE UPDATE ON events BEGIN SELECT RAISE (ABORT, \'an event is never changed\'); END',
    'events_are_not_changed',
  );
  late final Trigger eventsAreNotDeleted = Trigger(
    'CREATE TRIGGER events_are_not_deleted BEFORE DELETE ON events BEGIN SELECT RAISE (ABORT, \'an event is never deleted\'); END',
    'events_are_not_deleted',
  );
  late final $CatalogStateTable catalogState = $CatalogStateTable(this);
  late final $CatalogFilesTable catalogFiles = $CatalogFilesTable(this);
  late final $LevelsTable levels = $LevelsTable(this);
  late final $VoicesTable voices = $VoicesTable(this);
  late final $UnitsTable units = $UnitsTable(this);
  late final $StoriesTable stories = $StoriesTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $StoryProgressTable storyProgress = $StoryProgressTable(this);
  late final $LexemeStateTable lexemeState = $LexemeStateTable(this);
  late final $DailyActivityTable dailyActivity = $DailyActivityTable(this);
  late final $RemoteConfigStateTable remoteConfigState = $RemoteConfigStateTable(this);
  late final $LastInterstitialTable lastInterstitial = $LastInterstitialTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final Index eventsByType = Index('events_by_type', 'CREATE INDEX events_by_type ON events (type)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    events,
    eventsAreNotChanged,
    eventsAreNotDeleted,
    catalogState,
    catalogFiles,
    levels,
    voices,
    units,
    stories,
    downloads,
    storyProgress,
    lexemeState,
    dailyActivity,
    remoteConfigState,
    lastInterstitial,
    settings,
    eventsByType,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName('events', limitUpdateKind: UpdateKind.update),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName('events', limitUpdateKind: UpdateKind.delete),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName('units', limitUpdateKind: UpdateKind.delete),
      result: [TableUpdate('stories', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$EventsTableCreateCompanionBuilder = EventsCompanion Function({
  Value<int> id,
  required String uuid,
  required EventType type,
  required String course,
  Value<String?> storyId,
  required Map<String, Object?> payload,
  required DateTime occurredAt,
  required LocalDay localDay,
  required int appBuild,
});
typedef $$EventsTableUpdateCompanionBuilder = EventsCompanion Function({
  Value<int> id,
  Value<String> uuid,
  Value<EventType> type,
  Value<String> course,
  Value<String?> storyId,
  Value<Map<String, Object?>> payload,
  Value<DateTime> occurredAt,
  Value<LocalDay> localDay,
  Value<int> appBuild,
});

class $$EventsTableFilterComposer extends Composer<_$AppDatabase, $EventsTable> {
  $$EventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get uuid => $composableBuilder(column: $table.uuid, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<EventType, EventType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Map<String, Object?>, Map<String, Object>, String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get occurredAt =>
      $composableBuilder(column: $table.occurredAt, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<LocalDay, LocalDay, String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<int> get appBuild =>
      $composableBuilder(column: $table.appBuild, builder: (column) => ColumnFilters(column));
}

class $$EventsTableOrderingComposer extends Composer<_$AppDatabase, $EventsTable> {
  $$EventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get occurredAt =>
      $composableBuilder(column: $table.occurredAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get appBuild =>
      $composableBuilder(column: $table.appBuild, builder: (column) => ColumnOrderings(column));
}

class $$EventsTableAnnotationComposer extends Composer<_$AppDatabase, $EventsTable> {
  $$EventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uuid => $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumnWithTypeConverter<EventType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get storyId => $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Map<String, Object?>, String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get occurredAt =>
      $composableBuilder(column: $table.occurredAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LocalDay, String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => column);

  GeneratedColumn<int> get appBuild => $composableBuilder(column: $table.appBuild, builder: (column) => column);
}

class $$EventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventsTable,
          EventRow,
          $$EventsTableFilterComposer,
          $$EventsTableOrderingComposer,
          $$EventsTableAnnotationComposer,
          $$EventsTableCreateCompanionBuilder,
          $$EventsTableUpdateCompanionBuilder,
          (EventRow, BaseReferences<_$AppDatabase, $EventsTable, EventRow>),
          EventRow,
          PrefetchHooks Function()
        > {
  $$EventsTableTableManager(_$AppDatabase db, $EventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$EventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$EventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$EventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> uuid = const Value.absent(),
                Value<EventType> type = const Value.absent(),
                Value<String> course = const Value.absent(),
                Value<String?> storyId = const Value.absent(),
                Value<Map<String, Object?>> payload = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<LocalDay> localDay = const Value.absent(),
                Value<int> appBuild = const Value.absent(),
              }) => EventsCompanion(
                id: id,
                uuid: uuid,
                type: type,
                course: course,
                storyId: storyId,
                payload: payload,
                occurredAt: occurredAt,
                localDay: localDay,
                appBuild: appBuild,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String uuid,
                required EventType type,
                required String course,
                Value<String?> storyId = const Value.absent(),
                required Map<String, Object?> payload,
                required DateTime occurredAt,
                required LocalDay localDay,
                required int appBuild,
              }) => EventsCompanion.insert(
                id: id,
                uuid: uuid,
                type: type,
                course: course,
                storyId: storyId,
                payload: payload,
                occurredAt: occurredAt,
                localDay: localDay,
                appBuild: appBuild,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventsTable, EventRow>(table),
                  BaseReferences<_$AppDatabase, $EventsTable, EventRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventsTable,
      EventRow,
      $$EventsTableFilterComposer,
      $$EventsTableOrderingComposer,
      $$EventsTableAnnotationComposer,
      $$EventsTableCreateCompanionBuilder,
      $$EventsTableUpdateCompanionBuilder,
      (EventRow, BaseReferences<_$AppDatabase, $EventsTable, EventRow>),
      EventRow,
      PrefetchHooks Function()
    >;
typedef $$CatalogStateTableCreateCompanionBuilder = CatalogStateCompanion Function({
  required String course,
  required int version,
  required String learningLanguage,
  required String manifestSha256,
  required DateTime fetchedAt,
  Value<int> rowid,
});
typedef $$CatalogStateTableUpdateCompanionBuilder = CatalogStateCompanion Function({
  Value<String> course,
  Value<int> version,
  Value<String> learningLanguage,
  Value<String> manifestSha256,
  Value<DateTime> fetchedAt,
  Value<int> rowid,
});

class $$CatalogStateTableFilterComposer extends Composer<_$AppDatabase, $CatalogStateTable> {
  $$CatalogStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get learningLanguage =>
      $composableBuilder(column: $table.learningLanguage, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manifestSha256 =>
      $composableBuilder(column: $table.manifestSha256, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$CatalogStateTableOrderingComposer extends Composer<_$AppDatabase, $CatalogStateTable> {
  $$CatalogStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get learningLanguage =>
      $composableBuilder(column: $table.learningLanguage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manifestSha256 =>
      $composableBuilder(column: $table.manifestSha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnOrderings(column));
}

class $$CatalogStateTableAnnotationComposer extends Composer<_$AppDatabase, $CatalogStateTable> {
  $$CatalogStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<int> get version => $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get learningLanguage =>
      $composableBuilder(column: $table.learningLanguage, builder: (column) => column);

  GeneratedColumn<String> get manifestSha256 =>
      $composableBuilder(column: $table.manifestSha256, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$CatalogStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CatalogStateTable,
          CatalogStateRow,
          $$CatalogStateTableFilterComposer,
          $$CatalogStateTableOrderingComposer,
          $$CatalogStateTableAnnotationComposer,
          $$CatalogStateTableCreateCompanionBuilder,
          $$CatalogStateTableUpdateCompanionBuilder,
          (CatalogStateRow, BaseReferences<_$AppDatabase, $CatalogStateTable, CatalogStateRow>),
          CatalogStateRow,
          PrefetchHooks Function()
        > {
  $$CatalogStateTableTableManager(_$AppDatabase db, $CatalogStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CatalogStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CatalogStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CatalogStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> course = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> learningLanguage = const Value.absent(),
                Value<String> manifestSha256 = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatalogStateCompanion(
                course: course,
                version: version,
                learningLanguage: learningLanguage,
                manifestSha256: manifestSha256,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String course,
                required int version,
                required String learningLanguage,
                required String manifestSha256,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => CatalogStateCompanion.insert(
                course: course,
                version: version,
                learningLanguage: learningLanguage,
                manifestSha256: manifestSha256,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CatalogStateTable, CatalogStateRow>(table),
                  BaseReferences<_$AppDatabase, $CatalogStateTable, CatalogStateRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatalogStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CatalogStateTable,
      CatalogStateRow,
      $$CatalogStateTableFilterComposer,
      $$CatalogStateTableOrderingComposer,
      $$CatalogStateTableAnnotationComposer,
      $$CatalogStateTableCreateCompanionBuilder,
      $$CatalogStateTableUpdateCompanionBuilder,
      (CatalogStateRow, BaseReferences<_$AppDatabase, $CatalogStateTable, CatalogStateRow>),
      CatalogStateRow,
      PrefetchHooks Function()
    >;
typedef $$CatalogFilesTableCreateCompanionBuilder = CatalogFilesCompanion Function({
  required String course,
  required Uint8List body,
  Value<int> rowid,
});
typedef $$CatalogFilesTableUpdateCompanionBuilder = CatalogFilesCompanion Function({
  Value<String> course,
  Value<Uint8List> body,
  Value<int> rowid,
});

class $$CatalogFilesTableFilterComposer extends Composer<_$AppDatabase, $CatalogFilesTable> {
  $$CatalogFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));
}

class $$CatalogFilesTableOrderingComposer extends Composer<_$AppDatabase, $CatalogFilesTable> {
  $$CatalogFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));
}

class $$CatalogFilesTableAnnotationComposer extends Composer<_$AppDatabase, $CatalogFilesTable> {
  $$CatalogFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<Uint8List> get body => $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$CatalogFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CatalogFilesTable,
          CatalogFileRow,
          $$CatalogFilesTableFilterComposer,
          $$CatalogFilesTableOrderingComposer,
          $$CatalogFilesTableAnnotationComposer,
          $$CatalogFilesTableCreateCompanionBuilder,
          $$CatalogFilesTableUpdateCompanionBuilder,
          (CatalogFileRow, BaseReferences<_$AppDatabase, $CatalogFilesTable, CatalogFileRow>),
          CatalogFileRow,
          PrefetchHooks Function()
        > {
  $$CatalogFilesTableTableManager(_$AppDatabase db, $CatalogFilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CatalogFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CatalogFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CatalogFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> course = const Value.absent(),
            Value<Uint8List> body = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => CatalogFilesCompanion(course: course, body: body, rowid: rowid),
          createCompanionCallback: ({
            required String course,
            required Uint8List body,
            Value<int> rowid = const Value.absent(),
          }) => CatalogFilesCompanion.insert(course: course, body: body, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CatalogFilesTable, CatalogFileRow>(table),
                  BaseReferences<_$AppDatabase, $CatalogFilesTable, CatalogFileRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatalogFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CatalogFilesTable,
      CatalogFileRow,
      $$CatalogFilesTableFilterComposer,
      $$CatalogFilesTableOrderingComposer,
      $$CatalogFilesTableAnnotationComposer,
      $$CatalogFilesTableCreateCompanionBuilder,
      $$CatalogFilesTableUpdateCompanionBuilder,
      (CatalogFileRow, BaseReferences<_$AppDatabase, $CatalogFilesTable, CatalogFileRow>),
      CatalogFileRow,
      PrefetchHooks Function()
    >;
typedef $$LevelsTableCreateCompanionBuilder = LevelsCompanion Function({
  required String course,
  required String code,
  required int sortOrder,
  required String title,
  required String description,
  required String sample,
  Value<int> rowid,
});
typedef $$LevelsTableUpdateCompanionBuilder = LevelsCompanion Function({
  Value<String> course,
  Value<String> code,
  Value<int> sortOrder,
  Value<String> title,
  Value<String> description,
  Value<String> sample,
  Value<int> rowid,
});

class $$LevelsTableFilterComposer extends Composer<_$AppDatabase, $LevelsTable> {
  $$LevelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get code => $composableBuilder(column: $table.code, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sample =>
      $composableBuilder(column: $table.sample, builder: (column) => ColumnFilters(column));
}

class $$LevelsTableOrderingComposer extends Composer<_$AppDatabase, $LevelsTable> {
  $$LevelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sample =>
      $composableBuilder(column: $table.sample, builder: (column) => ColumnOrderings(column));
}

class $$LevelsTableAnnotationComposer extends Composer<_$AppDatabase, $LevelsTable> {
  $$LevelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get code => $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get sample => $composableBuilder(column: $table.sample, builder: (column) => column);
}

class $$LevelsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LevelsTable,
          LevelRow,
          $$LevelsTableFilterComposer,
          $$LevelsTableOrderingComposer,
          $$LevelsTableAnnotationComposer,
          $$LevelsTableCreateCompanionBuilder,
          $$LevelsTableUpdateCompanionBuilder,
          (LevelRow, BaseReferences<_$AppDatabase, $LevelsTable, LevelRow>),
          LevelRow,
          PrefetchHooks Function()
        > {
  $$LevelsTableTableManager(_$AppDatabase db, $LevelsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$LevelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$LevelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$LevelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> course = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> sample = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LevelsCompanion(
                course: course,
                code: code,
                sortOrder: sortOrder,
                title: title,
                description: description,
                sample: sample,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String course,
                required String code,
                required int sortOrder,
                required String title,
                required String description,
                required String sample,
                Value<int> rowid = const Value.absent(),
              }) => LevelsCompanion.insert(
                course: course,
                code: code,
                sortOrder: sortOrder,
                title: title,
                description: description,
                sample: sample,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LevelsTable, LevelRow>(table),
                  BaseReferences<_$AppDatabase, $LevelsTable, LevelRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LevelsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LevelsTable,
      LevelRow,
      $$LevelsTableFilterComposer,
      $$LevelsTableOrderingComposer,
      $$LevelsTableAnnotationComposer,
      $$LevelsTableCreateCompanionBuilder,
      $$LevelsTableUpdateCompanionBuilder,
      (LevelRow, BaseReferences<_$AppDatabase, $LevelsTable, LevelRow>),
      LevelRow,
      PrefetchHooks Function()
    >;
typedef $$VoicesTableCreateCompanionBuilder = VoicesCompanion Function({
  required String course,
  required String code,
  required int sortOrder,
  required String name,
  required String gender,
  required String accent,
  required bool isDefault,
  Value<int> rowid,
});
typedef $$VoicesTableUpdateCompanionBuilder = VoicesCompanion Function({
  Value<String> course,
  Value<String> code,
  Value<int> sortOrder,
  Value<String> name,
  Value<String> gender,
  Value<String> accent,
  Value<bool> isDefault,
  Value<int> rowid,
});

class $$VoicesTableFilterComposer extends Composer<_$AppDatabase, $VoicesTable> {
  $$VoicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get code => $composableBuilder(column: $table.code, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get gender =>
      $composableBuilder(column: $table.gender, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get accent =>
      $composableBuilder(column: $table.accent, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => ColumnFilters(column));
}

class $$VoicesTableOrderingComposer extends Composer<_$AppDatabase, $VoicesTable> {
  $$VoicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get gender =>
      $composableBuilder(column: $table.gender, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get accent =>
      $composableBuilder(column: $table.accent, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => ColumnOrderings(column));
}

class $$VoicesTableAnnotationComposer extends Composer<_$AppDatabase, $VoicesTable> {
  $$VoicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get code => $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get gender => $composableBuilder(column: $table.gender, builder: (column) => column);

  GeneratedColumn<String> get accent => $composableBuilder(column: $table.accent, builder: (column) => column);

  GeneratedColumn<bool> get isDefault => $composableBuilder(column: $table.isDefault, builder: (column) => column);
}

class $$VoicesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VoicesTable,
          VoiceRow,
          $$VoicesTableFilterComposer,
          $$VoicesTableOrderingComposer,
          $$VoicesTableAnnotationComposer,
          $$VoicesTableCreateCompanionBuilder,
          $$VoicesTableUpdateCompanionBuilder,
          (VoiceRow, BaseReferences<_$AppDatabase, $VoicesTable, VoiceRow>),
          VoiceRow,
          PrefetchHooks Function()
        > {
  $$VoicesTableTableManager(_$AppDatabase db, $VoicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$VoicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$VoicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$VoicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> course = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> gender = const Value.absent(),
                Value<String> accent = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoicesCompanion(
                course: course,
                code: code,
                sortOrder: sortOrder,
                name: name,
                gender: gender,
                accent: accent,
                isDefault: isDefault,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String course,
                required String code,
                required int sortOrder,
                required String name,
                required String gender,
                required String accent,
                required bool isDefault,
                Value<int> rowid = const Value.absent(),
              }) => VoicesCompanion.insert(
                course: course,
                code: code,
                sortOrder: sortOrder,
                name: name,
                gender: gender,
                accent: accent,
                isDefault: isDefault,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VoicesTable, VoiceRow>(table),
                  BaseReferences<_$AppDatabase, $VoicesTable, VoiceRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VoicesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VoicesTable,
      VoiceRow,
      $$VoicesTableFilterComposer,
      $$VoicesTableOrderingComposer,
      $$VoicesTableAnnotationComposer,
      $$VoicesTableCreateCompanionBuilder,
      $$VoicesTableUpdateCompanionBuilder,
      (VoiceRow, BaseReferences<_$AppDatabase, $VoicesTable, VoiceRow>),
      VoiceRow,
      PrefetchHooks Function()
    >;
typedef $$UnitsTableCreateCompanionBuilder = UnitsCompanion Function({
  required String id,
  required String course,
  required String levelCode,
  required int sortOrder,
  required String title,
  required String titleSupport,
  required String summary,
  Value<int> rowid,
});
typedef $$UnitsTableUpdateCompanionBuilder = UnitsCompanion Function({
  Value<String> id,
  Value<String> course,
  Value<String> levelCode,
  Value<int> sortOrder,
  Value<String> title,
  Value<String> titleSupport,
  Value<String> summary,
  Value<int> rowid,
});

final class $$UnitsTableReferences extends BaseReferences<_$AppDatabase, $UnitsTable, UnitRow> {
  $$UnitsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StoriesTable, List<StoryRow>> _storiesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.stories, aliasName: 'units__id__stories__unit_id');

  $$StoriesTableProcessedTableManager get storiesRefs {
    final manager = $$StoriesTableTableManager(
      $_db,
      $_db.stories,
    ).filter((f) => f.unitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_storiesRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$UnitsTableFilterComposer extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get levelCode =>
      $composableBuilder(column: $table.levelCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => ColumnFilters(column));

  Expression<bool> storiesRefs(Expression<bool> Function($$StoriesTableFilterComposer f) f) {
    final $$StoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stories,
      getReferencedColumn: (t) => t.unitId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$StoriesTableFilterComposer(
            $db: $db,
            $table: $db.stories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$UnitsTableOrderingComposer extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get levelCode =>
      $composableBuilder(column: $table.levelCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => ColumnOrderings(column));
}

class $$UnitsTableAnnotationComposer extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get levelCode => $composableBuilder(column: $table.levelCode, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => column);

  GeneratedColumn<String> get summary => $composableBuilder(column: $table.summary, builder: (column) => column);

  Expression<T> storiesRefs<T extends Object>(Expression<T> Function($$StoriesTableAnnotationComposer a) f) {
    final $$StoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stories,
      getReferencedColumn: (t) => t.unitId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$StoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.stories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$UnitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UnitsTable,
          UnitRow,
          $$UnitsTableFilterComposer,
          $$UnitsTableOrderingComposer,
          $$UnitsTableAnnotationComposer,
          $$UnitsTableCreateCompanionBuilder,
          $$UnitsTableUpdateCompanionBuilder,
          (UnitRow, $$UnitsTableReferences),
          UnitRow,
          PrefetchHooks Function({bool storiesRefs})
        > {
  $$UnitsTableTableManager(_$AppDatabase db, $UnitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$UnitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$UnitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$UnitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> course = const Value.absent(),
                Value<String> levelCode = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> titleSupport = const Value.absent(),
                Value<String> summary = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UnitsCompanion(
                id: id,
                course: course,
                levelCode: levelCode,
                sortOrder: sortOrder,
                title: title,
                titleSupport: titleSupport,
                summary: summary,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String course,
                required String levelCode,
                required int sortOrder,
                required String title,
                required String titleSupport,
                required String summary,
                Value<int> rowid = const Value.absent(),
              }) => UnitsCompanion.insert(
                id: id,
                course: course,
                levelCode: levelCode,
                sortOrder: sortOrder,
                title: title,
                titleSupport: titleSupport,
                summary: summary,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) =>
              p0.map((e) => (e.readTable<$UnitsTable, UnitRow>(table), $$UnitsTableReferences(db, table, e))).toList(),
          prefetchHooksCallback: ({storiesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (storiesRefs) db.stories],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (storiesRefs)
                    await $_getPrefetchedDataByColumns<UnitRow, $UnitsTable, StoryRow, $StoriesTable>(
                      currentTable: table,
                      referencedTable: $$UnitsTableReferences._storiesRefsTable(db),
                      managerFromTypedResult: (p0) => $$UnitsTableReferences(db, table, p0).storiesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'unit_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$UnitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UnitsTable,
      UnitRow,
      $$UnitsTableFilterComposer,
      $$UnitsTableOrderingComposer,
      $$UnitsTableAnnotationComposer,
      $$UnitsTableCreateCompanionBuilder,
      $$UnitsTableUpdateCompanionBuilder,
      (UnitRow, $$UnitsTableReferences),
      UnitRow,
      PrefetchHooks Function({bool storiesRefs})
    >;
typedef $$StoriesTableCreateCompanionBuilder = StoriesCompanion Function({
  required String id,
  required String unitId,
  required String course,
  required String levelCode,
  required int sortOrder,
  required String title,
  required String titleSupport,
  required int wordCount,
  required int sentenceCount,
  required int durationMs,
  required List<String> newLexemes,
  required StoryFiles files,
  Value<int> rowid,
});
typedef $$StoriesTableUpdateCompanionBuilder = StoriesCompanion Function({
  Value<String> id,
  Value<String> unitId,
  Value<String> course,
  Value<String> levelCode,
  Value<int> sortOrder,
  Value<String> title,
  Value<String> titleSupport,
  Value<int> wordCount,
  Value<int> sentenceCount,
  Value<int> durationMs,
  Value<List<String>> newLexemes,
  Value<StoryFiles> files,
  Value<int> rowid,
});

final class $$StoriesTableReferences extends BaseReferences<_$AppDatabase, $StoriesTable, StoryRow> {
  $$StoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $UnitsTable _unitIdTable(_$AppDatabase db) => db.units.createAlias('stories__unit_id__units__id');

  $$UnitsTableProcessedTableManager get unitId {
    final $_column = $_itemColumn<String>('unit_id')!;

    final manager = $$UnitsTableTableManager($_db, $_db.units).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_unitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$StoriesTableFilterComposer extends Composer<_$AppDatabase, $StoriesTable> {
  $$StoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get levelCode =>
      $composableBuilder(column: $table.levelCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sentenceCount =>
      $composableBuilder(column: $table.sentenceCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<List<String>, List<String>, String> get newLexemes =>
      $composableBuilder(column: $table.newLexemes, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<StoryFiles, StoryFiles, String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => ColumnWithTypeConverterFilters(column));

  $$UnitsTableFilterComposer get unitId {
    final $$UnitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.unitId,
      referencedTable: $db.units,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$UnitsTableFilterComposer(
            $db: $db,
            $table: $db.units,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoriesTableOrderingComposer extends Composer<_$AppDatabase, $StoriesTable> {
  $$StoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get levelCode =>
      $composableBuilder(column: $table.levelCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sentenceCount =>
      $composableBuilder(column: $table.sentenceCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get newLexemes =>
      $composableBuilder(column: $table.newLexemes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => ColumnOrderings(column));

  $$UnitsTableOrderingComposer get unitId {
    final $$UnitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.unitId,
      referencedTable: $db.units,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$UnitsTableOrderingComposer(
            $db: $db,
            $table: $db.units,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoriesTableAnnotationComposer extends Composer<_$AppDatabase, $StoriesTable> {
  $$StoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get levelCode => $composableBuilder(column: $table.levelCode, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get titleSupport =>
      $composableBuilder(column: $table.titleSupport, builder: (column) => column);

  GeneratedColumn<int> get wordCount => $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<int> get sentenceCount =>
      $composableBuilder(column: $table.sentenceCount, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(column: $table.durationMs, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<String>, String> get newLexemes =>
      $composableBuilder(column: $table.newLexemes, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StoryFiles, String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => column);

  $$UnitsTableAnnotationComposer get unitId {
    final $$UnitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.unitId,
      referencedTable: $db.units,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$UnitsTableAnnotationComposer(
            $db: $db,
            $table: $db.units,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StoriesTable,
          StoryRow,
          $$StoriesTableFilterComposer,
          $$StoriesTableOrderingComposer,
          $$StoriesTableAnnotationComposer,
          $$StoriesTableCreateCompanionBuilder,
          $$StoriesTableUpdateCompanionBuilder,
          (StoryRow, $$StoriesTableReferences),
          StoryRow,
          PrefetchHooks Function({bool unitId})
        > {
  $$StoriesTableTableManager(_$AppDatabase db, $StoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$StoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$StoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$StoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> unitId = const Value.absent(),
                Value<String> course = const Value.absent(),
                Value<String> levelCode = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> titleSupport = const Value.absent(),
                Value<int> wordCount = const Value.absent(),
                Value<int> sentenceCount = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<List<String>> newLexemes = const Value.absent(),
                Value<StoryFiles> files = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoriesCompanion(
                id: id,
                unitId: unitId,
                course: course,
                levelCode: levelCode,
                sortOrder: sortOrder,
                title: title,
                titleSupport: titleSupport,
                wordCount: wordCount,
                sentenceCount: sentenceCount,
                durationMs: durationMs,
                newLexemes: newLexemes,
                files: files,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String unitId,
                required String course,
                required String levelCode,
                required int sortOrder,
                required String title,
                required String titleSupport,
                required int wordCount,
                required int sentenceCount,
                required int durationMs,
                required List<String> newLexemes,
                required StoryFiles files,
                Value<int> rowid = const Value.absent(),
              }) => StoriesCompanion.insert(
                id: id,
                unitId: unitId,
                course: course,
                levelCode: levelCode,
                sortOrder: sortOrder,
                title: title,
                titleSupport: titleSupport,
                wordCount: wordCount,
                sentenceCount: sentenceCount,
                durationMs: durationMs,
                newLexemes: newLexemes,
                files: files,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable<$StoriesTable, StoryRow>(table), $$StoriesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({unitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (unitId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.unitId,
                        referencedTable: $$StoriesTableReferences._unitIdTable(db),
                        referencedColumn: $$StoriesTableReferences._unitIdTable(db).id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StoriesTable,
      StoryRow,
      $$StoriesTableFilterComposer,
      $$StoriesTableOrderingComposer,
      $$StoriesTableAnnotationComposer,
      $$StoriesTableCreateCompanionBuilder,
      $$StoriesTableUpdateCompanionBuilder,
      (StoryRow, $$StoriesTableReferences),
      StoryRow,
      PrefetchHooks Function({bool unitId})
    >;
typedef $$DownloadsTableCreateCompanionBuilder = DownloadsCompanion Function({
  required String storyId,
  required DownloadKind kind,
  Value<String> voice,
  required String sha256,
  required String name,
  required int bytes,
  Value<int> rowid,
});
typedef $$DownloadsTableUpdateCompanionBuilder = DownloadsCompanion Function({
  Value<String> storyId,
  Value<DownloadKind> kind,
  Value<String> voice,
  Value<String> sha256,
  Value<String> name,
  Value<int> bytes,
  Value<int> rowid,
});

class $$DownloadsTableFilterComposer extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DownloadKind, DownloadKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get voice =>
      $composableBuilder(column: $table.voice, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bytes => $composableBuilder(column: $table.bytes, builder: (column) => ColumnFilters(column));
}

class $$DownloadsTableOrderingComposer extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get voice =>
      $composableBuilder(column: $table.voice, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => ColumnOrderings(column));
}

class $$DownloadsTableAnnotationComposer extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId => $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DownloadKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get voice => $composableBuilder(column: $table.voice, builder: (column) => column);

  GeneratedColumn<String> get sha256 => $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get bytes => $composableBuilder(column: $table.bytes, builder: (column) => column);
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadsTable,
          DownloadRow,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (DownloadRow, BaseReferences<_$AppDatabase, $DownloadsTable, DownloadRow>),
          DownloadRow,
          PrefetchHooks Function()
        > {
  $$DownloadsTableTableManager(_$AppDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<DownloadKind> kind = const Value.absent(),
                Value<String> voice = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion(
                storyId: storyId,
                kind: kind,
                voice: voice,
                sha256: sha256,
                name: name,
                bytes: bytes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                required DownloadKind kind,
                Value<String> voice = const Value.absent(),
                required String sha256,
                required String name,
                required int bytes,
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion.insert(
                storyId: storyId,
                kind: kind,
                voice: voice,
                sha256: sha256,
                name: name,
                bytes: bytes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadsTable, DownloadRow>(table),
                  BaseReferences<_$AppDatabase, $DownloadsTable, DownloadRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadsTable,
      DownloadRow,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (DownloadRow, BaseReferences<_$AppDatabase, $DownloadsTable, DownloadRow>),
      DownloadRow,
      PrefetchHooks Function()
    >;
typedef $$StoryProgressTableCreateCompanionBuilder = StoryProgressCompanion Function({
  required String storyId,
  required StoryState state,
  Value<DateTime?> openedAt,
  Value<int?> lastSentence,
  Value<int> completedCount,
  Value<double?> bestQuizRatio,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});
typedef $$StoryProgressTableUpdateCompanionBuilder = StoryProgressCompanion Function({
  Value<String> storyId,
  Value<StoryState> state,
  Value<DateTime?> openedAt,
  Value<int?> lastSentence,
  Value<int> completedCount,
  Value<double?> bestQuizRatio,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});

class $$StoryProgressTableFilterComposer extends Composer<_$AppDatabase, $StoryProgressTable> {
  $$StoryProgressTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<StoryState, StoryState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get openedAt =>
      $composableBuilder(column: $table.openedAt, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<int> get lastSentence =>
      $composableBuilder(column: $table.lastSentence, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get completedCount =>
      $composableBuilder(column: $table.completedCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get bestQuizRatio =>
      $composableBuilder(column: $table.bestQuizRatio, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$StoryProgressTableOrderingComposer extends Composer<_$AppDatabase, $StoryProgressTable> {
  $$StoryProgressTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get openedAt =>
      $composableBuilder(column: $table.openedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lastSentence =>
      $composableBuilder(column: $table.lastSentence, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get completedCount =>
      $composableBuilder(column: $table.completedCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get bestQuizRatio =>
      $composableBuilder(column: $table.bestQuizRatio, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnOrderings(column));
}

class $$StoryProgressTableAnnotationComposer extends Composer<_$AppDatabase, $StoryProgressTable> {
  $$StoryProgressTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId => $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StoryState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get openedAt =>
      $composableBuilder(column: $table.openedAt, builder: (column) => column);

  GeneratedColumn<int> get lastSentence => $composableBuilder(column: $table.lastSentence, builder: (column) => column);

  GeneratedColumn<int> get completedCount =>
      $composableBuilder(column: $table.completedCount, builder: (column) => column);

  GeneratedColumn<double> get bestQuizRatio =>
      $composableBuilder(column: $table.bestQuizRatio, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => column);
}

class $$StoryProgressTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StoryProgressTable,
          StoryProgressRow,
          $$StoryProgressTableFilterComposer,
          $$StoryProgressTableOrderingComposer,
          $$StoryProgressTableAnnotationComposer,
          $$StoryProgressTableCreateCompanionBuilder,
          $$StoryProgressTableUpdateCompanionBuilder,
          (StoryProgressRow, BaseReferences<_$AppDatabase, $StoryProgressTable, StoryProgressRow>),
          StoryProgressRow,
          PrefetchHooks Function()
        > {
  $$StoryProgressTableTableManager(_$AppDatabase db, $StoryProgressTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$StoryProgressTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$StoryProgressTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$StoryProgressTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<StoryState> state = const Value.absent(),
                Value<DateTime?> openedAt = const Value.absent(),
                Value<int?> lastSentence = const Value.absent(),
                Value<int> completedCount = const Value.absent(),
                Value<double?> bestQuizRatio = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoryProgressCompanion(
                storyId: storyId,
                state: state,
                openedAt: openedAt,
                lastSentence: lastSentence,
                completedCount: completedCount,
                bestQuizRatio: bestQuizRatio,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                required StoryState state,
                Value<DateTime?> openedAt = const Value.absent(),
                Value<int?> lastSentence = const Value.absent(),
                Value<int> completedCount = const Value.absent(),
                Value<double?> bestQuizRatio = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoryProgressCompanion.insert(
                storyId: storyId,
                state: state,
                openedAt: openedAt,
                lastSentence: lastSentence,
                completedCount: completedCount,
                bestQuizRatio: bestQuizRatio,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StoryProgressTable, StoryProgressRow>(table),
                  BaseReferences<_$AppDatabase, $StoryProgressTable, StoryProgressRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoryProgressTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StoryProgressTable,
      StoryProgressRow,
      $$StoryProgressTableFilterComposer,
      $$StoryProgressTableOrderingComposer,
      $$StoryProgressTableAnnotationComposer,
      $$StoryProgressTableCreateCompanionBuilder,
      $$StoryProgressTableUpdateCompanionBuilder,
      (StoryProgressRow, BaseReferences<_$AppDatabase, $StoryProgressTable, StoryProgressRow>),
      StoryProgressRow,
      PrefetchHooks Function()
    >;
typedef $$LexemeStateTableCreateCompanionBuilder = LexemeStateCompanion Function({
  required String course,
  required String lexeme,
  required int box,
  Value<LocalDay?> dueDay,
  Value<LocalDay?> lastAskedDay,
  Value<int> tapCount,
  Value<int> wrongCount,
  required String storyId,
  required int sentenceIndex,
  required int tokenIndex,
  required String sentenceText,
  required int tokenStart,
  required int tokenEnd,
  required String contextGloss,
  required String lexemeGloss,
  required DateTime firstSeenAt,
  Value<int> rowid,
});
typedef $$LexemeStateTableUpdateCompanionBuilder = LexemeStateCompanion Function({
  Value<String> course,
  Value<String> lexeme,
  Value<int> box,
  Value<LocalDay?> dueDay,
  Value<LocalDay?> lastAskedDay,
  Value<int> tapCount,
  Value<int> wrongCount,
  Value<String> storyId,
  Value<int> sentenceIndex,
  Value<int> tokenIndex,
  Value<String> sentenceText,
  Value<int> tokenStart,
  Value<int> tokenEnd,
  Value<String> contextGloss,
  Value<String> lexemeGloss,
  Value<DateTime> firstSeenAt,
  Value<int> rowid,
});

class $$LexemeStateTableFilterComposer extends Composer<_$AppDatabase, $LexemeStateTable> {
  $$LexemeStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lexeme =>
      $composableBuilder(column: $table.lexeme, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get box => $composableBuilder(column: $table.box, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<LocalDay?, LocalDay, String> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<LocalDay?, LocalDay, String> get lastAskedDay =>
      $composableBuilder(column: $table.lastAskedDay, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<int> get tapCount =>
      $composableBuilder(column: $table.tapCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get wrongCount =>
      $composableBuilder(column: $table.wrongCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sentenceIndex =>
      $composableBuilder(column: $table.sentenceIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tokenIndex =>
      $composableBuilder(column: $table.tokenIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sentenceText =>
      $composableBuilder(column: $table.sentenceText, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tokenStart =>
      $composableBuilder(column: $table.tokenStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tokenEnd =>
      $composableBuilder(column: $table.tokenEnd, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get contextGloss =>
      $composableBuilder(column: $table.contextGloss, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lexemeGloss =>
      $composableBuilder(column: $table.lexemeGloss, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get firstSeenAt =>
      $composableBuilder(column: $table.firstSeenAt, builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$LexemeStateTableOrderingComposer extends Composer<_$AppDatabase, $LexemeStateTable> {
  $$LexemeStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get course =>
      $composableBuilder(column: $table.course, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lexeme =>
      $composableBuilder(column: $table.lexeme, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get box => $composableBuilder(column: $table.box, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastAskedDay =>
      $composableBuilder(column: $table.lastAskedDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tapCount =>
      $composableBuilder(column: $table.tapCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get wrongCount =>
      $composableBuilder(column: $table.wrongCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sentenceIndex =>
      $composableBuilder(column: $table.sentenceIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tokenIndex =>
      $composableBuilder(column: $table.tokenIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sentenceText =>
      $composableBuilder(column: $table.sentenceText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tokenStart =>
      $composableBuilder(column: $table.tokenStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tokenEnd =>
      $composableBuilder(column: $table.tokenEnd, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get contextGloss =>
      $composableBuilder(column: $table.contextGloss, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lexemeGloss =>
      $composableBuilder(column: $table.lexemeGloss, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get firstSeenAt =>
      $composableBuilder(column: $table.firstSeenAt, builder: (column) => ColumnOrderings(column));
}

class $$LexemeStateTableAnnotationComposer extends Composer<_$AppDatabase, $LexemeStateTable> {
  $$LexemeStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get course => $composableBuilder(column: $table.course, builder: (column) => column);

  GeneratedColumn<String> get lexeme => $composableBuilder(column: $table.lexeme, builder: (column) => column);

  GeneratedColumn<int> get box => $composableBuilder(column: $table.box, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LocalDay?, String> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LocalDay?, String> get lastAskedDay =>
      $composableBuilder(column: $table.lastAskedDay, builder: (column) => column);

  GeneratedColumn<int> get tapCount => $composableBuilder(column: $table.tapCount, builder: (column) => column);

  GeneratedColumn<int> get wrongCount => $composableBuilder(column: $table.wrongCount, builder: (column) => column);

  GeneratedColumn<String> get storyId => $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<int> get sentenceIndex =>
      $composableBuilder(column: $table.sentenceIndex, builder: (column) => column);

  GeneratedColumn<int> get tokenIndex => $composableBuilder(column: $table.tokenIndex, builder: (column) => column);

  GeneratedColumn<String> get sentenceText =>
      $composableBuilder(column: $table.sentenceText, builder: (column) => column);

  GeneratedColumn<int> get tokenStart => $composableBuilder(column: $table.tokenStart, builder: (column) => column);

  GeneratedColumn<int> get tokenEnd => $composableBuilder(column: $table.tokenEnd, builder: (column) => column);

  GeneratedColumn<String> get contextGloss =>
      $composableBuilder(column: $table.contextGloss, builder: (column) => column);

  GeneratedColumn<String> get lexemeGloss =>
      $composableBuilder(column: $table.lexemeGloss, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get firstSeenAt =>
      $composableBuilder(column: $table.firstSeenAt, builder: (column) => column);
}

class $$LexemeStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LexemeStateTable,
          LexemeStateRow,
          $$LexemeStateTableFilterComposer,
          $$LexemeStateTableOrderingComposer,
          $$LexemeStateTableAnnotationComposer,
          $$LexemeStateTableCreateCompanionBuilder,
          $$LexemeStateTableUpdateCompanionBuilder,
          (LexemeStateRow, BaseReferences<_$AppDatabase, $LexemeStateTable, LexemeStateRow>),
          LexemeStateRow,
          PrefetchHooks Function()
        > {
  $$LexemeStateTableTableManager(_$AppDatabase db, $LexemeStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$LexemeStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$LexemeStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$LexemeStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> course = const Value.absent(),
                Value<String> lexeme = const Value.absent(),
                Value<int> box = const Value.absent(),
                Value<LocalDay?> dueDay = const Value.absent(),
                Value<LocalDay?> lastAskedDay = const Value.absent(),
                Value<int> tapCount = const Value.absent(),
                Value<int> wrongCount = const Value.absent(),
                Value<String> storyId = const Value.absent(),
                Value<int> sentenceIndex = const Value.absent(),
                Value<int> tokenIndex = const Value.absent(),
                Value<String> sentenceText = const Value.absent(),
                Value<int> tokenStart = const Value.absent(),
                Value<int> tokenEnd = const Value.absent(),
                Value<String> contextGloss = const Value.absent(),
                Value<String> lexemeGloss = const Value.absent(),
                Value<DateTime> firstSeenAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LexemeStateCompanion(
                course: course,
                lexeme: lexeme,
                box: box,
                dueDay: dueDay,
                lastAskedDay: lastAskedDay,
                tapCount: tapCount,
                wrongCount: wrongCount,
                storyId: storyId,
                sentenceIndex: sentenceIndex,
                tokenIndex: tokenIndex,
                sentenceText: sentenceText,
                tokenStart: tokenStart,
                tokenEnd: tokenEnd,
                contextGloss: contextGloss,
                lexemeGloss: lexemeGloss,
                firstSeenAt: firstSeenAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String course,
                required String lexeme,
                required int box,
                Value<LocalDay?> dueDay = const Value.absent(),
                Value<LocalDay?> lastAskedDay = const Value.absent(),
                Value<int> tapCount = const Value.absent(),
                Value<int> wrongCount = const Value.absent(),
                required String storyId,
                required int sentenceIndex,
                required int tokenIndex,
                required String sentenceText,
                required int tokenStart,
                required int tokenEnd,
                required String contextGloss,
                required String lexemeGloss,
                required DateTime firstSeenAt,
                Value<int> rowid = const Value.absent(),
              }) => LexemeStateCompanion.insert(
                course: course,
                lexeme: lexeme,
                box: box,
                dueDay: dueDay,
                lastAskedDay: lastAskedDay,
                tapCount: tapCount,
                wrongCount: wrongCount,
                storyId: storyId,
                sentenceIndex: sentenceIndex,
                tokenIndex: tokenIndex,
                sentenceText: sentenceText,
                tokenStart: tokenStart,
                tokenEnd: tokenEnd,
                contextGloss: contextGloss,
                lexemeGloss: lexemeGloss,
                firstSeenAt: firstSeenAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LexemeStateTable, LexemeStateRow>(table),
                  BaseReferences<_$AppDatabase, $LexemeStateTable, LexemeStateRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LexemeStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LexemeStateTable,
      LexemeStateRow,
      $$LexemeStateTableFilterComposer,
      $$LexemeStateTableOrderingComposer,
      $$LexemeStateTableAnnotationComposer,
      $$LexemeStateTableCreateCompanionBuilder,
      $$LexemeStateTableUpdateCompanionBuilder,
      (LexemeStateRow, BaseReferences<_$AppDatabase, $LexemeStateTable, LexemeStateRow>),
      LexemeStateRow,
      PrefetchHooks Function()
    >;
typedef $$DailyActivityTableCreateCompanionBuilder = DailyActivityCompanion Function({
  required LocalDay localDay,
  Value<int> activeSeconds,
  Value<int> storiesCompleted,
  Value<int> reviewsDone,
  Value<int> rowid,
});
typedef $$DailyActivityTableUpdateCompanionBuilder = DailyActivityCompanion Function({
  Value<LocalDay> localDay,
  Value<int> activeSeconds,
  Value<int> storiesCompleted,
  Value<int> reviewsDone,
  Value<int> rowid,
});

class $$DailyActivityTableFilterComposer extends Composer<_$AppDatabase, $DailyActivityTable> {
  $$DailyActivityTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<LocalDay, LocalDay, String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<int> get activeSeconds =>
      $composableBuilder(column: $table.activeSeconds, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get storiesCompleted =>
      $composableBuilder(column: $table.storiesCompleted, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reviewsDone =>
      $composableBuilder(column: $table.reviewsDone, builder: (column) => ColumnFilters(column));
}

class $$DailyActivityTableOrderingComposer extends Composer<_$AppDatabase, $DailyActivityTable> {
  $$DailyActivityTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get activeSeconds =>
      $composableBuilder(column: $table.activeSeconds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get storiesCompleted =>
      $composableBuilder(column: $table.storiesCompleted, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reviewsDone =>
      $composableBuilder(column: $table.reviewsDone, builder: (column) => ColumnOrderings(column));
}

class $$DailyActivityTableAnnotationComposer extends Composer<_$AppDatabase, $DailyActivityTable> {
  $$DailyActivityTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<LocalDay, String> get localDay =>
      $composableBuilder(column: $table.localDay, builder: (column) => column);

  GeneratedColumn<int> get activeSeconds =>
      $composableBuilder(column: $table.activeSeconds, builder: (column) => column);

  GeneratedColumn<int> get storiesCompleted =>
      $composableBuilder(column: $table.storiesCompleted, builder: (column) => column);

  GeneratedColumn<int> get reviewsDone => $composableBuilder(column: $table.reviewsDone, builder: (column) => column);
}

class $$DailyActivityTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyActivityTable,
          DailyActivityRow,
          $$DailyActivityTableFilterComposer,
          $$DailyActivityTableOrderingComposer,
          $$DailyActivityTableAnnotationComposer,
          $$DailyActivityTableCreateCompanionBuilder,
          $$DailyActivityTableUpdateCompanionBuilder,
          (DailyActivityRow, BaseReferences<_$AppDatabase, $DailyActivityTable, DailyActivityRow>),
          DailyActivityRow,
          PrefetchHooks Function()
        > {
  $$DailyActivityTableTableManager(_$AppDatabase db, $DailyActivityTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DailyActivityTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$DailyActivityTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$DailyActivityTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<LocalDay> localDay = const Value.absent(),
                Value<int> activeSeconds = const Value.absent(),
                Value<int> storiesCompleted = const Value.absent(),
                Value<int> reviewsDone = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyActivityCompanion(
                localDay: localDay,
                activeSeconds: activeSeconds,
                storiesCompleted: storiesCompleted,
                reviewsDone: reviewsDone,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required LocalDay localDay,
                Value<int> activeSeconds = const Value.absent(),
                Value<int> storiesCompleted = const Value.absent(),
                Value<int> reviewsDone = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyActivityCompanion.insert(
                localDay: localDay,
                activeSeconds: activeSeconds,
                storiesCompleted: storiesCompleted,
                reviewsDone: reviewsDone,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyActivityTable, DailyActivityRow>(table),
                  BaseReferences<_$AppDatabase, $DailyActivityTable, DailyActivityRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyActivityTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyActivityTable,
      DailyActivityRow,
      $$DailyActivityTableFilterComposer,
      $$DailyActivityTableOrderingComposer,
      $$DailyActivityTableAnnotationComposer,
      $$DailyActivityTableCreateCompanionBuilder,
      $$DailyActivityTableUpdateCompanionBuilder,
      (DailyActivityRow, BaseReferences<_$AppDatabase, $DailyActivityTable, DailyActivityRow>),
      DailyActivityRow,
      PrefetchHooks Function()
    >;
typedef $$RemoteConfigStateTableCreateCompanionBuilder = RemoteConfigStateCompanion Function({
  Value<int> id,
  required String body,
  required DateTime fetchedAt,
});
typedef $$RemoteConfigStateTableUpdateCompanionBuilder = RemoteConfigStateCompanion Function({
  Value<int> id,
  Value<String> body,
  Value<DateTime> fetchedAt,
});

class $$RemoteConfigStateTableFilterComposer extends Composer<_$AppDatabase, $RemoteConfigStateTable> {
  $$RemoteConfigStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$RemoteConfigStateTableOrderingComposer extends Composer<_$AppDatabase, $RemoteConfigStateTable> {
  $$RemoteConfigStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnOrderings(column));
}

class $$RemoteConfigStateTableAnnotationComposer extends Composer<_$AppDatabase, $RemoteConfigStateTable> {
  $$RemoteConfigStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$RemoteConfigStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RemoteConfigStateTable,
          RemoteConfigRow,
          $$RemoteConfigStateTableFilterComposer,
          $$RemoteConfigStateTableOrderingComposer,
          $$RemoteConfigStateTableAnnotationComposer,
          $$RemoteConfigStateTableCreateCompanionBuilder,
          $$RemoteConfigStateTableUpdateCompanionBuilder,
          (RemoteConfigRow, BaseReferences<_$AppDatabase, $RemoteConfigStateTable, RemoteConfigRow>),
          RemoteConfigRow,
          PrefetchHooks Function()
        > {
  $$RemoteConfigStateTableTableManager(_$AppDatabase db, $RemoteConfigStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$RemoteConfigStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$RemoteConfigStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$RemoteConfigStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> body = const Value.absent(),
            Value<DateTime> fetchedAt = const Value.absent(),
          }) => RemoteConfigStateCompanion(id: id, body: body, fetchedAt: fetchedAt),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String body,
            required DateTime fetchedAt,
          }) => RemoteConfigStateCompanion.insert(id: id, body: body, fetchedAt: fetchedAt),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemoteConfigStateTable, RemoteConfigRow>(table),
                  BaseReferences<_$AppDatabase, $RemoteConfigStateTable, RemoteConfigRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemoteConfigStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RemoteConfigStateTable,
      RemoteConfigRow,
      $$RemoteConfigStateTableFilterComposer,
      $$RemoteConfigStateTableOrderingComposer,
      $$RemoteConfigStateTableAnnotationComposer,
      $$RemoteConfigStateTableCreateCompanionBuilder,
      $$RemoteConfigStateTableUpdateCompanionBuilder,
      (RemoteConfigRow, BaseReferences<_$AppDatabase, $RemoteConfigStateTable, RemoteConfigRow>),
      RemoteConfigRow,
      PrefetchHooks Function()
    >;
typedef $$LastInterstitialTableCreateCompanionBuilder = LastInterstitialCompanion Function({
  Value<int> id,
  required DateTime shownAt,
  required int storiesFinished,
});
typedef $$LastInterstitialTableUpdateCompanionBuilder = LastInterstitialCompanion Function({
  Value<int> id,
  Value<DateTime> shownAt,
  Value<int> storiesFinished,
});

class $$LastInterstitialTableFilterComposer extends Composer<_$AppDatabase, $LastInterstitialTable> {
  $$LastInterstitialTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get shownAt =>
      $composableBuilder(column: $table.shownAt, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<int> get storiesFinished =>
      $composableBuilder(column: $table.storiesFinished, builder: (column) => ColumnFilters(column));
}

class $$LastInterstitialTableOrderingComposer extends Composer<_$AppDatabase, $LastInterstitialTable> {
  $$LastInterstitialTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get shownAt =>
      $composableBuilder(column: $table.shownAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get storiesFinished =>
      $composableBuilder(column: $table.storiesFinished, builder: (column) => ColumnOrderings(column));
}

class $$LastInterstitialTableAnnotationComposer extends Composer<_$AppDatabase, $LastInterstitialTable> {
  $$LastInterstitialTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get shownAt =>
      $composableBuilder(column: $table.shownAt, builder: (column) => column);

  GeneratedColumn<int> get storiesFinished =>
      $composableBuilder(column: $table.storiesFinished, builder: (column) => column);
}

class $$LastInterstitialTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LastInterstitialTable,
          LastInterstitialRow,
          $$LastInterstitialTableFilterComposer,
          $$LastInterstitialTableOrderingComposer,
          $$LastInterstitialTableAnnotationComposer,
          $$LastInterstitialTableCreateCompanionBuilder,
          $$LastInterstitialTableUpdateCompanionBuilder,
          (LastInterstitialRow, BaseReferences<_$AppDatabase, $LastInterstitialTable, LastInterstitialRow>),
          LastInterstitialRow,
          PrefetchHooks Function()
        > {
  $$LastInterstitialTableTableManager(_$AppDatabase db, $LastInterstitialTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$LastInterstitialTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$LastInterstitialTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$LastInterstitialTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<DateTime> shownAt = const Value.absent(),
            Value<int> storiesFinished = const Value.absent(),
          }) => LastInterstitialCompanion(id: id, shownAt: shownAt, storiesFinished: storiesFinished),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required DateTime shownAt,
            required int storiesFinished,
          }) => LastInterstitialCompanion.insert(id: id, shownAt: shownAt, storiesFinished: storiesFinished),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LastInterstitialTable, LastInterstitialRow>(table),
                  BaseReferences<_$AppDatabase, $LastInterstitialTable, LastInterstitialRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LastInterstitialTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LastInterstitialTable,
      LastInterstitialRow,
      $$LastInterstitialTableFilterComposer,
      $$LastInterstitialTableOrderingComposer,
      $$LastInterstitialTableAnnotationComposer,
      $$LastInterstitialTableCreateCompanionBuilder,
      $$LastInterstitialTableUpdateCompanionBuilder,
      (LastInterstitialRow, BaseReferences<_$AppDatabase, $LastInterstitialTable, LastInterstitialRow>),
      LastInterstitialRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key => $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value => $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$EventsTableTableManager get events => $$EventsTableTableManager(_db, _db.events);
  $$CatalogStateTableTableManager get catalogState => $$CatalogStateTableTableManager(_db, _db.catalogState);
  $$CatalogFilesTableTableManager get catalogFiles => $$CatalogFilesTableTableManager(_db, _db.catalogFiles);
  $$LevelsTableTableManager get levels => $$LevelsTableTableManager(_db, _db.levels);
  $$VoicesTableTableManager get voices => $$VoicesTableTableManager(_db, _db.voices);
  $$UnitsTableTableManager get units => $$UnitsTableTableManager(_db, _db.units);
  $$StoriesTableTableManager get stories => $$StoriesTableTableManager(_db, _db.stories);
  $$DownloadsTableTableManager get downloads => $$DownloadsTableTableManager(_db, _db.downloads);
  $$StoryProgressTableTableManager get storyProgress => $$StoryProgressTableTableManager(_db, _db.storyProgress);
  $$LexemeStateTableTableManager get lexemeState => $$LexemeStateTableTableManager(_db, _db.lexemeState);
  $$DailyActivityTableTableManager get dailyActivity => $$DailyActivityTableTableManager(_db, _db.dailyActivity);
  $$RemoteConfigStateTableTableManager get remoteConfigState =>
      $$RemoteConfigStateTableTableManager(_db, _db.remoteConfigState);
  $$LastInterstitialTableTableManager get lastInterstitial =>
      $$LastInterstitialTableTableManager(_db, _db.lastInterstitial);
  $$SettingsTableTableManager get settings => $$SettingsTableTableManager(_db, _db.settings);
}
