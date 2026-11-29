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

abstract class _$NetFuseDb extends GeneratedDatabase {
  _$NetFuseDb(QueryExecutor e) : super(e);
  $NetFuseDbManager get managers => $NetFuseDbManager(this);
  late final $UsageDailyTable usageDaily = $UsageDailyTable(this);
  late final $SessionLogTable sessionLog = $SessionLogTable(this);
  late final $ErrorLogTableTable errorLogTable = $ErrorLogTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    usageDaily,
    sessionLog,
    errorLogTable,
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

class $NetFuseDbManager {
  final _$NetFuseDb _db;
  $NetFuseDbManager(this._db);
  $$UsageDailyTableTableManager get usageDaily =>
      $$UsageDailyTableTableManager(_db, _db.usageDaily);
  $$SessionLogTableTableManager get sessionLog =>
      $$SessionLogTableTableManager(_db, _db.sessionLog);
  $$ErrorLogTableTableTableManager get errorLogTable =>
      $$ErrorLogTableTableTableManager(_db, _db.errorLogTable);
}
