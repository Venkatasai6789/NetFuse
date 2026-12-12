// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'netfuse_db.dart';

// ignore_for_file: type=lint
class $UsageDailyTable extends UsageDaily
    with TableInfo<$UsageDailyTable, UsageDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UsageDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _linkIdMeta = const VerificationMeta('linkId');
  @override
  late final GeneratedColumn<String> linkId = GeneratedColumn<String>(
    'link_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesDownMeta = const VerificationMeta(
    'bytesDown',
  );
  @override
  late final GeneratedColumn<int> bytesDown = GeneratedColumn<int>(
    'bytes_down',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesUpMeta = const VerificationMeta(
    'bytesUp',
  );
  @override
  late final GeneratedColumn<int> bytesUp = GeneratedColumn<int>(
    'bytes_up',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [linkId, day, bytesDown, bytesUp];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'usage_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<UsageDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('link_id')) {
      context.handle(
        _linkIdMeta,
        linkId.isAcceptableOrUnknown(data['link_id']!, _linkIdMeta),
      );
    } else if (isInserting) {
      context.missing(_linkIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('bytes_down')) {
      context.handle(
        _bytesDownMeta,
        bytesDown.isAcceptableOrUnknown(data['bytes_down']!, _bytesDownMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesDownMeta);
    }
    if (data.containsKey('bytes_up')) {
      context.handle(
        _bytesUpMeta,
        bytesUp.isAcceptableOrUnknown(data['bytes_up']!, _bytesUpMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesUpMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {linkId, day};
  @override
  UsageDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UsageDailyData(
      linkId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link_id'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      bytesDown: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_down'],
      )!,
      bytesUp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_up'],
      )!,
    );
  }

  @override
  $UsageDailyTable createAlias(String alias) {
    return $UsageDailyTable(attachedDatabase, alias);
  }
}

class UsageDailyData extends DataClass implements Insertable<UsageDailyData> {
  final String linkId;
  final DateTime day;
  final int bytesDown;
  final int bytesUp;
  const UsageDailyData({
    required this.linkId,
    required this.day,
    required this.bytesDown,
    required this.bytesUp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['link_id'] = Variable<String>(linkId);
    map['day'] = Variable<DateTime>(day);
    map['bytes_down'] = Variable<int>(bytesDown);
    map['bytes_up'] = Variable<int>(bytesUp);
    return map;
  }

  UsageDailyCompanion toCompanion(bool nullToAbsent) {
    return UsageDailyCompanion(
      linkId: Value(linkId),
      day: Value(day),
      bytesDown: Value(bytesDown),
      bytesUp: Value(bytesUp),
    );
  }

  factory UsageDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UsageDailyData(
      linkId: serializer.fromJson<String>(json['linkId']),
      day: serializer.fromJson<DateTime>(json['day']),
      bytesDown: serializer.fromJson<int>(json['bytesDown']),
      bytesUp: serializer.fromJson<int>(json['bytesUp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'linkId': serializer.toJson<String>(linkId),
      'day': serializer.toJson<DateTime>(day),
      'bytesDown': serializer.toJson<int>(bytesDown),
      'bytesUp': serializer.toJson<int>(bytesUp),
    };
  }

  UsageDailyData copyWith({
    String? linkId,
    DateTime? day,
    int? bytesDown,
    int? bytesUp,
  }) => UsageDailyData(
    linkId: linkId ?? this.linkId,
    day: day ?? this.day,
    bytesDown: bytesDown ?? this.bytesDown,
    bytesUp: bytesUp ?? this.bytesUp,
  );
  UsageDailyData copyWithCompanion(UsageDailyCompanion data) {
    return UsageDailyData(
      linkId: data.linkId.present ? data.linkId.value : this.linkId,
      day: data.day.present ? data.day.value : this.day,
      bytesDown: data.bytesDown.present ? data.bytesDown.value : this.bytesDown,
      bytesUp: data.bytesUp.present ? data.bytesUp.value : this.bytesUp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UsageDailyData(')
          ..write('linkId: $linkId, ')
          ..write('day: $day, ')
          ..write('bytesDown: $bytesDown, ')
          ..write('bytesUp: $bytesUp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(linkId, day, bytesDown, bytesUp);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UsageDailyData &&
          other.linkId == this.linkId &&
          other.day == this.day &&
          other.bytesDown == this.bytesDown &&
          other.bytesUp == this.bytesUp);
}

class UsageDailyCompanion extends UpdateCompanion<UsageDailyData> {
  final Value<String> linkId;
  final Value<DateTime> day;
  final Value<int> bytesDown;
  final Value<int> bytesUp;
  final Value<int> rowid;
  const UsageDailyCompanion({
    this.linkId = const Value.absent(),
    this.day = const Value.absent(),
    this.bytesDown = const Value.absent(),
    this.bytesUp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UsageDailyCompanion.insert({
    required String linkId,
    required DateTime day,
    required int bytesDown,
    required int bytesUp,
    this.rowid = const Value.absent(),
  }) : linkId = Value(linkId),
       day = Value(day),
       bytesDown = Value(bytesDown),
       bytesUp = Value(bytesUp);
  static Insertable<UsageDailyData> custom({
    Expression<String>? linkId,
    Expression<DateTime>? day,
    Expression<int>? bytesDown,
    Expression<int>? bytesUp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (linkId != null) 'link_id': linkId,
      if (day != null) 'day': day,
      if (bytesDown != null) 'bytes_down': bytesDown,
      if (bytesUp != null) 'bytes_up': bytesUp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UsageDailyCompanion copyWith({
    Value<String>? linkId,
    Value<DateTime>? day,
    Value<int>? bytesDown,
    Value<int>? bytesUp,
    Value<int>? rowid,
  }) {
    return UsageDailyCompanion(
      linkId: linkId ?? this.linkId,
      day: day ?? this.day,
      bytesDown: bytesDown ?? this.bytesDown,
      bytesUp: bytesUp ?? this.bytesUp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (linkId.present) {
      map['link_id'] = Variable<String>(linkId.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (bytesDown.present) {
      map['bytes_down'] = Variable<int>(bytesDown.value);
    }
    if (bytesUp.present) {
      map['bytes_up'] = Variable<int>(bytesUp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UsageDailyCompanion(')
          ..write('linkId: $linkId, ')
          ..write('day: $day, ')
          ..write('bytesDown: $bytesDown, ')
          ..write('bytesUp: $bytesUp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionLogTable extends SessionLog
    with TableInfo<$SessionLogTable, SessionLogData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionLogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _perLinkJsonMeta = const VerificationMeta(
    'perLinkJson',
  );
  @override
  late final GeneratedColumn<String> perLinkJson = GeneratedColumn<String>(
    'per_link_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _avgDownMbpsMeta = const VerificationMeta(
    'avgDownMbps',
  );
  @override
  late final GeneratedColumn<double> avgDownMbps = GeneratedColumn<double>(
    'avg_down_mbps',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAt,
    durationSec,
    perLinkJson,
    avgDownMbps,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionLogData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecMeta);
    }
    if (data.containsKey('per_link_json')) {
      context.handle(
        _perLinkJsonMeta,
        perLinkJson.isAcceptableOrUnknown(
          data['per_link_json']!,
          _perLinkJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_perLinkJsonMeta);
    }
    if (data.containsKey('avg_down_mbps')) {
      context.handle(
        _avgDownMbpsMeta,
        avgDownMbps.isAcceptableOrUnknown(
          data['avg_down_mbps']!,
          _avgDownMbpsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_avgDownMbpsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionLogData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionLogData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
      perLinkJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}per_link_json'],
      )!,
      avgDownMbps: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}avg_down_mbps'],
      )!,
    );
  }

  @override
  $SessionLogTable createAlias(String alias) {
    return $SessionLogTable(attachedDatabase, alias);
  }
}

class SessionLogData extends DataClass implements Insertable<SessionLogData> {
  final int id;
  final DateTime startedAt;
  final int durationSec;
  final String perLinkJson;
  final double avgDownMbps;
  const SessionLogData({
    required this.id,
    required this.startedAt,
    required this.durationSec,
    required this.perLinkJson,
    required this.avgDownMbps,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['duration_sec'] = Variable<int>(durationSec);
    map['per_link_json'] = Variable<String>(perLinkJson);
    map['avg_down_mbps'] = Variable<double>(avgDownMbps);
    return map;
  }

  SessionLogCompanion toCompanion(bool nullToAbsent) {
    return SessionLogCompanion(
      id: Value(id),
      startedAt: Value(startedAt),
      durationSec: Value(durationSec),
      perLinkJson: Value(perLinkJson),
      avgDownMbps: Value(avgDownMbps),
    );
  }

  factory SessionLogData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionLogData(
      id: serializer.fromJson<int>(json['id']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
      perLinkJson: serializer.fromJson<String>(json['perLinkJson']),
      avgDownMbps: serializer.fromJson<double>(json['avgDownMbps']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'durationSec': serializer.toJson<int>(durationSec),
      'perLinkJson': serializer.toJson<String>(perLinkJson),
      'avgDownMbps': serializer.toJson<double>(avgDownMbps),
    };
  }

  SessionLogData copyWith({
    int? id,
    DateTime? startedAt,
    int? durationSec,
    String? perLinkJson,
    double? avgDownMbps,
  }) => SessionLogData(
    id: id ?? this.id,
    startedAt: startedAt ?? this.startedAt,
    durationSec: durationSec ?? this.durationSec,
    perLinkJson: perLinkJson ?? this.perLinkJson,
    avgDownMbps: avgDownMbps ?? this.avgDownMbps,
  );
  SessionLogData copyWithCompanion(SessionLogCompanion data) {
    return SessionLogData(
      id: data.id.present ? data.id.value : this.id,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
      perLinkJson: data.perLinkJson.present
          ? data.perLinkJson.value
          : this.perLinkJson,
      avgDownMbps: data.avgDownMbps.present
          ? data.avgDownMbps.value
          : this.avgDownMbps,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogData(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('perLinkJson: $perLinkJson, ')
          ..write('avgDownMbps: $avgDownMbps')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, startedAt, durationSec, perLinkJson, avgDownMbps);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionLogData &&
          other.id == this.id &&
          other.startedAt == this.startedAt &&
          other.durationSec == this.durationSec &&
          other.perLinkJson == this.perLinkJson &&
          other.avgDownMbps == this.avgDownMbps);
}

class SessionLogCompanion extends UpdateCompanion<SessionLogData> {
  final Value<int> id;
  final Value<DateTime> startedAt;
  final Value<int> durationSec;
  final Value<String> perLinkJson;
  final Value<double> avgDownMbps;
  const SessionLogCompanion({
    this.id = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.perLinkJson = const Value.absent(),
    this.avgDownMbps = const Value.absent(),
  });
  SessionLogCompanion.insert({
    this.id = const Value.absent(),
    required DateTime startedAt,
    required int durationSec,
    required String perLinkJson,
    required double avgDownMbps,
  }) : startedAt = Value(startedAt),
       durationSec = Value(durationSec),
       perLinkJson = Value(perLinkJson),
       avgDownMbps = Value(avgDownMbps);
  static Insertable<SessionLogData> custom({
    Expression<int>? id,
    Expression<DateTime>? startedAt,
    Expression<int>? durationSec,
    Expression<String>? perLinkJson,
    Expression<double>? avgDownMbps,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAt != null) 'started_at': startedAt,
      if (durationSec != null) 'duration_sec': durationSec,
      if (perLinkJson != null) 'per_link_json': perLinkJson,
      if (avgDownMbps != null) 'avg_down_mbps': avgDownMbps,
    });
  }

  SessionLogCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? startedAt,
    Value<int>? durationSec,
    Value<String>? perLinkJson,
    Value<double>? avgDownMbps,
  }) {
    return SessionLogCompanion(
      id: id ?? this.id,
      startedAt: startedAt ?? this.startedAt,
      durationSec: durationSec ?? this.durationSec,
      perLinkJson: perLinkJson ?? this.perLinkJson,
      avgDownMbps: avgDownMbps ?? this.avgDownMbps,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (perLinkJson.present) {
      map['per_link_json'] = Variable<String>(perLinkJson.value);
    }
    if (avgDownMbps.present) {
      map['avg_down_mbps'] = Variable<double>(avgDownMbps.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogCompanion(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('perLinkJson: $perLinkJson, ')
          ..write('avgDownMbps: $avgDownMbps')
          ..write(')'))
        .toString();
  }
}

class $ErrorLogTableTable extends ErrorLogTable
    with TableInfo<$ErrorLogTableTable, ErrorLogTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ErrorLogTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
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
  static const VerificationMeta _severityMeta = const VerificationMeta(
    'severity',
  );
  @override
  late final GeneratedColumn<String> severity = GeneratedColumn<String>(
    'severity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contextJsonMeta = const VerificationMeta(
    'contextJson',
  );
  @override
  late final GeneratedColumn<String> contextJson = GeneratedColumn<String>(
    'context_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    code,
    severity,
    contextJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'error_log_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ErrorLogTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('severity')) {
      context.handle(
        _severityMeta,
        severity.isAcceptableOrUnknown(data['severity']!, _severityMeta),
      );
    } else if (isInserting) {
      context.missing(_severityMeta);
    }
    if (data.containsKey('context_json')) {
      context.handle(
        _contextJsonMeta,
        contextJson.isAcceptableOrUnknown(
          data['context_json']!,
          _contextJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contextJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ErrorLogTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ErrorLogTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      severity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}severity'],
      )!,
      contextJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}context_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ErrorLogTableTable createAlias(String alias) {
    return $ErrorLogTableTable(attachedDatabase, alias);
  }
}

class ErrorLogTableData extends DataClass
    implements Insertable<ErrorLogTableData> {
  final int id;
  final String code;
  final String severity;
  final String contextJson;
  final DateTime createdAt;
  const ErrorLogTableData({
    required this.id,
    required this.code,
    required this.severity,
    required this.contextJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['code'] = Variable<String>(code);
    map['severity'] = Variable<String>(severity);
    map['context_json'] = Variable<String>(contextJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ErrorLogTableCompanion toCompanion(bool nullToAbsent) {
    return ErrorLogTableCompanion(
      id: Value(id),
      code: Value(code),
      severity: Value(severity),
      contextJson: Value(contextJson),
      createdAt: Value(createdAt),
    );
  }

  factory ErrorLogTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ErrorLogTableData(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      severity: serializer.fromJson<String>(json['severity']),
      contextJson: serializer.fromJson<String>(json['contextJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String>(code),
      'severity': serializer.toJson<String>(severity),
      'contextJson': serializer.toJson<String>(contextJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ErrorLogTableData copyWith({
    int? id,
    String? code,
    String? severity,
    String? contextJson,
    DateTime? createdAt,
  }) => ErrorLogTableData(
    id: id ?? this.id,
    code: code ?? this.code,
    severity: severity ?? this.severity,
    contextJson: contextJson ?? this.contextJson,
    createdAt: createdAt ?? this.createdAt,
  );
  ErrorLogTableData copyWithCompanion(ErrorLogTableCompanion data) {
    return ErrorLogTableData(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      severity: data.severity.present ? data.severity.value : this.severity,
      contextJson: data.contextJson.present
          ? data.contextJson.value
          : this.contextJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ErrorLogTableData(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('severity: $severity, ')
          ..write('contextJson: $contextJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, severity, contextJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ErrorLogTableData &&
          other.id == this.id &&
          other.code == this.code &&
          other.severity == this.severity &&
          other.contextJson == this.contextJson &&
          other.createdAt == this.createdAt);
}

class ErrorLogTableCompanion extends UpdateCompanion<ErrorLogTableData> {
  final Value<int> id;
  final Value<String> code;
  final Value<String> severity;
  final Value<String> contextJson;
  final Value<DateTime> createdAt;
  const ErrorLogTableCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.severity = const Value.absent(),
    this.contextJson = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ErrorLogTableCompanion.insert({
    this.id = const Value.absent(),
    required String code,
    required String severity,
    required String contextJson,
    required DateTime createdAt,
  }) : code = Value(code),
       severity = Value(severity),
       contextJson = Value(contextJson),
       createdAt = Value(createdAt);
  static Insertable<ErrorLogTableData> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? severity,
    Expression<String>? contextJson,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (severity != null) 'severity': severity,
      if (contextJson != null) 'context_json': contextJson,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ErrorLogTableCompanion copyWith({
    Value<int>? id,
    Value<String>? code,
    Value<String>? severity,
    Value<String>? contextJson,
    Value<DateTime>? createdAt,
  }) {
    return ErrorLogTableCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      severity: severity ?? this.severity,
      contextJson: contextJson ?? this.contextJson,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (severity.present) {
      map['severity'] = Variable<String>(severity.value);
    }
    if (contextJson.present) {
      map['context_json'] = Variable<String>(contextJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ErrorLogTableCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('severity: $severity, ')
          ..write('contextJson: $contextJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $BoostJobsTable extends BoostJobs
    with TableInfo<$BoostJobsTable, BoostJob> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BoostJobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publicUriMeta = const VerificationMeta(
    'publicUri',
  );
  @override
  late final GeneratedColumn<String> publicUri = GeneratedColumn<String>(
    'public_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _streamUrlMeta = const VerificationMeta(
    'streamUrl',
  );
  @override
  late final GeneratedColumn<String> streamUrl = GeneratedColumn<String>(
    'stream_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _downloadedBytesMeta = const VerificationMeta(
    'downloadedBytes',
  );
  @override
  late final GeneratedColumn<int> downloadedBytes = GeneratedColumn<int>(
    'downloaded_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _allowCellularMeta = const VerificationMeta(
    'allowCellular',
  );
  @override
  late final GeneratedColumn<bool> allowCellular = GeneratedColumn<bool>(
    'allow_cellular',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("allow_cellular" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _seedOnWifiMeta = const VerificationMeta(
    'seedOnWifi',
  );
  @override
  late final GeneratedColumn<bool> seedOnWifi = GeneratedColumn<bool>(
    'seed_on_wifi',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("seed_on_wifi" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _keepOfflineMeta = const VerificationMeta(
    'keepOffline',
  );
  @override
  late final GeneratedColumn<bool> keepOffline = GeneratedColumn<bool>(
    'keep_offline',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("keep_offline" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _errorCodeMeta = const VerificationMeta(
    'errorCode',
  );
  @override
  late final GeneratedColumn<String> errorCode = GeneratedColumn<String>(
    'error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    kind,
    status,
    sourceUrl,
    localPath,
    publicUri,
    streamUrl,
    totalBytes,
    downloadedBytes,
    allowCellular,
    seedOnWifi,
    keepOffline,
    errorCode,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'boost_jobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<BoostJob> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('public_uri')) {
      context.handle(
        _publicUriMeta,
        publicUri.isAcceptableOrUnknown(data['public_uri']!, _publicUriMeta),
      );
    }
    if (data.containsKey('stream_url')) {
      context.handle(
        _streamUrlMeta,
        streamUrl.isAcceptableOrUnknown(data['stream_url']!, _streamUrlMeta),
      );
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    }
    if (data.containsKey('downloaded_bytes')) {
      context.handle(
        _downloadedBytesMeta,
        downloadedBytes.isAcceptableOrUnknown(
          data['downloaded_bytes']!,
          _downloadedBytesMeta,
        ),
      );
    }
    if (data.containsKey('allow_cellular')) {
      context.handle(
        _allowCellularMeta,
        allowCellular.isAcceptableOrUnknown(
          data['allow_cellular']!,
          _allowCellularMeta,
        ),
      );
    }
    if (data.containsKey('seed_on_wifi')) {
      context.handle(
        _seedOnWifiMeta,
        seedOnWifi.isAcceptableOrUnknown(
          data['seed_on_wifi']!,
          _seedOnWifiMeta,
        ),
      );
    }
    if (data.containsKey('keep_offline')) {
      context.handle(
        _keepOfflineMeta,
        keepOffline.isAcceptableOrUnknown(
          data['keep_offline']!,
          _keepOfflineMeta,
        ),
      );
    }
    if (data.containsKey('error_code')) {
      context.handle(
        _errorCodeMeta,
        errorCode.isAcceptableOrUnknown(data['error_code']!, _errorCodeMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BoostJob map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BoostJob(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      publicUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}public_uri'],
      ),
      streamUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stream_url'],
      ),
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      downloadedBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}downloaded_bytes'],
      )!,
      allowCellular: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}allow_cellular'],
      )!,
      seedOnWifi: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}seed_on_wifi'],
      )!,
      keepOffline: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}keep_offline'],
      )!,
      errorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_code'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $BoostJobsTable createAlias(String alias) {
    return $BoostJobsTable(attachedDatabase, alias);
  }
}

class BoostJob extends DataClass implements Insertable<BoostJob> {
  final String id;
  final String title;
  final String kind;
  final String status;
  final String sourceUrl;
  final String? localPath;
  final String? publicUri;
  final String? streamUrl;
  final int totalBytes;
  final int downloadedBytes;
  final bool allowCellular;
  final bool seedOnWifi;
  final bool keepOffline;
  final String? errorCode;
  final int createdAtMs;
  final int updatedAtMs;
  const BoostJob({
    required this.id,
    required this.title,
    required this.kind,
    required this.status,
    required this.sourceUrl,
    this.localPath,
    this.publicUri,
    this.streamUrl,
    required this.totalBytes,
    required this.downloadedBytes,
    required this.allowCellular,
    required this.seedOnWifi,
    required this.keepOffline,
    this.errorCode,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    map['source_url'] = Variable<String>(sourceUrl);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || publicUri != null) {
      map['public_uri'] = Variable<String>(publicUri);
    }
    if (!nullToAbsent || streamUrl != null) {
      map['stream_url'] = Variable<String>(streamUrl);
    }
    map['total_bytes'] = Variable<int>(totalBytes);
    map['downloaded_bytes'] = Variable<int>(downloadedBytes);
    map['allow_cellular'] = Variable<bool>(allowCellular);
    map['seed_on_wifi'] = Variable<bool>(seedOnWifi);
    map['keep_offline'] = Variable<bool>(keepOffline);
    if (!nullToAbsent || errorCode != null) {
      map['error_code'] = Variable<String>(errorCode);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  BoostJobsCompanion toCompanion(bool nullToAbsent) {
    return BoostJobsCompanion(
      id: Value(id),
      title: Value(title),
      kind: Value(kind),
      status: Value(status),
      sourceUrl: Value(sourceUrl),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      publicUri: publicUri == null && nullToAbsent
          ? const Value.absent()
          : Value(publicUri),
      streamUrl: streamUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(streamUrl),
      totalBytes: Value(totalBytes),
      downloadedBytes: Value(downloadedBytes),
      allowCellular: Value(allowCellular),
      seedOnWifi: Value(seedOnWifi),
      keepOffline: Value(keepOffline),
      errorCode: errorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(errorCode),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory BoostJob.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BoostJob(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      publicUri: serializer.fromJson<String?>(json['publicUri']),
      streamUrl: serializer.fromJson<String?>(json['streamUrl']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      downloadedBytes: serializer.fromJson<int>(json['downloadedBytes']),
      allowCellular: serializer.fromJson<bool>(json['allowCellular']),
      seedOnWifi: serializer.fromJson<bool>(json['seedOnWifi']),
      keepOffline: serializer.fromJson<bool>(json['keepOffline']),
      errorCode: serializer.fromJson<String?>(json['errorCode']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'localPath': serializer.toJson<String?>(localPath),
      'publicUri': serializer.toJson<String?>(publicUri),
      'streamUrl': serializer.toJson<String?>(streamUrl),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'downloadedBytes': serializer.toJson<int>(downloadedBytes),
      'allowCellular': serializer.toJson<bool>(allowCellular),
      'seedOnWifi': serializer.toJson<bool>(seedOnWifi),
      'keepOffline': serializer.toJson<bool>(keepOffline),
      'errorCode': serializer.toJson<String?>(errorCode),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  BoostJob copyWith({
    String? id,
    String? title,
    String? kind,
    String? status,
    String? sourceUrl,
    Value<String?> localPath = const Value.absent(),
    Value<String?> publicUri = const Value.absent(),
    Value<String?> streamUrl = const Value.absent(),
    int? totalBytes,
    int? downloadedBytes,
    bool? allowCellular,
    bool? seedOnWifi,
    bool? keepOffline,
    Value<String?> errorCode = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
  }) => BoostJob(
    id: id ?? this.id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    sourceUrl: sourceUrl ?? this.sourceUrl,
    localPath: localPath.present ? localPath.value : this.localPath,
    publicUri: publicUri.present ? publicUri.value : this.publicUri,
    streamUrl: streamUrl.present ? streamUrl.value : this.streamUrl,
    totalBytes: totalBytes ?? this.totalBytes,
    downloadedBytes: downloadedBytes ?? this.downloadedBytes,
    allowCellular: allowCellular ?? this.allowCellular,
    seedOnWifi: seedOnWifi ?? this.seedOnWifi,
    keepOffline: keepOffline ?? this.keepOffline,
    errorCode: errorCode.present ? errorCode.value : this.errorCode,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  BoostJob copyWithCompanion(BoostJobsCompanion data) {
    return BoostJob(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      publicUri: data.publicUri.present ? data.publicUri.value : this.publicUri,
      streamUrl: data.streamUrl.present ? data.streamUrl.value : this.streamUrl,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      downloadedBytes: data.downloadedBytes.present
          ? data.downloadedBytes.value
          : this.downloadedBytes,
      allowCellular: data.allowCellular.present
          ? data.allowCellular.value
          : this.allowCellular,
      seedOnWifi: data.seedOnWifi.present
          ? data.seedOnWifi.value
          : this.seedOnWifi,
      keepOffline: data.keepOffline.present
          ? data.keepOffline.value
          : this.keepOffline,
      errorCode: data.errorCode.present ? data.errorCode.value : this.errorCode,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BoostJob(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('localPath: $localPath, ')
          ..write('publicUri: $publicUri, ')
          ..write('streamUrl: $streamUrl, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('allowCellular: $allowCellular, ')
          ..write('seedOnWifi: $seedOnWifi, ')
          ..write('keepOffline: $keepOffline, ')
          ..write('errorCode: $errorCode, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    kind,
    status,
    sourceUrl,
    localPath,
    publicUri,
    streamUrl,
    totalBytes,
    downloadedBytes,
    allowCellular,
    seedOnWifi,
    keepOffline,
    errorCode,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BoostJob &&
          other.id == this.id &&
          other.title == this.title &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.sourceUrl == this.sourceUrl &&
          other.localPath == this.localPath &&
          other.publicUri == this.publicUri &&
          other.streamUrl == this.streamUrl &&
          other.totalBytes == this.totalBytes &&
          other.downloadedBytes == this.downloadedBytes &&
          other.allowCellular == this.allowCellular &&
          other.seedOnWifi == this.seedOnWifi &&
          other.keepOffline == this.keepOffline &&
          other.errorCode == this.errorCode &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class BoostJobsCompanion extends UpdateCompanion<BoostJob> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> kind;
  final Value<String> status;
  final Value<String> sourceUrl;
  final Value<String?> localPath;
  final Value<String?> publicUri;
  final Value<String?> streamUrl;
  final Value<int> totalBytes;
  final Value<int> downloadedBytes;
  final Value<bool> allowCellular;
  final Value<bool> seedOnWifi;
  final Value<bool> keepOffline;
  final Value<String?> errorCode;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const BoostJobsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.localPath = const Value.absent(),
    this.publicUri = const Value.absent(),
    this.streamUrl = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.allowCellular = const Value.absent(),
    this.seedOnWifi = const Value.absent(),
    this.keepOffline = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BoostJobsCompanion.insert({
    required String id,
    required String title,
    required String kind,
    required String status,
    required String sourceUrl,
    this.localPath = const Value.absent(),
    this.publicUri = const Value.absent(),
    this.streamUrl = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.allowCellular = const Value.absent(),
    this.seedOnWifi = const Value.absent(),
    this.keepOffline = const Value.absent(),
    this.errorCode = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       kind = Value(kind),
       status = Value(status),
       sourceUrl = Value(sourceUrl),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<BoostJob> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? sourceUrl,
    Expression<String>? localPath,
    Expression<String>? publicUri,
    Expression<String>? streamUrl,
    Expression<int>? totalBytes,
    Expression<int>? downloadedBytes,
    Expression<bool>? allowCellular,
    Expression<bool>? seedOnWifi,
    Expression<bool>? keepOffline,
    Expression<String>? errorCode,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (localPath != null) 'local_path': localPath,
      if (publicUri != null) 'public_uri': publicUri,
      if (streamUrl != null) 'stream_url': streamUrl,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (downloadedBytes != null) 'downloaded_bytes': downloadedBytes,
      if (allowCellular != null) 'allow_cellular': allowCellular,
      if (seedOnWifi != null) 'seed_on_wifi': seedOnWifi,
      if (keepOffline != null) 'keep_offline': keepOffline,
      if (errorCode != null) 'error_code': errorCode,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BoostJobsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? kind,
    Value<String>? status,
    Value<String>? sourceUrl,
    Value<String?>? localPath,
    Value<String?>? publicUri,
    Value<String?>? streamUrl,
    Value<int>? totalBytes,
    Value<int>? downloadedBytes,
    Value<bool>? allowCellular,
    Value<bool>? seedOnWifi,
    Value<bool>? keepOffline,
    Value<String?>? errorCode,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return BoostJobsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      localPath: localPath ?? this.localPath,
      publicUri: publicUri ?? this.publicUri,
      streamUrl: streamUrl ?? this.streamUrl,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      allowCellular: allowCellular ?? this.allowCellular,
      seedOnWifi: seedOnWifi ?? this.seedOnWifi,
      keepOffline: keepOffline ?? this.keepOffline,
      errorCode: errorCode ?? this.errorCode,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (publicUri.present) {
      map['public_uri'] = Variable<String>(publicUri.value);
    }
    if (streamUrl.present) {
      map['stream_url'] = Variable<String>(streamUrl.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (downloadedBytes.present) {
      map['downloaded_bytes'] = Variable<int>(downloadedBytes.value);
    }
    if (allowCellular.present) {
      map['allow_cellular'] = Variable<bool>(allowCellular.value);
    }
    if (seedOnWifi.present) {
      map['seed_on_wifi'] = Variable<bool>(seedOnWifi.value);
    }
    if (keepOffline.present) {
      map['keep_offline'] = Variable<bool>(keepOffline.value);
    }
    if (errorCode.present) {
      map['error_code'] = Variable<String>(errorCode.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BoostJobsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('localPath: $localPath, ')
          ..write('publicUri: $publicUri, ')
          ..write('streamUrl: $streamUrl, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('allowCellular: $allowCellular, ')
          ..write('seedOnWifi: $seedOnWifi, ')
          ..write('keepOffline: $keepOffline, ')
          ..write('errorCode: $errorCode, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$NetFuseDb extends GeneratedDatabase {
  _$NetFuseDb(QueryExecutor e) : super(e);
  $NetFuseDbManager get managers => $NetFuseDbManager(this);
  late final $UsageDailyTable usageDaily = $UsageDailyTable(this);
  late final $SessionLogTable sessionLog = $SessionLogTable(this);
  late final $ErrorLogTableTable errorLogTable = $ErrorLogTableTable(this);
  late final $BoostJobsTable boostJobs = $BoostJobsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    usageDaily,
    sessionLog,
    errorLogTable,
    boostJobs,
  ];
}

typedef $$UsageDailyTableCreateCompanionBuilder = UsageDailyCompanion Function({
  required String linkId,
  required DateTime day,
  required int bytesDown,
  required int bytesUp,
  Value<int> rowid,
});
typedef $$UsageDailyTableUpdateCompanionBuilder = UsageDailyCompanion Function({
  Value<String> linkId,
  Value<DateTime> day,
  Value<int> bytesDown,
  Value<int> bytesUp,
  Value<int> rowid,
});

class $$UsageDailyTableFilterComposer
    extends Composer<_$NetFuseDb, $UsageDailyTable> {
  $$UsageDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get linkId => $composableBuilder(
    column: $table.linkId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesDown => $composableBuilder(
    column: $table.bytesDown,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesUp => $composableBuilder(
    column: $table.bytesUp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UsageDailyTableOrderingComposer
    extends Composer<_$NetFuseDb, $UsageDailyTable> {
  $$UsageDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get linkId => $composableBuilder(
    column: $table.linkId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesDown => $composableBuilder(
    column: $table.bytesDown,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesUp => $composableBuilder(
    column: $table.bytesUp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UsageDailyTableAnnotationComposer
    extends Composer<_$NetFuseDb, $UsageDailyTable> {
  $$UsageDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get linkId =>
      $composableBuilder(column: $table.linkId, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get bytesDown =>
      $composableBuilder(column: $table.bytesDown, builder: (column) => column);

  GeneratedColumn<int> get bytesUp =>
      $composableBuilder(column: $table.bytesUp, builder: (column) => column);
}

class $$UsageDailyTableTableManager
    extends
        RootTableManager<
          _$NetFuseDb,
          $UsageDailyTable,
          UsageDailyData,
          $$UsageDailyTableFilterComposer,
          $$UsageDailyTableOrderingComposer,
          $$UsageDailyTableAnnotationComposer,
          $$UsageDailyTableCreateCompanionBuilder,
          $$UsageDailyTableUpdateCompanionBuilder,
          (
            UsageDailyData,
            BaseReferences<_$NetFuseDb, $UsageDailyTable, UsageDailyData>,
          ),
          UsageDailyData,
          PrefetchHooks Function()
        > {
  $$UsageDailyTableTableManager(_$NetFuseDb db, $UsageDailyTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UsageDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UsageDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UsageDailyTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> linkId = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<int> bytesDown = const Value.absent(),
                Value<int> bytesUp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UsageDailyCompanion(
                linkId: linkId,
                day: day,
                bytesDown: bytesDown,
                bytesUp: bytesUp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String linkId,
                required DateTime day,
                required int bytesDown,
                required int bytesUp,
                Value<int> rowid = const Value.absent(),
              }) => UsageDailyCompanion.insert(
                linkId: linkId,
                day: day,
                bytesDown: bytesDown,
                bytesUp: bytesUp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UsageDailyTable, UsageDailyData>(table),
                  BaseReferences<_$NetFuseDb, $UsageDailyTable, UsageDailyData>(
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

typedef $$UsageDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$NetFuseDb,
      $UsageDailyTable,
      UsageDailyData,
      $$UsageDailyTableFilterComposer,
      $$UsageDailyTableOrderingComposer,
      $$UsageDailyTableAnnotationComposer,
      $$UsageDailyTableCreateCompanionBuilder,
      $$UsageDailyTableUpdateCompanionBuilder,
      (
        UsageDailyData,
        BaseReferences<_$NetFuseDb, $UsageDailyTable, UsageDailyData>,
      ),
      UsageDailyData,
      PrefetchHooks Function()
    >;
typedef $$SessionLogTableCreateCompanionBuilder = SessionLogCompanion Function({
  Value<int> id,
  required DateTime startedAt,
  required int durationSec,
  required String perLinkJson,
  required double avgDownMbps,
});
typedef $$SessionLogTableUpdateCompanionBuilder = SessionLogCompanion Function({
  Value<int> id,
  Value<DateTime> startedAt,
  Value<int> durationSec,
  Value<String> perLinkJson,
  Value<double> avgDownMbps,
});

class $$SessionLogTableFilterComposer
    extends Composer<_$NetFuseDb, $SessionLogTable> {
  $$SessionLogTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get perLinkJson => $composableBuilder(
    column: $table.perLinkJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get avgDownMbps => $composableBuilder(
    column: $table.avgDownMbps,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionLogTableOrderingComposer
    extends Composer<_$NetFuseDb, $SessionLogTable> {
  $$SessionLogTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get perLinkJson => $composableBuilder(
    column: $table.perLinkJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get avgDownMbps => $composableBuilder(
    column: $table.avgDownMbps,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionLogTableAnnotationComposer
    extends Composer<_$NetFuseDb, $SessionLogTable> {
  $$SessionLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get perLinkJson => $composableBuilder(
    column: $table.perLinkJson,
    builder: (column) => column,
  );

  GeneratedColumn<double> get avgDownMbps => $composableBuilder(
    column: $table.avgDownMbps,
    builder: (column) => column,
  );
}

class $$SessionLogTableTableManager
    extends
        RootTableManager<
          _$NetFuseDb,
          $SessionLogTable,
          SessionLogData,
          $$SessionLogTableFilterComposer,
          $$SessionLogTableOrderingComposer,
          $$SessionLogTableAnnotationComposer,
          $$SessionLogTableCreateCompanionBuilder,
          $$SessionLogTableUpdateCompanionBuilder,
          (
            SessionLogData,
            BaseReferences<_$NetFuseDb, $SessionLogTable, SessionLogData>,
          ),
          SessionLogData,
          PrefetchHooks Function()
        > {
  $$SessionLogTableTableManager(_$NetFuseDb db, $SessionLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<String> perLinkJson = const Value.absent(),
                Value<double> avgDownMbps = const Value.absent(),
              }) => SessionLogCompanion(
                id: id,
                startedAt: startedAt,
                durationSec: durationSec,
                perLinkJson: perLinkJson,
                avgDownMbps: avgDownMbps,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime startedAt,
                required int durationSec,
                required String perLinkJson,
                required double avgDownMbps,
              }) => SessionLogCompanion.insert(
                id: id,
                startedAt: startedAt,
                durationSec: durationSec,
                perLinkJson: perLinkJson,
                avgDownMbps: avgDownMbps,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionLogTable, SessionLogData>(table),
                  BaseReferences<_$NetFuseDb, $SessionLogTable, SessionLogData>(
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

typedef $$SessionLogTableProcessedTableManager =
    ProcessedTableManager<
      _$NetFuseDb,
      $SessionLogTable,
      SessionLogData,
      $$SessionLogTableFilterComposer,
      $$SessionLogTableOrderingComposer,
      $$SessionLogTableAnnotationComposer,
      $$SessionLogTableCreateCompanionBuilder,
      $$SessionLogTableUpdateCompanionBuilder,
      (
        SessionLogData,
        BaseReferences<_$NetFuseDb, $SessionLogTable, SessionLogData>,
      ),
      SessionLogData,
      PrefetchHooks Function()
    >;
typedef $$ErrorLogTableTableCreateCompanionBuilder =
    ErrorLogTableCompanion Function({
      Value<int> id,
      required String code,
      required String severity,
      required String contextJson,
      required DateTime createdAt,
    });
typedef $$ErrorLogTableTableUpdateCompanionBuilder =
    ErrorLogTableCompanion Function({
      Value<int> id,
      Value<String> code,
      Value<String> severity,
      Value<String> contextJson,
      Value<DateTime> createdAt,
    });

class $$ErrorLogTableTableFilterComposer
    extends Composer<_$NetFuseDb, $ErrorLogTableTable> {
  $$ErrorLogTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get severity => $composableBuilder(
    column: $table.severity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ErrorLogTableTableOrderingComposer
    extends Composer<_$NetFuseDb, $ErrorLogTableTable> {
  $$ErrorLogTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get severity => $composableBuilder(
    column: $table.severity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ErrorLogTableTableAnnotationComposer
    extends Composer<_$NetFuseDb, $ErrorLogTableTable> {
  $$ErrorLogTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get severity =>
      $composableBuilder(column: $table.severity, builder: (column) => column);

  GeneratedColumn<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ErrorLogTableTableTableManager
    extends
        RootTableManager<
          _$NetFuseDb,
          $ErrorLogTableTable,
          ErrorLogTableData,
          $$ErrorLogTableTableFilterComposer,
          $$ErrorLogTableTableOrderingComposer,
          $$ErrorLogTableTableAnnotationComposer,
          $$ErrorLogTableTableCreateCompanionBuilder,
          $$ErrorLogTableTableUpdateCompanionBuilder,
          (
            ErrorLogTableData,
            BaseReferences<_$NetFuseDb, $ErrorLogTableTable, ErrorLogTableData>,
          ),
          ErrorLogTableData,
          PrefetchHooks Function()
        > {
  $$ErrorLogTableTableTableManager(_$NetFuseDb db, $ErrorLogTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ErrorLogTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ErrorLogTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ErrorLogTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> severity = const Value.absent(),
                Value<String> contextJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => ErrorLogTableCompanion(
                id: id,
                code: code,
                severity: severity,
                contextJson: contextJson,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String code,
                required String severity,
                required String contextJson,
                required DateTime createdAt,
              }) => ErrorLogTableCompanion.insert(
                id: id,
                code: code,
                severity: severity,
                contextJson: contextJson,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ErrorLogTableTable, ErrorLogTableData>(table),
                  BaseReferences<
                    _$NetFuseDb,
                    $ErrorLogTableTable,
                    ErrorLogTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ErrorLogTableTableProcessedTableManager =
    ProcessedTableManager<
      _$NetFuseDb,
      $ErrorLogTableTable,
      ErrorLogTableData,
      $$ErrorLogTableTableFilterComposer,
      $$ErrorLogTableTableOrderingComposer,
      $$ErrorLogTableTableAnnotationComposer,
      $$ErrorLogTableTableCreateCompanionBuilder,
      $$ErrorLogTableTableUpdateCompanionBuilder,
      (
        ErrorLogTableData,
        BaseReferences<_$NetFuseDb, $ErrorLogTableTable, ErrorLogTableData>,
      ),
      ErrorLogTableData,
      PrefetchHooks Function()
    >;
typedef $$BoostJobsTableCreateCompanionBuilder = BoostJobsCompanion Function({
  required String id,
  required String title,
  required String kind,
  required String status,
  required String sourceUrl,
  Value<String?> localPath,
  Value<String?> publicUri,
  Value<String?> streamUrl,
  Value<int> totalBytes,
  Value<int> downloadedBytes,
  Value<bool> allowCellular,
  Value<bool> seedOnWifi,
  Value<bool> keepOffline,
  Value<String?> errorCode,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> rowid,
});
typedef $$BoostJobsTableUpdateCompanionBuilder = BoostJobsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> kind,
  Value<String> status,
  Value<String> sourceUrl,
  Value<String?> localPath,
  Value<String?> publicUri,
  Value<String?> streamUrl,
  Value<int> totalBytes,
  Value<int> downloadedBytes,
  Value<bool> allowCellular,
  Value<bool> seedOnWifi,
  Value<bool> keepOffline,
  Value<String?> errorCode,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> rowid,
});

class $$BoostJobsTableFilterComposer
    extends Composer<_$NetFuseDb, $BoostJobsTable> {
  $$BoostJobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicUri => $composableBuilder(
    column: $table.publicUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get streamUrl => $composableBuilder(
    column: $table.streamUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allowCellular => $composableBuilder(
    column: $table.allowCellular,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get seedOnWifi => $composableBuilder(
    column: $table.seedOnWifi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get keepOffline => $composableBuilder(
    column: $table.keepOffline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BoostJobsTableOrderingComposer
    extends Composer<_$NetFuseDb, $BoostJobsTable> {
  $$BoostJobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicUri => $composableBuilder(
    column: $table.publicUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get streamUrl => $composableBuilder(
    column: $table.streamUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allowCellular => $composableBuilder(
    column: $table.allowCellular,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get seedOnWifi => $composableBuilder(
    column: $table.seedOnWifi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get keepOffline => $composableBuilder(
    column: $table.keepOffline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BoostJobsTableAnnotationComposer
    extends Composer<_$NetFuseDb, $BoostJobsTable> {
  $$BoostJobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get publicUri =>
      $composableBuilder(column: $table.publicUri, builder: (column) => column);

  GeneratedColumn<String> get streamUrl =>
      $composableBuilder(column: $table.streamUrl, builder: (column) => column);

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get allowCellular => $composableBuilder(
    column: $table.allowCellular,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get seedOnWifi => $composableBuilder(
    column: $table.seedOnWifi,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get keepOffline => $composableBuilder(
    column: $table.keepOffline,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorCode =>
      $composableBuilder(column: $table.errorCode, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$BoostJobsTableTableManager
    extends
        RootTableManager<
          _$NetFuseDb,
          $BoostJobsTable,
          BoostJob,
          $$BoostJobsTableFilterComposer,
          $$BoostJobsTableOrderingComposer,
          $$BoostJobsTableAnnotationComposer,
          $$BoostJobsTableCreateCompanionBuilder,
          $$BoostJobsTableUpdateCompanionBuilder,
          (BoostJob, BaseReferences<_$NetFuseDb, $BoostJobsTable, BoostJob>),
          BoostJob,
          PrefetchHooks Function()
        > {
  $$BoostJobsTableTableManager(_$NetFuseDb db, $BoostJobsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BoostJobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BoostJobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BoostJobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> sourceUrl = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> publicUri = const Value.absent(),
                Value<String?> streamUrl = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> downloadedBytes = const Value.absent(),
                Value<bool> allowCellular = const Value.absent(),
                Value<bool> seedOnWifi = const Value.absent(),
                Value<bool> keepOffline = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BoostJobsCompanion(
                id: id,
                title: title,
                kind: kind,
                status: status,
                sourceUrl: sourceUrl,
                localPath: localPath,
                publicUri: publicUri,
                streamUrl: streamUrl,
                totalBytes: totalBytes,
                downloadedBytes: downloadedBytes,
                allowCellular: allowCellular,
                seedOnWifi: seedOnWifi,
                keepOffline: keepOffline,
                errorCode: errorCode,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String kind,
                required String status,
                required String sourceUrl,
                Value<String?> localPath = const Value.absent(),
                Value<String?> publicUri = const Value.absent(),
                Value<String?> streamUrl = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> downloadedBytes = const Value.absent(),
                Value<bool> allowCellular = const Value.absent(),
                Value<bool> seedOnWifi = const Value.absent(),
                Value<bool> keepOffline = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => BoostJobsCompanion.insert(
                id: id,
                title: title,
                kind: kind,
                status: status,
                sourceUrl: sourceUrl,
                localPath: localPath,
                publicUri: publicUri,
                streamUrl: streamUrl,
                totalBytes: totalBytes,
                downloadedBytes: downloadedBytes,
                allowCellular: allowCellular,
                seedOnWifi: seedOnWifi,
                keepOffline: keepOffline,
                errorCode: errorCode,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BoostJobsTable, BoostJob>(table),
                  BaseReferences<_$NetFuseDb, $BoostJobsTable, BoostJob>(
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

typedef $$BoostJobsTableProcessedTableManager =
    ProcessedTableManager<
      _$NetFuseDb,
      $BoostJobsTable,
      BoostJob,
      $$BoostJobsTableFilterComposer,
      $$BoostJobsTableOrderingComposer,
      $$BoostJobsTableAnnotationComposer,
      $$BoostJobsTableCreateCompanionBuilder,
      $$BoostJobsTableUpdateCompanionBuilder,
      (BoostJob, BaseReferences<_$NetFuseDb, $BoostJobsTable, BoostJob>),
      BoostJob,
      PrefetchHooks Function()
    >;

class $NetFuseDbManager {
  final _$NetFuseDb _db;
  $NetFuseDbManager(this._db);
  $$UsageDailyTableTableManager get usageDaily =>
      $$UsageDailyTableTableManager(_db, _db.usageDaily);
  $$SessionLogTableTableManager get sessionLog =>
      $$SessionLogTableTableManager(_db, _db.sessionLog);
  $$ErrorLogTableTableTableManager get errorLogTable =>
      $$ErrorLogTableTableTableManager(_db, _db.errorLogTable);
  $$BoostJobsTableTableManager get boostJobs =>
      $$BoostJobsTableTableManager(_db, _db.boostJobs);
}
