// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clip_database.dart';

// ignore_for_file: type=lint
class $ClipsTable extends Clips with TableInfo<$ClipsTable, Clip> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ClipsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ClipShape, String> shape =
      GeneratedColumn<String>(
        'shape',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ClipShape>($ClipsTable.$convertershape);
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thumbnailNameMeta = const VerificationMeta(
    'thumbnailName',
  );
  @override
  late final GeneratedColumn<String> thumbnailName = GeneratedColumn<String>(
    'thumbnail_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ClipSource, String> source =
      GeneratedColumn<String>(
        'source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ClipSource>($ClipsTable.$convertersource);
  static const VerificationMeta _filmedAtMeta = const VerificationMeta(
    'filmedAt',
  );
  @override
  late final GeneratedColumn<String> filmedAt = GeneratedColumn<String>(
    'filmed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _galleryUriMeta = const VerificationMeta(
    'galleryUri',
  );
  @override
  late final GeneratedColumn<String> galleryUri = GeneratedColumn<String>(
    'gallery_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    shape,
    fileName,
    thumbnailName,
    source,
    filmedAt,
    galleryUri,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'clips';
  @override
  VerificationContext validateIntegrity(
    Insertable<Clip> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('thumbnail_name')) {
      context.handle(
        _thumbnailNameMeta,
        thumbnailName.isAcceptableOrUnknown(
          data['thumbnail_name']!,
          _thumbnailNameMeta,
        ),
      );
    }
    if (data.containsKey('filmed_at')) {
      context.handle(
        _filmedAtMeta,
        filmedAt.isAcceptableOrUnknown(data['filmed_at']!, _filmedAtMeta),
      );
    }
    if (data.containsKey('gallery_uri')) {
      context.handle(
        _galleryUriMeta,
        galleryUri.isAcceptableOrUnknown(data['gallery_uri']!, _galleryUriMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day, shape};
  @override
  Clip map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Clip(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      shape: $ClipsTable.$convertershape.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}shape'],
        )!,
      ),
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      thumbnailName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_name'],
      ),
      source: $ClipsTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      filmedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filmed_at'],
      ),
      galleryUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gallery_uri'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ClipsTable createAlias(String alias) {
    return $ClipsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ClipShape, String, String> $convertershape =
      const EnumNameConverter<ClipShape>(ClipShape.values);
  static JsonTypeConverter2<ClipSource, String, String> $convertersource =
      const EnumNameConverter<ClipSource>(ClipSource.values);
}

class Clip extends DataClass implements Insertable<Clip> {
  final String day;
  final ClipShape shape;

  /// File names inside the clip folder, not full paths: Android may move the
  /// app's data folder.
  final String fileName;

  /// Null when no thumbnail could be made.
  final String? thumbnailName;
  final ClipSource source;

  /// Null when an imported video doesn't say.
  final String? filmedAt;

  /// The copy in the phone's gallery, or null when it couldn't be saved.
  final String? galleryUri;
  final String createdAt;
  final String updatedAt;
  const Clip({
    required this.day,
    required this.shape,
    required this.fileName,
    this.thumbnailName,
    required this.source,
    this.filmedAt,
    this.galleryUri,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    {
      map['shape'] = Variable<String>($ClipsTable.$convertershape.toSql(shape));
    }
    map['file_name'] = Variable<String>(fileName);
    if (!nullToAbsent || thumbnailName != null) {
      map['thumbnail_name'] = Variable<String>(thumbnailName);
    }
    {
      map['source'] = Variable<String>(
        $ClipsTable.$convertersource.toSql(source),
      );
    }
    if (!nullToAbsent || filmedAt != null) {
      map['filmed_at'] = Variable<String>(filmedAt);
    }
    if (!nullToAbsent || galleryUri != null) {
      map['gallery_uri'] = Variable<String>(galleryUri);
    }
    map['created_at'] = Variable<String>(createdAt);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  ClipsCompanion toCompanion(bool nullToAbsent) {
    return ClipsCompanion(
      day: Value(day),
      shape: Value(shape),
      fileName: Value(fileName),
      thumbnailName: thumbnailName == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailName),
      source: Value(source),
      filmedAt: filmedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(filmedAt),
      galleryUri: galleryUri == null && nullToAbsent
          ? const Value.absent()
          : Value(galleryUri),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Clip.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Clip(
      day: serializer.fromJson<String>(json['day']),
      shape: $ClipsTable.$convertershape.fromJson(
        serializer.fromJson<String>(json['shape']),
      ),
      fileName: serializer.fromJson<String>(json['fileName']),
      thumbnailName: serializer.fromJson<String?>(json['thumbnailName']),
      source: $ClipsTable.$convertersource.fromJson(
        serializer.fromJson<String>(json['source']),
      ),
      filmedAt: serializer.fromJson<String?>(json['filmedAt']),
      galleryUri: serializer.fromJson<String?>(json['galleryUri']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'shape': serializer.toJson<String>(
        $ClipsTable.$convertershape.toJson(shape),
      ),
      'fileName': serializer.toJson<String>(fileName),
      'thumbnailName': serializer.toJson<String?>(thumbnailName),
      'source': serializer.toJson<String>(
        $ClipsTable.$convertersource.toJson(source),
      ),
      'filmedAt': serializer.toJson<String?>(filmedAt),
      'galleryUri': serializer.toJson<String?>(galleryUri),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  Clip copyWith({
    String? day,
    ClipShape? shape,
    String? fileName,
    Value<String?> thumbnailName = const Value.absent(),
    ClipSource? source,
    Value<String?> filmedAt = const Value.absent(),
    Value<String?> galleryUri = const Value.absent(),
    String? createdAt,
    String? updatedAt,
  }) => Clip(
    day: day ?? this.day,
    shape: shape ?? this.shape,
    fileName: fileName ?? this.fileName,
    thumbnailName: thumbnailName.present
        ? thumbnailName.value
        : this.thumbnailName,
    source: source ?? this.source,
    filmedAt: filmedAt.present ? filmedAt.value : this.filmedAt,
    galleryUri: galleryUri.present ? galleryUri.value : this.galleryUri,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Clip copyWithCompanion(ClipsCompanion data) {
    return Clip(
      day: data.day.present ? data.day.value : this.day,
      shape: data.shape.present ? data.shape.value : this.shape,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      thumbnailName: data.thumbnailName.present
          ? data.thumbnailName.value
          : this.thumbnailName,
      source: data.source.present ? data.source.value : this.source,
      filmedAt: data.filmedAt.present ? data.filmedAt.value : this.filmedAt,
      galleryUri: data.galleryUri.present
          ? data.galleryUri.value
          : this.galleryUri,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Clip(')
          ..write('day: $day, ')
          ..write('shape: $shape, ')
          ..write('fileName: $fileName, ')
          ..write('thumbnailName: $thumbnailName, ')
          ..write('source: $source, ')
          ..write('filmedAt: $filmedAt, ')
          ..write('galleryUri: $galleryUri, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    day,
    shape,
    fileName,
    thumbnailName,
    source,
    filmedAt,
    galleryUri,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Clip &&
          other.day == this.day &&
          other.shape == this.shape &&
          other.fileName == this.fileName &&
          other.thumbnailName == this.thumbnailName &&
          other.source == this.source &&
          other.filmedAt == this.filmedAt &&
          other.galleryUri == this.galleryUri &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ClipsCompanion extends UpdateCompanion<Clip> {
  final Value<String> day;
  final Value<ClipShape> shape;
  final Value<String> fileName;
  final Value<String?> thumbnailName;
  final Value<ClipSource> source;
  final Value<String?> filmedAt;
  final Value<String?> galleryUri;
  final Value<String> createdAt;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const ClipsCompanion({
    this.day = const Value.absent(),
    this.shape = const Value.absent(),
    this.fileName = const Value.absent(),
    this.thumbnailName = const Value.absent(),
    this.source = const Value.absent(),
    this.filmedAt = const Value.absent(),
    this.galleryUri = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ClipsCompanion.insert({
    required String day,
    required ClipShape shape,
    required String fileName,
    this.thumbnailName = const Value.absent(),
    required ClipSource source,
    this.filmedAt = const Value.absent(),
    this.galleryUri = const Value.absent(),
    required String createdAt,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       shape = Value(shape),
       fileName = Value(fileName),
       source = Value(source),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Clip> custom({
    Expression<String>? day,
    Expression<String>? shape,
    Expression<String>? fileName,
    Expression<String>? thumbnailName,
    Expression<String>? source,
    Expression<String>? filmedAt,
    Expression<String>? galleryUri,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (shape != null) 'shape': shape,
      if (fileName != null) 'file_name': fileName,
      if (thumbnailName != null) 'thumbnail_name': thumbnailName,
      if (source != null) 'source': source,
      if (filmedAt != null) 'filmed_at': filmedAt,
      if (galleryUri != null) 'gallery_uri': galleryUri,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ClipsCompanion copyWith({
    Value<String>? day,
    Value<ClipShape>? shape,
    Value<String>? fileName,
    Value<String?>? thumbnailName,
    Value<ClipSource>? source,
    Value<String?>? filmedAt,
    Value<String?>? galleryUri,
    Value<String>? createdAt,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return ClipsCompanion(
      day: day ?? this.day,
      shape: shape ?? this.shape,
      fileName: fileName ?? this.fileName,
      thumbnailName: thumbnailName ?? this.thumbnailName,
      source: source ?? this.source,
      filmedAt: filmedAt ?? this.filmedAt,
      galleryUri: galleryUri ?? this.galleryUri,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (shape.present) {
      map['shape'] = Variable<String>(
        $ClipsTable.$convertershape.toSql(shape.value),
      );
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (thumbnailName.present) {
      map['thumbnail_name'] = Variable<String>(thumbnailName.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $ClipsTable.$convertersource.toSql(source.value),
      );
    }
    if (filmedAt.present) {
      map['filmed_at'] = Variable<String>(filmedAt.value);
    }
    if (galleryUri.present) {
      map['gallery_uri'] = Variable<String>(galleryUri.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ClipsCompanion(')
          ..write('day: $day, ')
          ..write('shape: $shape, ')
          ..write('fileName: $fileName, ')
          ..write('thumbnailName: $thumbnailName, ')
          ..write('source: $source, ')
          ..write('filmedAt: $filmedAt, ')
          ..write('galleryUri: $galleryUri, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ClipDatabase extends GeneratedDatabase {
  _$ClipDatabase(QueryExecutor e) : super(e);
  $ClipDatabaseManager get managers => $ClipDatabaseManager(this);
  late final $ClipsTable clips = $ClipsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [clips];
}

typedef $$ClipsTableCreateCompanionBuilder = ClipsCompanion Function({
  required String day,
  required ClipShape shape,
  required String fileName,
  Value<String?> thumbnailName,
  required ClipSource source,
  Value<String?> filmedAt,
  Value<String?> galleryUri,
  required String createdAt,
  required String updatedAt,
  Value<int> rowid,
});
typedef $$ClipsTableUpdateCompanionBuilder = ClipsCompanion Function({
  Value<String> day,
  Value<ClipShape> shape,
  Value<String> fileName,
  Value<String?> thumbnailName,
  Value<ClipSource> source,
  Value<String?> filmedAt,
  Value<String?> galleryUri,
  Value<String> createdAt,
  Value<String> updatedAt,
  Value<int> rowid,
});

class $$ClipsTableFilterComposer extends Composer<_$ClipDatabase, $ClipsTable> {
  $$ClipsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ClipShape, ClipShape, String> get shape =>
      $composableBuilder(
        column: $table.shape,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailName => $composableBuilder(
    column: $table.thumbnailName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ClipSource, ClipSource, String> get source =>
      $composableBuilder(
        column: $table.source,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get filmedAt => $composableBuilder(
    column: $table.filmedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get galleryUri => $composableBuilder(
    column: $table.galleryUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ClipsTableOrderingComposer
    extends Composer<_$ClipDatabase, $ClipsTable> {
  $$ClipsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shape => $composableBuilder(
    column: $table.shape,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailName => $composableBuilder(
    column: $table.thumbnailName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filmedAt => $composableBuilder(
    column: $table.filmedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get galleryUri => $composableBuilder(
    column: $table.galleryUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ClipsTableAnnotationComposer
    extends Composer<_$ClipDatabase, $ClipsTable> {
  $$ClipsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ClipShape, String> get shape =>
      $composableBuilder(column: $table.shape, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get thumbnailName => $composableBuilder(
    column: $table.thumbnailName,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ClipSource, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get filmedAt =>
      $composableBuilder(column: $table.filmedAt, builder: (column) => column);

  GeneratedColumn<String> get galleryUri => $composableBuilder(
    column: $table.galleryUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ClipsTableTableManager
    extends
        RootTableManager<
          _$ClipDatabase,
          $ClipsTable,
          Clip,
          $$ClipsTableFilterComposer,
          $$ClipsTableOrderingComposer,
          $$ClipsTableAnnotationComposer,
          $$ClipsTableCreateCompanionBuilder,
          $$ClipsTableUpdateCompanionBuilder,
          (Clip, BaseReferences<_$ClipDatabase, $ClipsTable, Clip>),
          Clip,
          PrefetchHooks Function()
        > {
  $$ClipsTableTableManager(_$ClipDatabase db, $ClipsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ClipsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ClipsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ClipsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<ClipShape> shape = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String?> thumbnailName = const Value.absent(),
                Value<ClipSource> source = const Value.absent(),
                Value<String?> filmedAt = const Value.absent(),
                Value<String?> galleryUri = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ClipsCompanion(
                day: day,
                shape: shape,
                fileName: fileName,
                thumbnailName: thumbnailName,
                source: source,
                filmedAt: filmedAt,
                galleryUri: galleryUri,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required ClipShape shape,
                required String fileName,
                Value<String?> thumbnailName = const Value.absent(),
                required ClipSource source,
                Value<String?> filmedAt = const Value.absent(),
                Value<String?> galleryUri = const Value.absent(),
                required String createdAt,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ClipsCompanion.insert(
                day: day,
                shape: shape,
                fileName: fileName,
                thumbnailName: thumbnailName,
                source: source,
                filmedAt: filmedAt,
                galleryUri: galleryUri,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ClipsTable, Clip>(table),
                  BaseReferences<_$ClipDatabase, $ClipsTable, Clip>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ClipsTableProcessedTableManager =
    ProcessedTableManager<
      _$ClipDatabase,
      $ClipsTable,
      Clip,
      $$ClipsTableFilterComposer,
      $$ClipsTableOrderingComposer,
      $$ClipsTableAnnotationComposer,
      $$ClipsTableCreateCompanionBuilder,
      $$ClipsTableUpdateCompanionBuilder,
      (Clip, BaseReferences<_$ClipDatabase, $ClipsTable, Clip>),
      Clip,
      PrefetchHooks Function()
    >;

class $ClipDatabaseManager {
  final _$ClipDatabase _db;
  $ClipDatabaseManager(this._db);
  $$ClipsTableTableManager get clips =>
      $$ClipsTableTableManager(_db, _db.clips);
}
