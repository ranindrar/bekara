// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalWalletsTable extends LocalWallets
    with TableInfo<$LocalWalletsTable, LocalWallet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalWalletsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortIndexMeta = const VerificationMeta(
    'sortIndex',
  );
  @override
  late final GeneratedColumn<int> sortIndex = GeneratedColumn<int>(
    'sort_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payloadJson, sortIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_wallets';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalWallet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('sort_index')) {
      context.handle(
        _sortIndexMeta,
        sortIndex.isAcceptableOrUnknown(data['sort_index']!, _sortIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_sortIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalWallet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalWallet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      sortIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_index'],
      )!,
    );
  }

  @override
  $LocalWalletsTable createAlias(String alias) {
    return $LocalWalletsTable(attachedDatabase, alias);
  }
}

class LocalWallet extends DataClass implements Insertable<LocalWallet> {
  final String id;
  final String payloadJson;
  final int sortIndex;
  const LocalWallet({
    required this.id,
    required this.payloadJson,
    required this.sortIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['payload_json'] = Variable<String>(payloadJson);
    map['sort_index'] = Variable<int>(sortIndex);
    return map;
  }

  LocalWalletsCompanion toCompanion(bool nullToAbsent) {
    return LocalWalletsCompanion(
      id: Value(id),
      payloadJson: Value(payloadJson),
      sortIndex: Value(sortIndex),
    );
  }

  factory LocalWallet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalWallet(
      id: serializer.fromJson<String>(json['id']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      sortIndex: serializer.fromJson<int>(json['sortIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'sortIndex': serializer.toJson<int>(sortIndex),
    };
  }

  LocalWallet copyWith({String? id, String? payloadJson, int? sortIndex}) =>
      LocalWallet(
        id: id ?? this.id,
        payloadJson: payloadJson ?? this.payloadJson,
        sortIndex: sortIndex ?? this.sortIndex,
      );
  LocalWallet copyWithCompanion(LocalWalletsCompanion data) {
    return LocalWallet(
      id: data.id.present ? data.id.value : this.id,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      sortIndex: data.sortIndex.present ? data.sortIndex.value : this.sortIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalWallet(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('sortIndex: $sortIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payloadJson, sortIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalWallet &&
          other.id == this.id &&
          other.payloadJson == this.payloadJson &&
          other.sortIndex == this.sortIndex);
}

class LocalWalletsCompanion extends UpdateCompanion<LocalWallet> {
  final Value<String> id;
  final Value<String> payloadJson;
  final Value<int> sortIndex;
  final Value<int> rowid;
  const LocalWalletsCompanion({
    this.id = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.sortIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalWalletsCompanion.insert({
    required String id,
    required String payloadJson,
    required int sortIndex,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       payloadJson = Value(payloadJson),
       sortIndex = Value(sortIndex);
  static Insertable<LocalWallet> custom({
    Expression<String>? id,
    Expression<String>? payloadJson,
    Expression<int>? sortIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (sortIndex != null) 'sort_index': sortIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalWalletsCompanion copyWith({
    Value<String>? id,
    Value<String>? payloadJson,
    Value<int>? sortIndex,
    Value<int>? rowid,
  }) {
    return LocalWalletsCompanion(
      id: id ?? this.id,
      payloadJson: payloadJson ?? this.payloadJson,
      sortIndex: sortIndex ?? this.sortIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (sortIndex.present) {
      map['sort_index'] = Variable<int>(sortIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalWalletsCompanion(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('sortIndex: $sortIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCategoriesTable extends LocalCategories
    with TableInfo<$LocalCategoriesTable, LocalCategory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCategory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCategory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCategory(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $LocalCategoriesTable createAlias(String alias) {
    return $LocalCategoriesTable(attachedDatabase, alias);
  }
}

class LocalCategory extends DataClass implements Insertable<LocalCategory> {
  final String id;
  final String payloadJson;
  const LocalCategory({required this.id, required this.payloadJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  LocalCategoriesCompanion toCompanion(bool nullToAbsent) {
    return LocalCategoriesCompanion(
      id: Value(id),
      payloadJson: Value(payloadJson),
    );
  }

  factory LocalCategory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCategory(
      id: serializer.fromJson<String>(json['id']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  LocalCategory copyWith({String? id, String? payloadJson}) => LocalCategory(
    id: id ?? this.id,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  LocalCategory copyWithCompanion(LocalCategoriesCompanion data) {
    return LocalCategory(
      id: data.id.present ? data.id.value : this.id,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCategory(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCategory &&
          other.id == this.id &&
          other.payloadJson == this.payloadJson);
}

class LocalCategoriesCompanion extends UpdateCompanion<LocalCategory> {
  final Value<String> id;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const LocalCategoriesCompanion({
    this.id = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCategoriesCompanion.insert({
    required String id,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       payloadJson = Value(payloadJson);
  static Insertable<LocalCategory> custom({
    Expression<String>? id,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return LocalCategoriesCompanion(
      id: id ?? this.id,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalDashboardTable extends LocalDashboard
    with TableInfo<$LocalDashboardTable, LocalDashboardData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalDashboardTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, payloadJson, syncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_dashboard';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDashboardData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_syncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  LocalDashboardData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDashboardData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      )!,
    );
  }

  @override
  $LocalDashboardTable createAlias(String alias) {
    return $LocalDashboardTable(attachedDatabase, alias);
  }
}

class LocalDashboardData extends DataClass
    implements Insertable<LocalDashboardData> {
  final String key;
  final String payloadJson;
  final DateTime syncedAt;
  const LocalDashboardData({
    required this.key,
    required this.payloadJson,
    required this.syncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['payload_json'] = Variable<String>(payloadJson);
    map['synced_at'] = Variable<DateTime>(syncedAt);
    return map;
  }

  LocalDashboardCompanion toCompanion(bool nullToAbsent) {
    return LocalDashboardCompanion(
      key: Value(key),
      payloadJson: Value(payloadJson),
      syncedAt: Value(syncedAt),
    );
  }

  factory LocalDashboardData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDashboardData(
      key: serializer.fromJson<String>(json['key']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      syncedAt: serializer.fromJson<DateTime>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'syncedAt': serializer.toJson<DateTime>(syncedAt),
    };
  }

  LocalDashboardData copyWith({
    String? key,
    String? payloadJson,
    DateTime? syncedAt,
  }) => LocalDashboardData(
    key: key ?? this.key,
    payloadJson: payloadJson ?? this.payloadJson,
    syncedAt: syncedAt ?? this.syncedAt,
  );
  LocalDashboardData copyWithCompanion(LocalDashboardCompanion data) {
    return LocalDashboardData(
      key: data.key.present ? data.key.value : this.key,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDashboardData(')
          ..write('key: $key, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, payloadJson, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDashboardData &&
          other.key == this.key &&
          other.payloadJson == this.payloadJson &&
          other.syncedAt == this.syncedAt);
}

class LocalDashboardCompanion extends UpdateCompanion<LocalDashboardData> {
  final Value<String> key;
  final Value<String> payloadJson;
  final Value<DateTime> syncedAt;
  final Value<int> rowid;
  const LocalDashboardCompanion({
    this.key = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalDashboardCompanion.insert({
    required String key,
    required String payloadJson,
    required DateTime syncedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       payloadJson = Value(payloadJson),
       syncedAt = Value(syncedAt);
  static Insertable<LocalDashboardData> custom({
    Expression<String>? key,
    Expression<String>? payloadJson,
    Expression<DateTime>? syncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalDashboardCompanion copyWith({
    Value<String>? key,
    Value<String>? payloadJson,
    Value<DateTime>? syncedAt,
    Value<int>? rowid,
  }) {
    return LocalDashboardCompanion(
      key: key ?? this.key,
      payloadJson: payloadJson ?? this.payloadJson,
      syncedAt: syncedAt ?? this.syncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalDashboardCompanion(')
          ..write('key: $key, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTransactionsTable extends LocalTransactions
    with TableInfo<$LocalTransactionsTable, LocalTransaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localIdMeta = const VerificationMeta(
    'localId',
  );
  @override
  late final GeneratedColumn<String> localId = GeneratedColumn<String>(
    'local_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _clientReferenceIdMeta = const VerificationMeta(
    'clientReferenceId',
  );
  @override
  late final GeneratedColumn<String> clientReferenceId =
      GeneratedColumn<String>(
        'client_reference_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _ownerUserIdMeta = const VerificationMeta(
    'ownerUserId',
  );
  @override
  late final GeneratedColumn<String> ownerUserId = GeneratedColumn<String>(
    'owner_user_id',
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
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _privacyMeta = const VerificationMeta(
    'privacy',
  );
  @override
  late final GeneratedColumn<String> privacy = GeneratedColumn<String>(
    'privacy',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isOwnerMeta = const VerificationMeta(
    'isOwner',
  );
  @override
  late final GeneratedColumn<bool> isOwner = GeneratedColumn<bool>(
    'is_owner',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_owner" IN (0, 1))',
    ),
  );
  static const VerificationMeta _transactionDateMeta = const VerificationMeta(
    'transactionDate',
  );
  @override
  late final GeneratedColumn<DateTime> transactionDate =
      GeneratedColumn<DateTime>(
        'transaction_date',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<String> amount = GeneratedColumn<String>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  @override
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _walletNameMeta = const VerificationMeta(
    'walletName',
  );
  @override
  late final GeneratedColumn<String> walletName = GeneratedColumn<String>(
    'wallet_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterpartWalletIdMeta =
      const VerificationMeta('counterpartWalletId');
  @override
  late final GeneratedColumn<String> counterpartWalletId =
      GeneratedColumn<String>(
        'counterpart_wallet_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _counterpartWalletNameMeta =
      const VerificationMeta('counterpartWalletName');
  @override
  late final GeneratedColumn<String> counterpartWalletName =
      GeneratedColumn<String>(
        'counterpart_wallet_name',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _counterpartNameMeta = const VerificationMeta(
    'counterpartName',
  );
  @override
  late final GeneratedColumn<String> counterpartName = GeneratedColumn<String>(
    'counterpart_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryNameMeta = const VerificationMeta(
    'categoryName',
  );
  @override
  late final GeneratedColumn<String> categoryName = GeneratedColumn<String>(
    'category_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reversalOfIdMeta = const VerificationMeta(
    'reversalOfId',
  );
  @override
  late final GeneratedColumn<String> reversalOfId = GeneratedColumn<String>(
    'reversal_of_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _correctionOfIdMeta = const VerificationMeta(
    'correctionOfId',
  );
  @override
  late final GeneratedColumn<String> correctionOfId = GeneratedColumn<String>(
    'correction_of_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStateMeta = const VerificationMeta(
    'syncState',
  );
  @override
  late final GeneratedColumn<String> syncState = GeneratedColumn<String>(
    'sync_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    localId,
    serverId,
    clientReferenceId,
    ownerUserId,
    kind,
    status,
    scope,
    privacy,
    isOwner,
    transactionDate,
    amount,
    direction,
    description,
    walletId,
    walletName,
    counterpartWalletId,
    counterpartWalletName,
    counterpartName,
    categoryId,
    categoryName,
    reversalOfId,
    correctionOfId,
    syncState,
    errorMessage,
    serverVersion,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTransaction> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_id')) {
      context.handle(
        _localIdMeta,
        localId.isAcceptableOrUnknown(data['local_id']!, _localIdMeta),
      );
    } else if (isInserting) {
      context.missing(_localIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('client_reference_id')) {
      context.handle(
        _clientReferenceIdMeta,
        clientReferenceId.isAcceptableOrUnknown(
          data['client_reference_id']!,
          _clientReferenceIdMeta,
        ),
      );
    }
    if (data.containsKey('owner_user_id')) {
      context.handle(
        _ownerUserIdMeta,
        ownerUserId.isAcceptableOrUnknown(
          data['owner_user_id']!,
          _ownerUserIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserIdMeta);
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
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('privacy')) {
      context.handle(
        _privacyMeta,
        privacy.isAcceptableOrUnknown(data['privacy']!, _privacyMeta),
      );
    } else if (isInserting) {
      context.missing(_privacyMeta);
    }
    if (data.containsKey('is_owner')) {
      context.handle(
        _isOwnerMeta,
        isOwner.isAcceptableOrUnknown(data['is_owner']!, _isOwnerMeta),
      );
    } else if (isInserting) {
      context.missing(_isOwnerMeta);
    }
    if (data.containsKey('transaction_date')) {
      context.handle(
        _transactionDateMeta,
        transactionDate.isAcceptableOrUnknown(
          data['transaction_date']!,
          _transactionDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transactionDateMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    }
    if (data.containsKey('wallet_name')) {
      context.handle(
        _walletNameMeta,
        walletName.isAcceptableOrUnknown(data['wallet_name']!, _walletNameMeta),
      );
    }
    if (data.containsKey('counterpart_wallet_id')) {
      context.handle(
        _counterpartWalletIdMeta,
        counterpartWalletId.isAcceptableOrUnknown(
          data['counterpart_wallet_id']!,
          _counterpartWalletIdMeta,
        ),
      );
    }
    if (data.containsKey('counterpart_wallet_name')) {
      context.handle(
        _counterpartWalletNameMeta,
        counterpartWalletName.isAcceptableOrUnknown(
          data['counterpart_wallet_name']!,
          _counterpartWalletNameMeta,
        ),
      );
    }
    if (data.containsKey('counterpart_name')) {
      context.handle(
        _counterpartNameMeta,
        counterpartName.isAcceptableOrUnknown(
          data['counterpart_name']!,
          _counterpartNameMeta,
        ),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('category_name')) {
      context.handle(
        _categoryNameMeta,
        categoryName.isAcceptableOrUnknown(
          data['category_name']!,
          _categoryNameMeta,
        ),
      );
    }
    if (data.containsKey('reversal_of_id')) {
      context.handle(
        _reversalOfIdMeta,
        reversalOfId.isAcceptableOrUnknown(
          data['reversal_of_id']!,
          _reversalOfIdMeta,
        ),
      );
    }
    if (data.containsKey('correction_of_id')) {
      context.handle(
        _correctionOfIdMeta,
        correctionOfId.isAcceptableOrUnknown(
          data['correction_of_id']!,
          _correctionOfIdMeta,
        ),
      );
    }
    if (data.containsKey('sync_state')) {
      context.handle(
        _syncStateMeta,
        syncState.isAcceptableOrUnknown(data['sync_state']!, _syncStateMeta),
      );
    } else if (isInserting) {
      context.missing(_syncStateMeta);
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {localId};
  @override
  LocalTransaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTransaction(
      localId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      ),
      clientReferenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_reference_id'],
      ),
      ownerUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      privacy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}privacy'],
      )!,
      isOwner: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_owner'],
      )!,
      transactionDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}transaction_date'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}amount'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      ),
      walletName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_name'],
      ),
      counterpartWalletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterpart_wallet_id'],
      ),
      counterpartWalletName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterpart_wallet_name'],
      ),
      counterpartName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterpart_name'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      categoryName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_name'],
      ),
      reversalOfId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversal_of_id'],
      ),
      correctionOfId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}correction_of_id'],
      ),
      syncState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_state'],
      )!,
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalTransactionsTable createAlias(String alias) {
    return $LocalTransactionsTable(attachedDatabase, alias);
  }
}

class LocalTransaction extends DataClass
    implements Insertable<LocalTransaction> {
  final String localId;
  final String? serverId;
  final String? clientReferenceId;
  final String ownerUserId;
  final String kind;
  final String status;
  final String scope;
  final String privacy;
  final bool isOwner;
  final DateTime transactionDate;
  final String amount;
  final String? direction;
  final String? description;
  final String? walletId;
  final String? walletName;
  final String? counterpartWalletId;
  final String? counterpartWalletName;
  final String? counterpartName;
  final String? categoryId;
  final String? categoryName;
  final String? reversalOfId;
  final String? correctionOfId;
  final String syncState;
  final String? errorMessage;
  final int serverVersion;
  final DateTime updatedAt;
  const LocalTransaction({
    required this.localId,
    this.serverId,
    this.clientReferenceId,
    required this.ownerUserId,
    required this.kind,
    required this.status,
    required this.scope,
    required this.privacy,
    required this.isOwner,
    required this.transactionDate,
    required this.amount,
    this.direction,
    this.description,
    this.walletId,
    this.walletName,
    this.counterpartWalletId,
    this.counterpartWalletName,
    this.counterpartName,
    this.categoryId,
    this.categoryName,
    this.reversalOfId,
    this.correctionOfId,
    required this.syncState,
    this.errorMessage,
    required this.serverVersion,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_id'] = Variable<String>(localId);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<String>(serverId);
    }
    if (!nullToAbsent || clientReferenceId != null) {
      map['client_reference_id'] = Variable<String>(clientReferenceId);
    }
    map['owner_user_id'] = Variable<String>(ownerUserId);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    map['scope'] = Variable<String>(scope);
    map['privacy'] = Variable<String>(privacy);
    map['is_owner'] = Variable<bool>(isOwner);
    map['transaction_date'] = Variable<DateTime>(transactionDate);
    map['amount'] = Variable<String>(amount);
    if (!nullToAbsent || direction != null) {
      map['direction'] = Variable<String>(direction);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || walletId != null) {
      map['wallet_id'] = Variable<String>(walletId);
    }
    if (!nullToAbsent || walletName != null) {
      map['wallet_name'] = Variable<String>(walletName);
    }
    if (!nullToAbsent || counterpartWalletId != null) {
      map['counterpart_wallet_id'] = Variable<String>(counterpartWalletId);
    }
    if (!nullToAbsent || counterpartWalletName != null) {
      map['counterpart_wallet_name'] = Variable<String>(counterpartWalletName);
    }
    if (!nullToAbsent || counterpartName != null) {
      map['counterpart_name'] = Variable<String>(counterpartName);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    if (!nullToAbsent || categoryName != null) {
      map['category_name'] = Variable<String>(categoryName);
    }
    if (!nullToAbsent || reversalOfId != null) {
      map['reversal_of_id'] = Variable<String>(reversalOfId);
    }
    if (!nullToAbsent || correctionOfId != null) {
      map['correction_of_id'] = Variable<String>(correctionOfId);
    }
    map['sync_state'] = Variable<String>(syncState);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['server_version'] = Variable<int>(serverVersion);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalTransactionsCompanion toCompanion(bool nullToAbsent) {
    return LocalTransactionsCompanion(
      localId: Value(localId),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      clientReferenceId: clientReferenceId == null && nullToAbsent
          ? const Value.absent()
          : Value(clientReferenceId),
      ownerUserId: Value(ownerUserId),
      kind: Value(kind),
      status: Value(status),
      scope: Value(scope),
      privacy: Value(privacy),
      isOwner: Value(isOwner),
      transactionDate: Value(transactionDate),
      amount: Value(amount),
      direction: direction == null && nullToAbsent
          ? const Value.absent()
          : Value(direction),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      walletId: walletId == null && nullToAbsent
          ? const Value.absent()
          : Value(walletId),
      walletName: walletName == null && nullToAbsent
          ? const Value.absent()
          : Value(walletName),
      counterpartWalletId: counterpartWalletId == null && nullToAbsent
          ? const Value.absent()
          : Value(counterpartWalletId),
      counterpartWalletName: counterpartWalletName == null && nullToAbsent
          ? const Value.absent()
          : Value(counterpartWalletName),
      counterpartName: counterpartName == null && nullToAbsent
          ? const Value.absent()
          : Value(counterpartName),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      categoryName: categoryName == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryName),
      reversalOfId: reversalOfId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversalOfId),
      correctionOfId: correctionOfId == null && nullToAbsent
          ? const Value.absent()
          : Value(correctionOfId),
      syncState: Value(syncState),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      serverVersion: Value(serverVersion),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalTransaction.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTransaction(
      localId: serializer.fromJson<String>(json['localId']),
      serverId: serializer.fromJson<String?>(json['serverId']),
      clientReferenceId: serializer.fromJson<String?>(
        json['clientReferenceId'],
      ),
      ownerUserId: serializer.fromJson<String>(json['ownerUserId']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      scope: serializer.fromJson<String>(json['scope']),
      privacy: serializer.fromJson<String>(json['privacy']),
      isOwner: serializer.fromJson<bool>(json['isOwner']),
      transactionDate: serializer.fromJson<DateTime>(json['transactionDate']),
      amount: serializer.fromJson<String>(json['amount']),
      direction: serializer.fromJson<String?>(json['direction']),
      description: serializer.fromJson<String?>(json['description']),
      walletId: serializer.fromJson<String?>(json['walletId']),
      walletName: serializer.fromJson<String?>(json['walletName']),
      counterpartWalletId: serializer.fromJson<String?>(
        json['counterpartWalletId'],
      ),
      counterpartWalletName: serializer.fromJson<String?>(
        json['counterpartWalletName'],
      ),
      counterpartName: serializer.fromJson<String?>(json['counterpartName']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      categoryName: serializer.fromJson<String?>(json['categoryName']),
      reversalOfId: serializer.fromJson<String?>(json['reversalOfId']),
      correctionOfId: serializer.fromJson<String?>(json['correctionOfId']),
      syncState: serializer.fromJson<String>(json['syncState']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localId': serializer.toJson<String>(localId),
      'serverId': serializer.toJson<String?>(serverId),
      'clientReferenceId': serializer.toJson<String?>(clientReferenceId),
      'ownerUserId': serializer.toJson<String>(ownerUserId),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'scope': serializer.toJson<String>(scope),
      'privacy': serializer.toJson<String>(privacy),
      'isOwner': serializer.toJson<bool>(isOwner),
      'transactionDate': serializer.toJson<DateTime>(transactionDate),
      'amount': serializer.toJson<String>(amount),
      'direction': serializer.toJson<String?>(direction),
      'description': serializer.toJson<String?>(description),
      'walletId': serializer.toJson<String?>(walletId),
      'walletName': serializer.toJson<String?>(walletName),
      'counterpartWalletId': serializer.toJson<String?>(counterpartWalletId),
      'counterpartWalletName': serializer.toJson<String?>(
        counterpartWalletName,
      ),
      'counterpartName': serializer.toJson<String?>(counterpartName),
      'categoryId': serializer.toJson<String?>(categoryId),
      'categoryName': serializer.toJson<String?>(categoryName),
      'reversalOfId': serializer.toJson<String?>(reversalOfId),
      'correctionOfId': serializer.toJson<String?>(correctionOfId),
      'syncState': serializer.toJson<String>(syncState),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalTransaction copyWith({
    String? localId,
    Value<String?> serverId = const Value.absent(),
    Value<String?> clientReferenceId = const Value.absent(),
    String? ownerUserId,
    String? kind,
    String? status,
    String? scope,
    String? privacy,
    bool? isOwner,
    DateTime? transactionDate,
    String? amount,
    Value<String?> direction = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> walletId = const Value.absent(),
    Value<String?> walletName = const Value.absent(),
    Value<String?> counterpartWalletId = const Value.absent(),
    Value<String?> counterpartWalletName = const Value.absent(),
    Value<String?> counterpartName = const Value.absent(),
    Value<String?> categoryId = const Value.absent(),
    Value<String?> categoryName = const Value.absent(),
    Value<String?> reversalOfId = const Value.absent(),
    Value<String?> correctionOfId = const Value.absent(),
    String? syncState,
    Value<String?> errorMessage = const Value.absent(),
    int? serverVersion,
    DateTime? updatedAt,
  }) => LocalTransaction(
    localId: localId ?? this.localId,
    serverId: serverId.present ? serverId.value : this.serverId,
    clientReferenceId: clientReferenceId.present
        ? clientReferenceId.value
        : this.clientReferenceId,
    ownerUserId: ownerUserId ?? this.ownerUserId,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    scope: scope ?? this.scope,
    privacy: privacy ?? this.privacy,
    isOwner: isOwner ?? this.isOwner,
    transactionDate: transactionDate ?? this.transactionDate,
    amount: amount ?? this.amount,
    direction: direction.present ? direction.value : this.direction,
    description: description.present ? description.value : this.description,
    walletId: walletId.present ? walletId.value : this.walletId,
    walletName: walletName.present ? walletName.value : this.walletName,
    counterpartWalletId: counterpartWalletId.present
        ? counterpartWalletId.value
        : this.counterpartWalletId,
    counterpartWalletName: counterpartWalletName.present
        ? counterpartWalletName.value
        : this.counterpartWalletName,
    counterpartName: counterpartName.present
        ? counterpartName.value
        : this.counterpartName,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    categoryName: categoryName.present ? categoryName.value : this.categoryName,
    reversalOfId: reversalOfId.present ? reversalOfId.value : this.reversalOfId,
    correctionOfId: correctionOfId.present
        ? correctionOfId.value
        : this.correctionOfId,
    syncState: syncState ?? this.syncState,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    serverVersion: serverVersion ?? this.serverVersion,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalTransaction copyWithCompanion(LocalTransactionsCompanion data) {
    return LocalTransaction(
      localId: data.localId.present ? data.localId.value : this.localId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      clientReferenceId: data.clientReferenceId.present
          ? data.clientReferenceId.value
          : this.clientReferenceId,
      ownerUserId: data.ownerUserId.present
          ? data.ownerUserId.value
          : this.ownerUserId,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      scope: data.scope.present ? data.scope.value : this.scope,
      privacy: data.privacy.present ? data.privacy.value : this.privacy,
      isOwner: data.isOwner.present ? data.isOwner.value : this.isOwner,
      transactionDate: data.transactionDate.present
          ? data.transactionDate.value
          : this.transactionDate,
      amount: data.amount.present ? data.amount.value : this.amount,
      direction: data.direction.present ? data.direction.value : this.direction,
      description: data.description.present
          ? data.description.value
          : this.description,
      walletId: data.walletId.present ? data.walletId.value : this.walletId,
      walletName: data.walletName.present
          ? data.walletName.value
          : this.walletName,
      counterpartWalletId: data.counterpartWalletId.present
          ? data.counterpartWalletId.value
          : this.counterpartWalletId,
      counterpartWalletName: data.counterpartWalletName.present
          ? data.counterpartWalletName.value
          : this.counterpartWalletName,
      counterpartName: data.counterpartName.present
          ? data.counterpartName.value
          : this.counterpartName,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      categoryName: data.categoryName.present
          ? data.categoryName.value
          : this.categoryName,
      reversalOfId: data.reversalOfId.present
          ? data.reversalOfId.value
          : this.reversalOfId,
      correctionOfId: data.correctionOfId.present
          ? data.correctionOfId.value
          : this.correctionOfId,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTransaction(')
          ..write('localId: $localId, ')
          ..write('serverId: $serverId, ')
          ..write('clientReferenceId: $clientReferenceId, ')
          ..write('ownerUserId: $ownerUserId, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('scope: $scope, ')
          ..write('privacy: $privacy, ')
          ..write('isOwner: $isOwner, ')
          ..write('transactionDate: $transactionDate, ')
          ..write('amount: $amount, ')
          ..write('direction: $direction, ')
          ..write('description: $description, ')
          ..write('walletId: $walletId, ')
          ..write('walletName: $walletName, ')
          ..write('counterpartWalletId: $counterpartWalletId, ')
          ..write('counterpartWalletName: $counterpartWalletName, ')
          ..write('counterpartName: $counterpartName, ')
          ..write('categoryId: $categoryId, ')
          ..write('categoryName: $categoryName, ')
          ..write('reversalOfId: $reversalOfId, ')
          ..write('correctionOfId: $correctionOfId, ')
          ..write('syncState: $syncState, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    localId,
    serverId,
    clientReferenceId,
    ownerUserId,
    kind,
    status,
    scope,
    privacy,
    isOwner,
    transactionDate,
    amount,
    direction,
    description,
    walletId,
    walletName,
    counterpartWalletId,
    counterpartWalletName,
    counterpartName,
    categoryId,
    categoryName,
    reversalOfId,
    correctionOfId,
    syncState,
    errorMessage,
    serverVersion,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTransaction &&
          other.localId == this.localId &&
          other.serverId == this.serverId &&
          other.clientReferenceId == this.clientReferenceId &&
          other.ownerUserId == this.ownerUserId &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.scope == this.scope &&
          other.privacy == this.privacy &&
          other.isOwner == this.isOwner &&
          other.transactionDate == this.transactionDate &&
          other.amount == this.amount &&
          other.direction == this.direction &&
          other.description == this.description &&
          other.walletId == this.walletId &&
          other.walletName == this.walletName &&
          other.counterpartWalletId == this.counterpartWalletId &&
          other.counterpartWalletName == this.counterpartWalletName &&
          other.counterpartName == this.counterpartName &&
          other.categoryId == this.categoryId &&
          other.categoryName == this.categoryName &&
          other.reversalOfId == this.reversalOfId &&
          other.correctionOfId == this.correctionOfId &&
          other.syncState == this.syncState &&
          other.errorMessage == this.errorMessage &&
          other.serverVersion == this.serverVersion &&
          other.updatedAt == this.updatedAt);
}

class LocalTransactionsCompanion extends UpdateCompanion<LocalTransaction> {
  final Value<String> localId;
  final Value<String?> serverId;
  final Value<String?> clientReferenceId;
  final Value<String> ownerUserId;
  final Value<String> kind;
  final Value<String> status;
  final Value<String> scope;
  final Value<String> privacy;
  final Value<bool> isOwner;
  final Value<DateTime> transactionDate;
  final Value<String> amount;
  final Value<String?> direction;
  final Value<String?> description;
  final Value<String?> walletId;
  final Value<String?> walletName;
  final Value<String?> counterpartWalletId;
  final Value<String?> counterpartWalletName;
  final Value<String?> counterpartName;
  final Value<String?> categoryId;
  final Value<String?> categoryName;
  final Value<String?> reversalOfId;
  final Value<String?> correctionOfId;
  final Value<String> syncState;
  final Value<String?> errorMessage;
  final Value<int> serverVersion;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalTransactionsCompanion({
    this.localId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.clientReferenceId = const Value.absent(),
    this.ownerUserId = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.scope = const Value.absent(),
    this.privacy = const Value.absent(),
    this.isOwner = const Value.absent(),
    this.transactionDate = const Value.absent(),
    this.amount = const Value.absent(),
    this.direction = const Value.absent(),
    this.description = const Value.absent(),
    this.walletId = const Value.absent(),
    this.walletName = const Value.absent(),
    this.counterpartWalletId = const Value.absent(),
    this.counterpartWalletName = const Value.absent(),
    this.counterpartName = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.categoryName = const Value.absent(),
    this.reversalOfId = const Value.absent(),
    this.correctionOfId = const Value.absent(),
    this.syncState = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTransactionsCompanion.insert({
    required String localId,
    this.serverId = const Value.absent(),
    this.clientReferenceId = const Value.absent(),
    required String ownerUserId,
    required String kind,
    required String status,
    required String scope,
    required String privacy,
    required bool isOwner,
    required DateTime transactionDate,
    required String amount,
    this.direction = const Value.absent(),
    this.description = const Value.absent(),
    this.walletId = const Value.absent(),
    this.walletName = const Value.absent(),
    this.counterpartWalletId = const Value.absent(),
    this.counterpartWalletName = const Value.absent(),
    this.counterpartName = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.categoryName = const Value.absent(),
    this.reversalOfId = const Value.absent(),
    this.correctionOfId = const Value.absent(),
    required String syncState,
    this.errorMessage = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : localId = Value(localId),
       ownerUserId = Value(ownerUserId),
       kind = Value(kind),
       status = Value(status),
       scope = Value(scope),
       privacy = Value(privacy),
       isOwner = Value(isOwner),
       transactionDate = Value(transactionDate),
       amount = Value(amount),
       syncState = Value(syncState),
       updatedAt = Value(updatedAt);
  static Insertable<LocalTransaction> custom({
    Expression<String>? localId,
    Expression<String>? serverId,
    Expression<String>? clientReferenceId,
    Expression<String>? ownerUserId,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? scope,
    Expression<String>? privacy,
    Expression<bool>? isOwner,
    Expression<DateTime>? transactionDate,
    Expression<String>? amount,
    Expression<String>? direction,
    Expression<String>? description,
    Expression<String>? walletId,
    Expression<String>? walletName,
    Expression<String>? counterpartWalletId,
    Expression<String>? counterpartWalletName,
    Expression<String>? counterpartName,
    Expression<String>? categoryId,
    Expression<String>? categoryName,
    Expression<String>? reversalOfId,
    Expression<String>? correctionOfId,
    Expression<String>? syncState,
    Expression<String>? errorMessage,
    Expression<int>? serverVersion,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localId != null) 'local_id': localId,
      if (serverId != null) 'server_id': serverId,
      if (clientReferenceId != null) 'client_reference_id': clientReferenceId,
      if (ownerUserId != null) 'owner_user_id': ownerUserId,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (scope != null) 'scope': scope,
      if (privacy != null) 'privacy': privacy,
      if (isOwner != null) 'is_owner': isOwner,
      if (transactionDate != null) 'transaction_date': transactionDate,
      if (amount != null) 'amount': amount,
      if (direction != null) 'direction': direction,
      if (description != null) 'description': description,
      if (walletId != null) 'wallet_id': walletId,
      if (walletName != null) 'wallet_name': walletName,
      if (counterpartWalletId != null)
        'counterpart_wallet_id': counterpartWalletId,
      if (counterpartWalletName != null)
        'counterpart_wallet_name': counterpartWalletName,
      if (counterpartName != null) 'counterpart_name': counterpartName,
      if (categoryId != null) 'category_id': categoryId,
      if (categoryName != null) 'category_name': categoryName,
      if (reversalOfId != null) 'reversal_of_id': reversalOfId,
      if (correctionOfId != null) 'correction_of_id': correctionOfId,
      if (syncState != null) 'sync_state': syncState,
      if (errorMessage != null) 'error_message': errorMessage,
      if (serverVersion != null) 'server_version': serverVersion,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTransactionsCompanion copyWith({
    Value<String>? localId,
    Value<String?>? serverId,
    Value<String?>? clientReferenceId,
    Value<String>? ownerUserId,
    Value<String>? kind,
    Value<String>? status,
    Value<String>? scope,
    Value<String>? privacy,
    Value<bool>? isOwner,
    Value<DateTime>? transactionDate,
    Value<String>? amount,
    Value<String?>? direction,
    Value<String?>? description,
    Value<String?>? walletId,
    Value<String?>? walletName,
    Value<String?>? counterpartWalletId,
    Value<String?>? counterpartWalletName,
    Value<String?>? counterpartName,
    Value<String?>? categoryId,
    Value<String?>? categoryName,
    Value<String?>? reversalOfId,
    Value<String?>? correctionOfId,
    Value<String>? syncState,
    Value<String?>? errorMessage,
    Value<int>? serverVersion,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalTransactionsCompanion(
      localId: localId ?? this.localId,
      serverId: serverId ?? this.serverId,
      clientReferenceId: clientReferenceId ?? this.clientReferenceId,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      scope: scope ?? this.scope,
      privacy: privacy ?? this.privacy,
      isOwner: isOwner ?? this.isOwner,
      transactionDate: transactionDate ?? this.transactionDate,
      amount: amount ?? this.amount,
      direction: direction ?? this.direction,
      description: description ?? this.description,
      walletId: walletId ?? this.walletId,
      walletName: walletName ?? this.walletName,
      counterpartWalletId: counterpartWalletId ?? this.counterpartWalletId,
      counterpartWalletName:
          counterpartWalletName ?? this.counterpartWalletName,
      counterpartName: counterpartName ?? this.counterpartName,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      reversalOfId: reversalOfId ?? this.reversalOfId,
      correctionOfId: correctionOfId ?? this.correctionOfId,
      syncState: syncState ?? this.syncState,
      errorMessage: errorMessage ?? this.errorMessage,
      serverVersion: serverVersion ?? this.serverVersion,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localId.present) {
      map['local_id'] = Variable<String>(localId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (clientReferenceId.present) {
      map['client_reference_id'] = Variable<String>(clientReferenceId.value);
    }
    if (ownerUserId.present) {
      map['owner_user_id'] = Variable<String>(ownerUserId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (privacy.present) {
      map['privacy'] = Variable<String>(privacy.value);
    }
    if (isOwner.present) {
      map['is_owner'] = Variable<bool>(isOwner.value);
    }
    if (transactionDate.present) {
      map['transaction_date'] = Variable<DateTime>(transactionDate.value);
    }
    if (amount.present) {
      map['amount'] = Variable<String>(amount.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (walletName.present) {
      map['wallet_name'] = Variable<String>(walletName.value);
    }
    if (counterpartWalletId.present) {
      map['counterpart_wallet_id'] = Variable<String>(
        counterpartWalletId.value,
      );
    }
    if (counterpartWalletName.present) {
      map['counterpart_wallet_name'] = Variable<String>(
        counterpartWalletName.value,
      );
    }
    if (counterpartName.present) {
      map['counterpart_name'] = Variable<String>(counterpartName.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (categoryName.present) {
      map['category_name'] = Variable<String>(categoryName.value);
    }
    if (reversalOfId.present) {
      map['reversal_of_id'] = Variable<String>(reversalOfId.value);
    }
    if (correctionOfId.present) {
      map['correction_of_id'] = Variable<String>(correctionOfId.value);
    }
    if (syncState.present) {
      map['sync_state'] = Variable<String>(syncState.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTransactionsCompanion(')
          ..write('localId: $localId, ')
          ..write('serverId: $serverId, ')
          ..write('clientReferenceId: $clientReferenceId, ')
          ..write('ownerUserId: $ownerUserId, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('scope: $scope, ')
          ..write('privacy: $privacy, ')
          ..write('isOwner: $isOwner, ')
          ..write('transactionDate: $transactionDate, ')
          ..write('amount: $amount, ')
          ..write('direction: $direction, ')
          ..write('description: $description, ')
          ..write('walletId: $walletId, ')
          ..write('walletName: $walletName, ')
          ..write('counterpartWalletId: $counterpartWalletId, ')
          ..write('counterpartWalletName: $counterpartWalletName, ')
          ..write('counterpartName: $counterpartName, ')
          ..write('categoryId: $categoryId, ')
          ..write('categoryName: $categoryName, ')
          ..write('reversalOfId: $reversalOfId, ')
          ..write('correctionOfId: $correctionOfId, ')
          ..write('syncState: $syncState, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingMutationsTable extends PendingMutations
    with TableInfo<$PendingMutationsTable, PendingMutation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingMutationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _clientReferenceIdMeta = const VerificationMeta(
    'clientReferenceId',
  );
  @override
  late final GeneratedColumn<String> clientReferenceId =
      GeneratedColumn<String>(
        'client_reference_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aggregateIdMeta = const VerificationMeta(
    'aggregateId',
  );
  @override
  late final GeneratedColumn<String> aggregateId = GeneratedColumn<String>(
    'aggregate_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING_SYNC'),
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _ownerUserIdMeta = const VerificationMeta(
    'ownerUserId',
  );
  @override
  late final GeneratedColumn<String> ownerUserId = GeneratedColumn<String>(
    'owner_user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _localTransactionIdMeta =
      const VerificationMeta('localTransactionId');
  @override
  late final GeneratedColumn<String> localTransactionId =
      GeneratedColumn<String>(
        'local_transaction_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    clientReferenceId,
    operation,
    aggregateId,
    payloadJson,
    syncStatus,
    attemptCount,
    lastError,
    createdAt,
    updatedAt,
    ownerUserId,
    localTransactionId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_mutations';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingMutation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('client_reference_id')) {
      context.handle(
        _clientReferenceIdMeta,
        clientReferenceId.isAcceptableOrUnknown(
          data['client_reference_id']!,
          _clientReferenceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_clientReferenceIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('aggregate_id')) {
      context.handle(
        _aggregateIdMeta,
        aggregateId.isAcceptableOrUnknown(
          data['aggregate_id']!,
          _aggregateIdMeta,
        ),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('owner_user_id')) {
      context.handle(
        _ownerUserIdMeta,
        ownerUserId.isAcceptableOrUnknown(
          data['owner_user_id']!,
          _ownerUserIdMeta,
        ),
      );
    }
    if (data.containsKey('local_transaction_id')) {
      context.handle(
        _localTransactionIdMeta,
        localTransactionId.isAcceptableOrUnknown(
          data['local_transaction_id']!,
          _localTransactionIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clientReferenceId};
  @override
  PendingMutation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingMutation(
      clientReferenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_reference_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      aggregateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}aggregate_id'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      ownerUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_id'],
      )!,
      localTransactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_transaction_id'],
      ),
    );
  }

  @override
  $PendingMutationsTable createAlias(String alias) {
    return $PendingMutationsTable(attachedDatabase, alias);
  }
}

class PendingMutation extends DataClass implements Insertable<PendingMutation> {
  final String clientReferenceId;
  final String operation;
  final String? aggregateId;
  final String payloadJson;
  final String syncStatus;
  final int attemptCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Account that queued the mutation; it is only ever pushed for that
  /// account. Empty for items queued by app 0.1.0 (adopted on next sign-in).
  final String ownerUserId;

  /// The `LocalTransactions.localId` this mutation creates or changes; null
  /// for items queued by app 0.1.0.
  final String? localTransactionId;
  const PendingMutation({
    required this.clientReferenceId,
    required this.operation,
    this.aggregateId,
    required this.payloadJson,
    required this.syncStatus,
    required this.attemptCount,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
    required this.ownerUserId,
    this.localTransactionId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['client_reference_id'] = Variable<String>(clientReferenceId);
    map['operation'] = Variable<String>(operation);
    if (!nullToAbsent || aggregateId != null) {
      map['aggregate_id'] = Variable<String>(aggregateId);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['sync_status'] = Variable<String>(syncStatus);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['owner_user_id'] = Variable<String>(ownerUserId);
    if (!nullToAbsent || localTransactionId != null) {
      map['local_transaction_id'] = Variable<String>(localTransactionId);
    }
    return map;
  }

  PendingMutationsCompanion toCompanion(bool nullToAbsent) {
    return PendingMutationsCompanion(
      clientReferenceId: Value(clientReferenceId),
      operation: Value(operation),
      aggregateId: aggregateId == null && nullToAbsent
          ? const Value.absent()
          : Value(aggregateId),
      payloadJson: Value(payloadJson),
      syncStatus: Value(syncStatus),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      ownerUserId: Value(ownerUserId),
      localTransactionId: localTransactionId == null && nullToAbsent
          ? const Value.absent()
          : Value(localTransactionId),
    );
  }

  factory PendingMutation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingMutation(
      clientReferenceId: serializer.fromJson<String>(json['clientReferenceId']),
      operation: serializer.fromJson<String>(json['operation']),
      aggregateId: serializer.fromJson<String?>(json['aggregateId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      ownerUserId: serializer.fromJson<String>(json['ownerUserId']),
      localTransactionId: serializer.fromJson<String?>(
        json['localTransactionId'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clientReferenceId': serializer.toJson<String>(clientReferenceId),
      'operation': serializer.toJson<String>(operation),
      'aggregateId': serializer.toJson<String?>(aggregateId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'ownerUserId': serializer.toJson<String>(ownerUserId),
      'localTransactionId': serializer.toJson<String?>(localTransactionId),
    };
  }

  PendingMutation copyWith({
    String? clientReferenceId,
    String? operation,
    Value<String?> aggregateId = const Value.absent(),
    String? payloadJson,
    String? syncStatus,
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    String? ownerUserId,
    Value<String?> localTransactionId = const Value.absent(),
  }) => PendingMutation(
    clientReferenceId: clientReferenceId ?? this.clientReferenceId,
    operation: operation ?? this.operation,
    aggregateId: aggregateId.present ? aggregateId.value : this.aggregateId,
    payloadJson: payloadJson ?? this.payloadJson,
    syncStatus: syncStatus ?? this.syncStatus,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    ownerUserId: ownerUserId ?? this.ownerUserId,
    localTransactionId: localTransactionId.present
        ? localTransactionId.value
        : this.localTransactionId,
  );
  PendingMutation copyWithCompanion(PendingMutationsCompanion data) {
    return PendingMutation(
      clientReferenceId: data.clientReferenceId.present
          ? data.clientReferenceId.value
          : this.clientReferenceId,
      operation: data.operation.present ? data.operation.value : this.operation,
      aggregateId: data.aggregateId.present
          ? data.aggregateId.value
          : this.aggregateId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      ownerUserId: data.ownerUserId.present
          ? data.ownerUserId.value
          : this.ownerUserId,
      localTransactionId: data.localTransactionId.present
          ? data.localTransactionId.value
          : this.localTransactionId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingMutation(')
          ..write('clientReferenceId: $clientReferenceId, ')
          ..write('operation: $operation, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('ownerUserId: $ownerUserId, ')
          ..write('localTransactionId: $localTransactionId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    clientReferenceId,
    operation,
    aggregateId,
    payloadJson,
    syncStatus,
    attemptCount,
    lastError,
    createdAt,
    updatedAt,
    ownerUserId,
    localTransactionId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingMutation &&
          other.clientReferenceId == this.clientReferenceId &&
          other.operation == this.operation &&
          other.aggregateId == this.aggregateId &&
          other.payloadJson == this.payloadJson &&
          other.syncStatus == this.syncStatus &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.ownerUserId == this.ownerUserId &&
          other.localTransactionId == this.localTransactionId);
}

class PendingMutationsCompanion extends UpdateCompanion<PendingMutation> {
  final Value<String> clientReferenceId;
  final Value<String> operation;
  final Value<String?> aggregateId;
  final Value<String> payloadJson;
  final Value<String> syncStatus;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> ownerUserId;
  final Value<String?> localTransactionId;
  final Value<int> rowid;
  const PendingMutationsCompanion({
    this.clientReferenceId = const Value.absent(),
    this.operation = const Value.absent(),
    this.aggregateId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.ownerUserId = const Value.absent(),
    this.localTransactionId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingMutationsCompanion.insert({
    required String clientReferenceId,
    required String operation,
    this.aggregateId = const Value.absent(),
    required String payloadJson,
    this.syncStatus = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.ownerUserId = const Value.absent(),
    this.localTransactionId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : clientReferenceId = Value(clientReferenceId),
       operation = Value(operation),
       payloadJson = Value(payloadJson);
  static Insertable<PendingMutation> custom({
    Expression<String>? clientReferenceId,
    Expression<String>? operation,
    Expression<String>? aggregateId,
    Expression<String>? payloadJson,
    Expression<String>? syncStatus,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? ownerUserId,
    Expression<String>? localTransactionId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clientReferenceId != null) 'client_reference_id': clientReferenceId,
      if (operation != null) 'operation': operation,
      if (aggregateId != null) 'aggregate_id': aggregateId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (ownerUserId != null) 'owner_user_id': ownerUserId,
      if (localTransactionId != null)
        'local_transaction_id': localTransactionId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingMutationsCompanion copyWith({
    Value<String>? clientReferenceId,
    Value<String>? operation,
    Value<String?>? aggregateId,
    Value<String>? payloadJson,
    Value<String>? syncStatus,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? ownerUserId,
    Value<String?>? localTransactionId,
    Value<int>? rowid,
  }) {
    return PendingMutationsCompanion(
      clientReferenceId: clientReferenceId ?? this.clientReferenceId,
      operation: operation ?? this.operation,
      aggregateId: aggregateId ?? this.aggregateId,
      payloadJson: payloadJson ?? this.payloadJson,
      syncStatus: syncStatus ?? this.syncStatus,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      localTransactionId: localTransactionId ?? this.localTransactionId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clientReferenceId.present) {
      map['client_reference_id'] = Variable<String>(clientReferenceId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (aggregateId.present) {
      map['aggregate_id'] = Variable<String>(aggregateId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (ownerUserId.present) {
      map['owner_user_id'] = Variable<String>(ownerUserId.value);
    }
    if (localTransactionId.present) {
      map['local_transaction_id'] = Variable<String>(localTransactionId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingMutationsCompanion(')
          ..write('clientReferenceId: $clientReferenceId, ')
          ..write('operation: $operation, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('ownerUserId: $ownerUserId, ')
          ..write('localTransactionId: $localTransactionId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedSyncChangesTable extends CachedSyncChanges
    with TableInfo<$CachedSyncChangesTable, CachedSyncChange> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedSyncChangesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverSequenceMeta = const VerificationMeta(
    'serverSequence',
  );
  @override
  late final GeneratedColumn<BigInt> serverSequence = GeneratedColumn<BigInt>(
    'server_sequence',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tombstoneMeta = const VerificationMeta(
    'tombstone',
  );
  @override
  late final GeneratedColumn<bool> tombstone = GeneratedColumn<bool>(
    'tombstone',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tombstone" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _changedAtMeta = const VerificationMeta(
    'changedAt',
  );
  @override
  late final GeneratedColumn<DateTime> changedAt = GeneratedColumn<DateTime>(
    'changed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    entityType,
    entityId,
    householdId,
    operation,
    serverSequence,
    tombstone,
    changedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_sync_changes';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedSyncChange> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('server_sequence')) {
      context.handle(
        _serverSequenceMeta,
        serverSequence.isAcceptableOrUnknown(
          data['server_sequence']!,
          _serverSequenceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serverSequenceMeta);
    }
    if (data.containsKey('tombstone')) {
      context.handle(
        _tombstoneMeta,
        tombstone.isAcceptableOrUnknown(data['tombstone']!, _tombstoneMeta),
      );
    }
    if (data.containsKey('changed_at')) {
      context.handle(
        _changedAtMeta,
        changedAt.isAcceptableOrUnknown(data['changed_at']!, _changedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_changedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityType, entityId};
  @override
  CachedSyncChange map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedSyncChange(
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      serverSequence: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}server_sequence'],
      )!,
      tombstone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tombstone'],
      )!,
      changedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}changed_at'],
      )!,
    );
  }

  @override
  $CachedSyncChangesTable createAlias(String alias) {
    return $CachedSyncChangesTable(attachedDatabase, alias);
  }
}

class CachedSyncChange extends DataClass
    implements Insertable<CachedSyncChange> {
  final String entityType;
  final String entityId;
  final String householdId;
  final String operation;
  final BigInt serverSequence;
  final bool tombstone;
  final DateTime changedAt;
  const CachedSyncChange({
    required this.entityType,
    required this.entityId,
    required this.householdId,
    required this.operation,
    required this.serverSequence,
    required this.tombstone,
    required this.changedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['household_id'] = Variable<String>(householdId);
    map['operation'] = Variable<String>(operation);
    map['server_sequence'] = Variable<BigInt>(serverSequence);
    map['tombstone'] = Variable<bool>(tombstone);
    map['changed_at'] = Variable<DateTime>(changedAt);
    return map;
  }

  CachedSyncChangesCompanion toCompanion(bool nullToAbsent) {
    return CachedSyncChangesCompanion(
      entityType: Value(entityType),
      entityId: Value(entityId),
      householdId: Value(householdId),
      operation: Value(operation),
      serverSequence: Value(serverSequence),
      tombstone: Value(tombstone),
      changedAt: Value(changedAt),
    );
  }

  factory CachedSyncChange.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedSyncChange(
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      householdId: serializer.fromJson<String>(json['householdId']),
      operation: serializer.fromJson<String>(json['operation']),
      serverSequence: serializer.fromJson<BigInt>(json['serverSequence']),
      tombstone: serializer.fromJson<bool>(json['tombstone']),
      changedAt: serializer.fromJson<DateTime>(json['changedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'householdId': serializer.toJson<String>(householdId),
      'operation': serializer.toJson<String>(operation),
      'serverSequence': serializer.toJson<BigInt>(serverSequence),
      'tombstone': serializer.toJson<bool>(tombstone),
      'changedAt': serializer.toJson<DateTime>(changedAt),
    };
  }

  CachedSyncChange copyWith({
    String? entityType,
    String? entityId,
    String? householdId,
    String? operation,
    BigInt? serverSequence,
    bool? tombstone,
    DateTime? changedAt,
  }) => CachedSyncChange(
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    householdId: householdId ?? this.householdId,
    operation: operation ?? this.operation,
    serverSequence: serverSequence ?? this.serverSequence,
    tombstone: tombstone ?? this.tombstone,
    changedAt: changedAt ?? this.changedAt,
  );
  CachedSyncChange copyWithCompanion(CachedSyncChangesCompanion data) {
    return CachedSyncChange(
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      operation: data.operation.present ? data.operation.value : this.operation,
      serverSequence: data.serverSequence.present
          ? data.serverSequence.value
          : this.serverSequence,
      tombstone: data.tombstone.present ? data.tombstone.value : this.tombstone,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedSyncChange(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('householdId: $householdId, ')
          ..write('operation: $operation, ')
          ..write('serverSequence: $serverSequence, ')
          ..write('tombstone: $tombstone, ')
          ..write('changedAt: $changedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    entityType,
    entityId,
    householdId,
    operation,
    serverSequence,
    tombstone,
    changedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedSyncChange &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.householdId == this.householdId &&
          other.operation == this.operation &&
          other.serverSequence == this.serverSequence &&
          other.tombstone == this.tombstone &&
          other.changedAt == this.changedAt);
}

class CachedSyncChangesCompanion extends UpdateCompanion<CachedSyncChange> {
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> householdId;
  final Value<String> operation;
  final Value<BigInt> serverSequence;
  final Value<bool> tombstone;
  final Value<DateTime> changedAt;
  final Value<int> rowid;
  const CachedSyncChangesCompanion({
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.householdId = const Value.absent(),
    this.operation = const Value.absent(),
    this.serverSequence = const Value.absent(),
    this.tombstone = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedSyncChangesCompanion.insert({
    required String entityType,
    required String entityId,
    required String householdId,
    required String operation,
    required BigInt serverSequence,
    this.tombstone = const Value.absent(),
    required DateTime changedAt,
    this.rowid = const Value.absent(),
  }) : entityType = Value(entityType),
       entityId = Value(entityId),
       householdId = Value(householdId),
       operation = Value(operation),
       serverSequence = Value(serverSequence),
       changedAt = Value(changedAt);
  static Insertable<CachedSyncChange> custom({
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? householdId,
    Expression<String>? operation,
    Expression<BigInt>? serverSequence,
    Expression<bool>? tombstone,
    Expression<DateTime>? changedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (householdId != null) 'household_id': householdId,
      if (operation != null) 'operation': operation,
      if (serverSequence != null) 'server_sequence': serverSequence,
      if (tombstone != null) 'tombstone': tombstone,
      if (changedAt != null) 'changed_at': changedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedSyncChangesCompanion copyWith({
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? householdId,
    Value<String>? operation,
    Value<BigInt>? serverSequence,
    Value<bool>? tombstone,
    Value<DateTime>? changedAt,
    Value<int>? rowid,
  }) {
    return CachedSyncChangesCompanion(
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      householdId: householdId ?? this.householdId,
      operation: operation ?? this.operation,
      serverSequence: serverSequence ?? this.serverSequence,
      tombstone: tombstone ?? this.tombstone,
      changedAt: changedAt ?? this.changedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (serverSequence.present) {
      map['server_sequence'] = Variable<BigInt>(serverSequence.value);
    }
    if (tombstone.present) {
      map['tombstone'] = Variable<bool>(tombstone.value);
    }
    if (changedAt.present) {
      map['changed_at'] = Variable<DateTime>(changedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedSyncChangesCompanion(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('householdId: $householdId, ')
          ..write('operation: $operation, ')
          ..write('serverSequence: $serverSequence, ')
          ..write('tombstone: $tombstone, ')
          ..write('changedAt: $changedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cursorMeta = const VerificationMeta('cursor');
  @override
  late final GeneratedColumn<BigInt> cursor = GeneratedColumn<BigInt>(
    'cursor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: false,
    defaultValue: const CustomExpression<BigInt>('0'),
  );
  static const VerificationMeta _lastSuccessAtMeta = const VerificationMeta(
    'lastSuccessAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSuccessAt =
      GeneratedColumn<DateTime>(
        'last_success_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [householdId, cursor, lastSuccessAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    }
    if (data.containsKey('last_success_at')) {
      context.handle(
        _lastSuccessAtMeta,
        lastSuccessAt.isAcceptableOrUnknown(
          data['last_success_at']!,
          _lastSuccessAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {householdId};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}cursor'],
      )!,
      lastSuccessAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_success_at'],
      ),
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String householdId;
  final BigInt cursor;
  final DateTime? lastSuccessAt;
  const SyncCursor({
    required this.householdId,
    required this.cursor,
    this.lastSuccessAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['household_id'] = Variable<String>(householdId);
    map['cursor'] = Variable<BigInt>(cursor);
    if (!nullToAbsent || lastSuccessAt != null) {
      map['last_success_at'] = Variable<DateTime>(lastSuccessAt);
    }
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      householdId: Value(householdId),
      cursor: Value(cursor),
      lastSuccessAt: lastSuccessAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSuccessAt),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      householdId: serializer.fromJson<String>(json['householdId']),
      cursor: serializer.fromJson<BigInt>(json['cursor']),
      lastSuccessAt: serializer.fromJson<DateTime?>(json['lastSuccessAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'householdId': serializer.toJson<String>(householdId),
      'cursor': serializer.toJson<BigInt>(cursor),
      'lastSuccessAt': serializer.toJson<DateTime?>(lastSuccessAt),
    };
  }

  SyncCursor copyWith({
    String? householdId,
    BigInt? cursor,
    Value<DateTime?> lastSuccessAt = const Value.absent(),
  }) => SyncCursor(
    householdId: householdId ?? this.householdId,
    cursor: cursor ?? this.cursor,
    lastSuccessAt: lastSuccessAt.present
        ? lastSuccessAt.value
        : this.lastSuccessAt,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      lastSuccessAt: data.lastSuccessAt.present
          ? data.lastSuccessAt.value
          : this.lastSuccessAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('householdId: $householdId, ')
          ..write('cursor: $cursor, ')
          ..write('lastSuccessAt: $lastSuccessAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(householdId, cursor, lastSuccessAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.householdId == this.householdId &&
          other.cursor == this.cursor &&
          other.lastSuccessAt == this.lastSuccessAt);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> householdId;
  final Value<BigInt> cursor;
  final Value<DateTime?> lastSuccessAt;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.householdId = const Value.absent(),
    this.cursor = const Value.absent(),
    this.lastSuccessAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String householdId,
    this.cursor = const Value.absent(),
    this.lastSuccessAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : householdId = Value(householdId);
  static Insertable<SyncCursor> custom({
    Expression<String>? householdId,
    Expression<BigInt>? cursor,
    Expression<DateTime>? lastSuccessAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (householdId != null) 'household_id': householdId,
      if (cursor != null) 'cursor': cursor,
      if (lastSuccessAt != null) 'last_success_at': lastSuccessAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? householdId,
    Value<BigInt>? cursor,
    Value<DateTime?>? lastSuccessAt,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      householdId: householdId ?? this.householdId,
      cursor: cursor ?? this.cursor,
      lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<BigInt>(cursor.value);
    }
    if (lastSuccessAt.present) {
      map['last_success_at'] = Variable<DateTime>(lastSuccessAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('householdId: $householdId, ')
          ..write('cursor: $cursor, ')
          ..write('lastSuccessAt: $lastSuccessAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncEventsTable extends SyncEvents
    with TableInfo<$SyncEventsTable, SyncEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncEventsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _eventTypeMeta = const VerificationMeta(
    'eventType',
  );
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
    'event_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    eventType,
    operation,
    errorCode,
    occurredAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    }
    if (data.containsKey('error_code')) {
      context.handle(
        _errorCodeMeta,
        errorCode.isAcceptableOrUnknown(data['error_code']!, _errorCodeMeta),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      ),
      errorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_code'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
    );
  }

  @override
  $SyncEventsTable createAlias(String alias) {
    return $SyncEventsTable(attachedDatabase, alias);
  }
}

class SyncEvent extends DataClass implements Insertable<SyncEvent> {
  final int id;
  final String eventType;
  final String? operation;
  final String? errorCode;
  final DateTime occurredAt;
  const SyncEvent({
    required this.id,
    required this.eventType,
    this.operation,
    this.errorCode,
    required this.occurredAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['event_type'] = Variable<String>(eventType);
    if (!nullToAbsent || operation != null) {
      map['operation'] = Variable<String>(operation);
    }
    if (!nullToAbsent || errorCode != null) {
      map['error_code'] = Variable<String>(errorCode);
    }
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    return map;
  }

  SyncEventsCompanion toCompanion(bool nullToAbsent) {
    return SyncEventsCompanion(
      id: Value(id),
      eventType: Value(eventType),
      operation: operation == null && nullToAbsent
          ? const Value.absent()
          : Value(operation),
      errorCode: errorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(errorCode),
      occurredAt: Value(occurredAt),
    );
  }

  factory SyncEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncEvent(
      id: serializer.fromJson<int>(json['id']),
      eventType: serializer.fromJson<String>(json['eventType']),
      operation: serializer.fromJson<String?>(json['operation']),
      errorCode: serializer.fromJson<String?>(json['errorCode']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'eventType': serializer.toJson<String>(eventType),
      'operation': serializer.toJson<String?>(operation),
      'errorCode': serializer.toJson<String?>(errorCode),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
    };
  }

  SyncEvent copyWith({
    int? id,
    String? eventType,
    Value<String?> operation = const Value.absent(),
    Value<String?> errorCode = const Value.absent(),
    DateTime? occurredAt,
  }) => SyncEvent(
    id: id ?? this.id,
    eventType: eventType ?? this.eventType,
    operation: operation.present ? operation.value : this.operation,
    errorCode: errorCode.present ? errorCode.value : this.errorCode,
    occurredAt: occurredAt ?? this.occurredAt,
  );
  SyncEvent copyWithCompanion(SyncEventsCompanion data) {
    return SyncEvent(
      id: data.id.present ? data.id.value : this.id,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      operation: data.operation.present ? data.operation.value : this.operation,
      errorCode: data.errorCode.present ? data.errorCode.value : this.errorCode,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncEvent(')
          ..write('id: $id, ')
          ..write('eventType: $eventType, ')
          ..write('operation: $operation, ')
          ..write('errorCode: $errorCode, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, eventType, operation, errorCode, occurredAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncEvent &&
          other.id == this.id &&
          other.eventType == this.eventType &&
          other.operation == this.operation &&
          other.errorCode == this.errorCode &&
          other.occurredAt == this.occurredAt);
}

class SyncEventsCompanion extends UpdateCompanion<SyncEvent> {
  final Value<int> id;
  final Value<String> eventType;
  final Value<String?> operation;
  final Value<String?> errorCode;
  final Value<DateTime> occurredAt;
  const SyncEventsCompanion({
    this.id = const Value.absent(),
    this.eventType = const Value.absent(),
    this.operation = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.occurredAt = const Value.absent(),
  });
  SyncEventsCompanion.insert({
    this.id = const Value.absent(),
    required String eventType,
    this.operation = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.occurredAt = const Value.absent(),
  }) : eventType = Value(eventType);
  static Insertable<SyncEvent> custom({
    Expression<int>? id,
    Expression<String>? eventType,
    Expression<String>? operation,
    Expression<String>? errorCode,
    Expression<DateTime>? occurredAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (eventType != null) 'event_type': eventType,
      if (operation != null) 'operation': operation,
      if (errorCode != null) 'error_code': errorCode,
      if (occurredAt != null) 'occurred_at': occurredAt,
    });
  }

  SyncEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? eventType,
    Value<String?>? operation,
    Value<String?>? errorCode,
    Value<DateTime>? occurredAt,
  }) {
    return SyncEventsCompanion(
      id: id ?? this.id,
      eventType: eventType ?? this.eventType,
      operation: operation ?? this.operation,
      errorCode: errorCode ?? this.errorCode,
      occurredAt: occurredAt ?? this.occurredAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (errorCode.present) {
      map['error_code'] = Variable<String>(errorCode.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncEventsCompanion(')
          ..write('id: $id, ')
          ..write('eventType: $eventType, ')
          ..write('operation: $operation, ')
          ..write('errorCode: $errorCode, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }
}

class $LocalCreditAccountsTable extends LocalCreditAccounts
    with TableInfo<$LocalCreditAccountsTable, LocalCreditAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCreditAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    householdId,
    payloadJson,
    serverVersion,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_credit_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCreditAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCreditAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCreditAccount(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCreditAccountsTable createAlias(String alias) {
    return $LocalCreditAccountsTable(attachedDatabase, alias);
  }
}

class LocalCreditAccount extends DataClass
    implements Insertable<LocalCreditAccount> {
  final String id;
  final String householdId;
  final String payloadJson;
  final int serverVersion;
  final DateTime updatedAt;
  const LocalCreditAccount({
    required this.id,
    required this.householdId,
    required this.payloadJson,
    required this.serverVersion,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['household_id'] = Variable<String>(householdId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['server_version'] = Variable<int>(serverVersion);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCreditAccountsCompanion toCompanion(bool nullToAbsent) {
    return LocalCreditAccountsCompanion(
      id: Value(id),
      householdId: Value(householdId),
      payloadJson: Value(payloadJson),
      serverVersion: Value(serverVersion),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCreditAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCreditAccount(
      id: serializer.fromJson<String>(json['id']),
      householdId: serializer.fromJson<String>(json['householdId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'householdId': serializer.toJson<String>(householdId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCreditAccount copyWith({
    String? id,
    String? householdId,
    String? payloadJson,
    int? serverVersion,
    DateTime? updatedAt,
  }) => LocalCreditAccount(
    id: id ?? this.id,
    householdId: householdId ?? this.householdId,
    payloadJson: payloadJson ?? this.payloadJson,
    serverVersion: serverVersion ?? this.serverVersion,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCreditAccount copyWithCompanion(LocalCreditAccountsCompanion data) {
    return LocalCreditAccount(
      id: data.id.present ? data.id.value : this.id,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditAccount(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, householdId, payloadJson, serverVersion, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCreditAccount &&
          other.id == this.id &&
          other.householdId == this.householdId &&
          other.payloadJson == this.payloadJson &&
          other.serverVersion == this.serverVersion &&
          other.updatedAt == this.updatedAt);
}

class LocalCreditAccountsCompanion extends UpdateCompanion<LocalCreditAccount> {
  final Value<String> id;
  final Value<String> householdId;
  final Value<String> payloadJson;
  final Value<int> serverVersion;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCreditAccountsCompanion({
    this.id = const Value.absent(),
    this.householdId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCreditAccountsCompanion.insert({
    required String id,
    required String householdId,
    required String payloadJson,
    this.serverVersion = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       householdId = Value(householdId),
       payloadJson = Value(payloadJson),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCreditAccount> custom({
    Expression<String>? id,
    Expression<String>? householdId,
    Expression<String>? payloadJson,
    Expression<int>? serverVersion,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (householdId != null) 'household_id': householdId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (serverVersion != null) 'server_version': serverVersion,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCreditAccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? householdId,
    Value<String>? payloadJson,
    Value<int>? serverVersion,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCreditAccountsCompanion(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      payloadJson: payloadJson ?? this.payloadJson,
      serverVersion: serverVersion ?? this.serverVersion,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditAccountsCompanion(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCreditBillsTable extends LocalCreditBills
    with TableInfo<$LocalCreditBillsTable, LocalCreditBill> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCreditBillsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creditAccountIdMeta = const VerificationMeta(
    'creditAccountId',
  );
  @override
  late final GeneratedColumn<String> creditAccountId = GeneratedColumn<String>(
    'credit_account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<DateTime> dueDate = GeneratedColumn<DateTime>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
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
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    creditAccountId,
    householdId,
    payloadJson,
    dueDate,
    status,
    serverVersion,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_credit_bills';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCreditBill> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('credit_account_id')) {
      context.handle(
        _creditAccountIdMeta,
        creditAccountId.isAcceptableOrUnknown(
          data['credit_account_id']!,
          _creditAccountIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_creditAccountIdMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCreditBill map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCreditBill(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      creditAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit_account_id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_date'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCreditBillsTable createAlias(String alias) {
    return $LocalCreditBillsTable(attachedDatabase, alias);
  }
}

class LocalCreditBill extends DataClass implements Insertable<LocalCreditBill> {
  final String id;
  final String creditAccountId;
  final String householdId;
  final String payloadJson;
  final DateTime? dueDate;
  final String status;
  final int serverVersion;
  final DateTime updatedAt;
  const LocalCreditBill({
    required this.id,
    required this.creditAccountId,
    required this.householdId,
    required this.payloadJson,
    this.dueDate,
    required this.status,
    required this.serverVersion,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['credit_account_id'] = Variable<String>(creditAccountId);
    map['household_id'] = Variable<String>(householdId);
    map['payload_json'] = Variable<String>(payloadJson);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<DateTime>(dueDate);
    }
    map['status'] = Variable<String>(status);
    map['server_version'] = Variable<int>(serverVersion);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCreditBillsCompanion toCompanion(bool nullToAbsent) {
    return LocalCreditBillsCompanion(
      id: Value(id),
      creditAccountId: Value(creditAccountId),
      householdId: Value(householdId),
      payloadJson: Value(payloadJson),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      status: Value(status),
      serverVersion: Value(serverVersion),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCreditBill.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCreditBill(
      id: serializer.fromJson<String>(json['id']),
      creditAccountId: serializer.fromJson<String>(json['creditAccountId']),
      householdId: serializer.fromJson<String>(json['householdId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      dueDate: serializer.fromJson<DateTime?>(json['dueDate']),
      status: serializer.fromJson<String>(json['status']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'creditAccountId': serializer.toJson<String>(creditAccountId),
      'householdId': serializer.toJson<String>(householdId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'dueDate': serializer.toJson<DateTime?>(dueDate),
      'status': serializer.toJson<String>(status),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCreditBill copyWith({
    String? id,
    String? creditAccountId,
    String? householdId,
    String? payloadJson,
    Value<DateTime?> dueDate = const Value.absent(),
    String? status,
    int? serverVersion,
    DateTime? updatedAt,
  }) => LocalCreditBill(
    id: id ?? this.id,
    creditAccountId: creditAccountId ?? this.creditAccountId,
    householdId: householdId ?? this.householdId,
    payloadJson: payloadJson ?? this.payloadJson,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    status: status ?? this.status,
    serverVersion: serverVersion ?? this.serverVersion,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCreditBill copyWithCompanion(LocalCreditBillsCompanion data) {
    return LocalCreditBill(
      id: data.id.present ? data.id.value : this.id,
      creditAccountId: data.creditAccountId.present
          ? data.creditAccountId.value
          : this.creditAccountId,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      status: data.status.present ? data.status.value : this.status,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditBill(')
          ..write('id: $id, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('status: $status, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    creditAccountId,
    householdId,
    payloadJson,
    dueDate,
    status,
    serverVersion,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCreditBill &&
          other.id == this.id &&
          other.creditAccountId == this.creditAccountId &&
          other.householdId == this.householdId &&
          other.payloadJson == this.payloadJson &&
          other.dueDate == this.dueDate &&
          other.status == this.status &&
          other.serverVersion == this.serverVersion &&
          other.updatedAt == this.updatedAt);
}

class LocalCreditBillsCompanion extends UpdateCompanion<LocalCreditBill> {
  final Value<String> id;
  final Value<String> creditAccountId;
  final Value<String> householdId;
  final Value<String> payloadJson;
  final Value<DateTime?> dueDate;
  final Value<String> status;
  final Value<int> serverVersion;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCreditBillsCompanion({
    this.id = const Value.absent(),
    this.creditAccountId = const Value.absent(),
    this.householdId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.status = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCreditBillsCompanion.insert({
    required String id,
    required String creditAccountId,
    required String householdId,
    required String payloadJson,
    this.dueDate = const Value.absent(),
    required String status,
    this.serverVersion = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       creditAccountId = Value(creditAccountId),
       householdId = Value(householdId),
       payloadJson = Value(payloadJson),
       status = Value(status),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCreditBill> custom({
    Expression<String>? id,
    Expression<String>? creditAccountId,
    Expression<String>? householdId,
    Expression<String>? payloadJson,
    Expression<DateTime>? dueDate,
    Expression<String>? status,
    Expression<int>? serverVersion,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (creditAccountId != null) 'credit_account_id': creditAccountId,
      if (householdId != null) 'household_id': householdId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (dueDate != null) 'due_date': dueDate,
      if (status != null) 'status': status,
      if (serverVersion != null) 'server_version': serverVersion,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCreditBillsCompanion copyWith({
    Value<String>? id,
    Value<String>? creditAccountId,
    Value<String>? householdId,
    Value<String>? payloadJson,
    Value<DateTime?>? dueDate,
    Value<String>? status,
    Value<int>? serverVersion,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCreditBillsCompanion(
      id: id ?? this.id,
      creditAccountId: creditAccountId ?? this.creditAccountId,
      householdId: householdId ?? this.householdId,
      payloadJson: payloadJson ?? this.payloadJson,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      serverVersion: serverVersion ?? this.serverVersion,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (creditAccountId.present) {
      map['credit_account_id'] = Variable<String>(creditAccountId.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<DateTime>(dueDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditBillsCompanion(')
          ..write('id: $id, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('status: $status, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCreditNotificationsTable extends LocalCreditNotifications
    with TableInfo<$LocalCreditNotificationsTable, LocalCreditNotification> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCreditNotificationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventKeyMeta = const VerificationMeta(
    'eventKey',
  );
  @override
  late final GeneratedColumn<String> eventKey = GeneratedColumn<String>(
    'event_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creditAccountIdMeta = const VerificationMeta(
    'creditAccountId',
  );
  @override
  late final GeneratedColumn<String> creditAccountId = GeneratedColumn<String>(
    'credit_account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<DateTime> dueDate = GeneratedColumn<DateTime>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReadMeta = const VerificationMeta('isRead');
  @override
  late final GeneratedColumn<bool> isRead = GeneratedColumn<bool>(
    'is_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dismissedMeta = const VerificationMeta(
    'dismissed',
  );
  @override
  late final GeneratedColumn<bool> dismissed = GeneratedColumn<bool>(
    'dismissed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dismissed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventKey,
    creditAccountId,
    payloadJson,
    dueDate,
    isRead,
    dismissed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_credit_notifications';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCreditNotification> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_key')) {
      context.handle(
        _eventKeyMeta,
        eventKey.isAcceptableOrUnknown(data['event_key']!, _eventKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_eventKeyMeta);
    }
    if (data.containsKey('credit_account_id')) {
      context.handle(
        _creditAccountIdMeta,
        creditAccountId.isAcceptableOrUnknown(
          data['credit_account_id']!,
          _creditAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    }
    if (data.containsKey('is_read')) {
      context.handle(
        _isReadMeta,
        isRead.isAcceptableOrUnknown(data['is_read']!, _isReadMeta),
      );
    }
    if (data.containsKey('dismissed')) {
      context.handle(
        _dismissedMeta,
        dismissed.isAcceptableOrUnknown(data['dismissed']!, _dismissedMeta),
      );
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
  Set<GeneratedColumn> get $primaryKey => {eventKey};
  @override
  LocalCreditNotification map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCreditNotification(
      eventKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_key'],
      )!,
      creditAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit_account_id'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_date'],
      ),
      isRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_read'],
      )!,
      dismissed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dismissed'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCreditNotificationsTable createAlias(String alias) {
    return $LocalCreditNotificationsTable(attachedDatabase, alias);
  }
}

class LocalCreditNotification extends DataClass
    implements Insertable<LocalCreditNotification> {
  final String eventKey;
  final String? creditAccountId;
  final String payloadJson;
  final DateTime? dueDate;
  final bool isRead;
  final bool dismissed;
  final DateTime updatedAt;
  const LocalCreditNotification({
    required this.eventKey,
    this.creditAccountId,
    required this.payloadJson,
    this.dueDate,
    required this.isRead,
    required this.dismissed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_key'] = Variable<String>(eventKey);
    if (!nullToAbsent || creditAccountId != null) {
      map['credit_account_id'] = Variable<String>(creditAccountId);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<DateTime>(dueDate);
    }
    map['is_read'] = Variable<bool>(isRead);
    map['dismissed'] = Variable<bool>(dismissed);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCreditNotificationsCompanion toCompanion(bool nullToAbsent) {
    return LocalCreditNotificationsCompanion(
      eventKey: Value(eventKey),
      creditAccountId: creditAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(creditAccountId),
      payloadJson: Value(payloadJson),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      isRead: Value(isRead),
      dismissed: Value(dismissed),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCreditNotification.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCreditNotification(
      eventKey: serializer.fromJson<String>(json['eventKey']),
      creditAccountId: serializer.fromJson<String?>(json['creditAccountId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      dueDate: serializer.fromJson<DateTime?>(json['dueDate']),
      isRead: serializer.fromJson<bool>(json['isRead']),
      dismissed: serializer.fromJson<bool>(json['dismissed']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventKey': serializer.toJson<String>(eventKey),
      'creditAccountId': serializer.toJson<String?>(creditAccountId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'dueDate': serializer.toJson<DateTime?>(dueDate),
      'isRead': serializer.toJson<bool>(isRead),
      'dismissed': serializer.toJson<bool>(dismissed),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCreditNotification copyWith({
    String? eventKey,
    Value<String?> creditAccountId = const Value.absent(),
    String? payloadJson,
    Value<DateTime?> dueDate = const Value.absent(),
    bool? isRead,
    bool? dismissed,
    DateTime? updatedAt,
  }) => LocalCreditNotification(
    eventKey: eventKey ?? this.eventKey,
    creditAccountId: creditAccountId.present
        ? creditAccountId.value
        : this.creditAccountId,
    payloadJson: payloadJson ?? this.payloadJson,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    isRead: isRead ?? this.isRead,
    dismissed: dismissed ?? this.dismissed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCreditNotification copyWithCompanion(
    LocalCreditNotificationsCompanion data,
  ) {
    return LocalCreditNotification(
      eventKey: data.eventKey.present ? data.eventKey.value : this.eventKey,
      creditAccountId: data.creditAccountId.present
          ? data.creditAccountId.value
          : this.creditAccountId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      isRead: data.isRead.present ? data.isRead.value : this.isRead,
      dismissed: data.dismissed.present ? data.dismissed.value : this.dismissed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditNotification(')
          ..write('eventKey: $eventKey, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('isRead: $isRead, ')
          ..write('dismissed: $dismissed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    eventKey,
    creditAccountId,
    payloadJson,
    dueDate,
    isRead,
    dismissed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCreditNotification &&
          other.eventKey == this.eventKey &&
          other.creditAccountId == this.creditAccountId &&
          other.payloadJson == this.payloadJson &&
          other.dueDate == this.dueDate &&
          other.isRead == this.isRead &&
          other.dismissed == this.dismissed &&
          other.updatedAt == this.updatedAt);
}

class LocalCreditNotificationsCompanion
    extends UpdateCompanion<LocalCreditNotification> {
  final Value<String> eventKey;
  final Value<String?> creditAccountId;
  final Value<String> payloadJson;
  final Value<DateTime?> dueDate;
  final Value<bool> isRead;
  final Value<bool> dismissed;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCreditNotificationsCompanion({
    this.eventKey = const Value.absent(),
    this.creditAccountId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.isRead = const Value.absent(),
    this.dismissed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCreditNotificationsCompanion.insert({
    required String eventKey,
    this.creditAccountId = const Value.absent(),
    required String payloadJson,
    this.dueDate = const Value.absent(),
    this.isRead = const Value.absent(),
    this.dismissed = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : eventKey = Value(eventKey),
       payloadJson = Value(payloadJson),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCreditNotification> custom({
    Expression<String>? eventKey,
    Expression<String>? creditAccountId,
    Expression<String>? payloadJson,
    Expression<DateTime>? dueDate,
    Expression<bool>? isRead,
    Expression<bool>? dismissed,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventKey != null) 'event_key': eventKey,
      if (creditAccountId != null) 'credit_account_id': creditAccountId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (dueDate != null) 'due_date': dueDate,
      if (isRead != null) 'is_read': isRead,
      if (dismissed != null) 'dismissed': dismissed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCreditNotificationsCompanion copyWith({
    Value<String>? eventKey,
    Value<String?>? creditAccountId,
    Value<String>? payloadJson,
    Value<DateTime?>? dueDate,
    Value<bool>? isRead,
    Value<bool>? dismissed,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCreditNotificationsCompanion(
      eventKey: eventKey ?? this.eventKey,
      creditAccountId: creditAccountId ?? this.creditAccountId,
      payloadJson: payloadJson ?? this.payloadJson,
      dueDate: dueDate ?? this.dueDate,
      isRead: isRead ?? this.isRead,
      dismissed: dismissed ?? this.dismissed,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventKey.present) {
      map['event_key'] = Variable<String>(eventKey.value);
    }
    if (creditAccountId.present) {
      map['credit_account_id'] = Variable<String>(creditAccountId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<DateTime>(dueDate.value);
    }
    if (isRead.present) {
      map['is_read'] = Variable<bool>(isRead.value);
    }
    if (dismissed.present) {
      map['dismissed'] = Variable<bool>(dismissed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditNotificationsCompanion(')
          ..write('eventKey: $eventKey, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('isRead: $isRead, ')
          ..write('dismissed: $dismissed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCreditInstallmentsTable extends LocalCreditInstallments
    with TableInfo<$LocalCreditInstallmentsTable, LocalCreditInstallment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCreditInstallmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creditAccountIdMeta = const VerificationMeta(
    'creditAccountId',
  );
  @override
  late final GeneratedColumn<String> creditAccountId = GeneratedColumn<String>(
    'credit_account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<DateTime> dueDate = GeneratedColumn<DateTime>(
    'due_date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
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
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    creditAccountId,
    householdId,
    payloadJson,
    dueDate,
    status,
    serverVersion,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_credit_installments';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCreditInstallment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('credit_account_id')) {
      context.handle(
        _creditAccountIdMeta,
        creditAccountId.isAcceptableOrUnknown(
          data['credit_account_id']!,
          _creditAccountIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_creditAccountIdMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    } else if (isInserting) {
      context.missing(_dueDateMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCreditInstallment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCreditInstallment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      creditAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit_account_id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_date'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCreditInstallmentsTable createAlias(String alias) {
    return $LocalCreditInstallmentsTable(attachedDatabase, alias);
  }
}

class LocalCreditInstallment extends DataClass
    implements Insertable<LocalCreditInstallment> {
  final String id;
  final String creditAccountId;
  final String householdId;
  final String payloadJson;
  final DateTime dueDate;
  final String status;
  final int serverVersion;
  final DateTime updatedAt;
  const LocalCreditInstallment({
    required this.id,
    required this.creditAccountId,
    required this.householdId,
    required this.payloadJson,
    required this.dueDate,
    required this.status,
    required this.serverVersion,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['credit_account_id'] = Variable<String>(creditAccountId);
    map['household_id'] = Variable<String>(householdId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['due_date'] = Variable<DateTime>(dueDate);
    map['status'] = Variable<String>(status);
    map['server_version'] = Variable<int>(serverVersion);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCreditInstallmentsCompanion toCompanion(bool nullToAbsent) {
    return LocalCreditInstallmentsCompanion(
      id: Value(id),
      creditAccountId: Value(creditAccountId),
      householdId: Value(householdId),
      payloadJson: Value(payloadJson),
      dueDate: Value(dueDate),
      status: Value(status),
      serverVersion: Value(serverVersion),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCreditInstallment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCreditInstallment(
      id: serializer.fromJson<String>(json['id']),
      creditAccountId: serializer.fromJson<String>(json['creditAccountId']),
      householdId: serializer.fromJson<String>(json['householdId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      dueDate: serializer.fromJson<DateTime>(json['dueDate']),
      status: serializer.fromJson<String>(json['status']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'creditAccountId': serializer.toJson<String>(creditAccountId),
      'householdId': serializer.toJson<String>(householdId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'dueDate': serializer.toJson<DateTime>(dueDate),
      'status': serializer.toJson<String>(status),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCreditInstallment copyWith({
    String? id,
    String? creditAccountId,
    String? householdId,
    String? payloadJson,
    DateTime? dueDate,
    String? status,
    int? serverVersion,
    DateTime? updatedAt,
  }) => LocalCreditInstallment(
    id: id ?? this.id,
    creditAccountId: creditAccountId ?? this.creditAccountId,
    householdId: householdId ?? this.householdId,
    payloadJson: payloadJson ?? this.payloadJson,
    dueDate: dueDate ?? this.dueDate,
    status: status ?? this.status,
    serverVersion: serverVersion ?? this.serverVersion,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCreditInstallment copyWithCompanion(
    LocalCreditInstallmentsCompanion data,
  ) {
    return LocalCreditInstallment(
      id: data.id.present ? data.id.value : this.id,
      creditAccountId: data.creditAccountId.present
          ? data.creditAccountId.value
          : this.creditAccountId,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      status: data.status.present ? data.status.value : this.status,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditInstallment(')
          ..write('id: $id, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('status: $status, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    creditAccountId,
    householdId,
    payloadJson,
    dueDate,
    status,
    serverVersion,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCreditInstallment &&
          other.id == this.id &&
          other.creditAccountId == this.creditAccountId &&
          other.householdId == this.householdId &&
          other.payloadJson == this.payloadJson &&
          other.dueDate == this.dueDate &&
          other.status == this.status &&
          other.serverVersion == this.serverVersion &&
          other.updatedAt == this.updatedAt);
}

class LocalCreditInstallmentsCompanion
    extends UpdateCompanion<LocalCreditInstallment> {
  final Value<String> id;
  final Value<String> creditAccountId;
  final Value<String> householdId;
  final Value<String> payloadJson;
  final Value<DateTime> dueDate;
  final Value<String> status;
  final Value<int> serverVersion;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCreditInstallmentsCompanion({
    this.id = const Value.absent(),
    this.creditAccountId = const Value.absent(),
    this.householdId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.status = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCreditInstallmentsCompanion.insert({
    required String id,
    required String creditAccountId,
    required String householdId,
    required String payloadJson,
    required DateTime dueDate,
    required String status,
    this.serverVersion = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       creditAccountId = Value(creditAccountId),
       householdId = Value(householdId),
       payloadJson = Value(payloadJson),
       dueDate = Value(dueDate),
       status = Value(status),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCreditInstallment> custom({
    Expression<String>? id,
    Expression<String>? creditAccountId,
    Expression<String>? householdId,
    Expression<String>? payloadJson,
    Expression<DateTime>? dueDate,
    Expression<String>? status,
    Expression<int>? serverVersion,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (creditAccountId != null) 'credit_account_id': creditAccountId,
      if (householdId != null) 'household_id': householdId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (dueDate != null) 'due_date': dueDate,
      if (status != null) 'status': status,
      if (serverVersion != null) 'server_version': serverVersion,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCreditInstallmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? creditAccountId,
    Value<String>? householdId,
    Value<String>? payloadJson,
    Value<DateTime>? dueDate,
    Value<String>? status,
    Value<int>? serverVersion,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCreditInstallmentsCompanion(
      id: id ?? this.id,
      creditAccountId: creditAccountId ?? this.creditAccountId,
      householdId: householdId ?? this.householdId,
      payloadJson: payloadJson ?? this.payloadJson,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      serverVersion: serverVersion ?? this.serverVersion,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (creditAccountId.present) {
      map['credit_account_id'] = Variable<String>(creditAccountId.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<DateTime>(dueDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCreditInstallmentsCompanion(')
          ..write('id: $id, ')
          ..write('creditAccountId: $creditAccountId, ')
          ..write('householdId: $householdId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('dueDate: $dueDate, ')
          ..write('status: $status, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalDescriptionHintsTable extends LocalDescriptionHints
    with TableInfo<$LocalDescriptionHintsTable, LocalDescriptionHint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalDescriptionHintsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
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
  static const VerificationMeta _descriptionKeyMeta = const VerificationMeta(
    'descriptionKey',
  );
  @override
  late final GeneratedColumn<String> descriptionKey = GeneratedColumn<String>(
    'description_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  @override
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _privacyModeMeta = const VerificationMeta(
    'privacyMode',
  );
  @override
  late final GeneratedColumn<String> privacyMode = GeneratedColumn<String>(
    'privacy_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _useCountMeta = const VerificationMeta(
    'useCount',
  );
  @override
  late final GeneratedColumn<int> useCount = GeneratedColumn<int>(
    'use_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _lastUsedAtMeta = const VerificationMeta(
    'lastUsedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastUsedAt = GeneratedColumn<DateTime>(
    'last_used_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ownerId,
    kind,
    descriptionKey,
    categoryId,
    walletId,
    scope,
    privacyMode,
    useCount,
    lastUsedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_description_hints';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDescriptionHint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('description_key')) {
      context.handle(
        _descriptionKeyMeta,
        descriptionKey.isAcceptableOrUnknown(
          data['description_key']!,
          _descriptionKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descriptionKeyMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    } else if (isInserting) {
      context.missing(_walletIdMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('privacy_mode')) {
      context.handle(
        _privacyModeMeta,
        privacyMode.isAcceptableOrUnknown(
          data['privacy_mode']!,
          _privacyModeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_privacyModeMeta);
    }
    if (data.containsKey('use_count')) {
      context.handle(
        _useCountMeta,
        useCount.isAcceptableOrUnknown(data['use_count']!, _useCountMeta),
      );
    }
    if (data.containsKey('last_used_at')) {
      context.handle(
        _lastUsedAtMeta,
        lastUsedAt.isAcceptableOrUnknown(
          data['last_used_at']!,
          _lastUsedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastUsedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    ownerId,
    kind,
    descriptionKey,
    categoryId,
    walletId,
    scope,
  };
  @override
  LocalDescriptionHint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDescriptionHint(
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      descriptionKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description_key'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      privacyMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}privacy_mode'],
      )!,
      useCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}use_count'],
      )!,
      lastUsedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_used_at'],
      )!,
    );
  }

  @override
  $LocalDescriptionHintsTable createAlias(String alias) {
    return $LocalDescriptionHintsTable(attachedDatabase, alias);
  }
}

class LocalDescriptionHint extends DataClass
    implements Insertable<LocalDescriptionHint> {
  final String ownerId;
  final String kind;
  final String descriptionKey;
  final String categoryId;
  final String walletId;
  final String scope;
  final String privacyMode;
  final int useCount;
  final DateTime lastUsedAt;
  const LocalDescriptionHint({
    required this.ownerId,
    required this.kind,
    required this.descriptionKey,
    required this.categoryId,
    required this.walletId,
    required this.scope,
    required this.privacyMode,
    required this.useCount,
    required this.lastUsedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['owner_id'] = Variable<String>(ownerId);
    map['kind'] = Variable<String>(kind);
    map['description_key'] = Variable<String>(descriptionKey);
    map['category_id'] = Variable<String>(categoryId);
    map['wallet_id'] = Variable<String>(walletId);
    map['scope'] = Variable<String>(scope);
    map['privacy_mode'] = Variable<String>(privacyMode);
    map['use_count'] = Variable<int>(useCount);
    map['last_used_at'] = Variable<DateTime>(lastUsedAt);
    return map;
  }

  LocalDescriptionHintsCompanion toCompanion(bool nullToAbsent) {
    return LocalDescriptionHintsCompanion(
      ownerId: Value(ownerId),
      kind: Value(kind),
      descriptionKey: Value(descriptionKey),
      categoryId: Value(categoryId),
      walletId: Value(walletId),
      scope: Value(scope),
      privacyMode: Value(privacyMode),
      useCount: Value(useCount),
      lastUsedAt: Value(lastUsedAt),
    );
  }

  factory LocalDescriptionHint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDescriptionHint(
      ownerId: serializer.fromJson<String>(json['ownerId']),
      kind: serializer.fromJson<String>(json['kind']),
      descriptionKey: serializer.fromJson<String>(json['descriptionKey']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      walletId: serializer.fromJson<String>(json['walletId']),
      scope: serializer.fromJson<String>(json['scope']),
      privacyMode: serializer.fromJson<String>(json['privacyMode']),
      useCount: serializer.fromJson<int>(json['useCount']),
      lastUsedAt: serializer.fromJson<DateTime>(json['lastUsedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ownerId': serializer.toJson<String>(ownerId),
      'kind': serializer.toJson<String>(kind),
      'descriptionKey': serializer.toJson<String>(descriptionKey),
      'categoryId': serializer.toJson<String>(categoryId),
      'walletId': serializer.toJson<String>(walletId),
      'scope': serializer.toJson<String>(scope),
      'privacyMode': serializer.toJson<String>(privacyMode),
      'useCount': serializer.toJson<int>(useCount),
      'lastUsedAt': serializer.toJson<DateTime>(lastUsedAt),
    };
  }

  LocalDescriptionHint copyWith({
    String? ownerId,
    String? kind,
    String? descriptionKey,
    String? categoryId,
    String? walletId,
    String? scope,
    String? privacyMode,
    int? useCount,
    DateTime? lastUsedAt,
  }) => LocalDescriptionHint(
    ownerId: ownerId ?? this.ownerId,
    kind: kind ?? this.kind,
    descriptionKey: descriptionKey ?? this.descriptionKey,
    categoryId: categoryId ?? this.categoryId,
    walletId: walletId ?? this.walletId,
    scope: scope ?? this.scope,
    privacyMode: privacyMode ?? this.privacyMode,
    useCount: useCount ?? this.useCount,
    lastUsedAt: lastUsedAt ?? this.lastUsedAt,
  );
  LocalDescriptionHint copyWithCompanion(LocalDescriptionHintsCompanion data) {
    return LocalDescriptionHint(
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      kind: data.kind.present ? data.kind.value : this.kind,
      descriptionKey: data.descriptionKey.present
          ? data.descriptionKey.value
          : this.descriptionKey,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      walletId: data.walletId.present ? data.walletId.value : this.walletId,
      scope: data.scope.present ? data.scope.value : this.scope,
      privacyMode: data.privacyMode.present
          ? data.privacyMode.value
          : this.privacyMode,
      useCount: data.useCount.present ? data.useCount.value : this.useCount,
      lastUsedAt: data.lastUsedAt.present
          ? data.lastUsedAt.value
          : this.lastUsedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDescriptionHint(')
          ..write('ownerId: $ownerId, ')
          ..write('kind: $kind, ')
          ..write('descriptionKey: $descriptionKey, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId, ')
          ..write('scope: $scope, ')
          ..write('privacyMode: $privacyMode, ')
          ..write('useCount: $useCount, ')
          ..write('lastUsedAt: $lastUsedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ownerId,
    kind,
    descriptionKey,
    categoryId,
    walletId,
    scope,
    privacyMode,
    useCount,
    lastUsedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDescriptionHint &&
          other.ownerId == this.ownerId &&
          other.kind == this.kind &&
          other.descriptionKey == this.descriptionKey &&
          other.categoryId == this.categoryId &&
          other.walletId == this.walletId &&
          other.scope == this.scope &&
          other.privacyMode == this.privacyMode &&
          other.useCount == this.useCount &&
          other.lastUsedAt == this.lastUsedAt);
}

class LocalDescriptionHintsCompanion
    extends UpdateCompanion<LocalDescriptionHint> {
  final Value<String> ownerId;
  final Value<String> kind;
  final Value<String> descriptionKey;
  final Value<String> categoryId;
  final Value<String> walletId;
  final Value<String> scope;
  final Value<String> privacyMode;
  final Value<int> useCount;
  final Value<DateTime> lastUsedAt;
  final Value<int> rowid;
  const LocalDescriptionHintsCompanion({
    this.ownerId = const Value.absent(),
    this.kind = const Value.absent(),
    this.descriptionKey = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.walletId = const Value.absent(),
    this.scope = const Value.absent(),
    this.privacyMode = const Value.absent(),
    this.useCount = const Value.absent(),
    this.lastUsedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalDescriptionHintsCompanion.insert({
    required String ownerId,
    required String kind,
    required String descriptionKey,
    required String categoryId,
    required String walletId,
    required String scope,
    required String privacyMode,
    this.useCount = const Value.absent(),
    required DateTime lastUsedAt,
    this.rowid = const Value.absent(),
  }) : ownerId = Value(ownerId),
       kind = Value(kind),
       descriptionKey = Value(descriptionKey),
       categoryId = Value(categoryId),
       walletId = Value(walletId),
       scope = Value(scope),
       privacyMode = Value(privacyMode),
       lastUsedAt = Value(lastUsedAt);
  static Insertable<LocalDescriptionHint> custom({
    Expression<String>? ownerId,
    Expression<String>? kind,
    Expression<String>? descriptionKey,
    Expression<String>? categoryId,
    Expression<String>? walletId,
    Expression<String>? scope,
    Expression<String>? privacyMode,
    Expression<int>? useCount,
    Expression<DateTime>? lastUsedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ownerId != null) 'owner_id': ownerId,
      if (kind != null) 'kind': kind,
      if (descriptionKey != null) 'description_key': descriptionKey,
      if (categoryId != null) 'category_id': categoryId,
      if (walletId != null) 'wallet_id': walletId,
      if (scope != null) 'scope': scope,
      if (privacyMode != null) 'privacy_mode': privacyMode,
      if (useCount != null) 'use_count': useCount,
      if (lastUsedAt != null) 'last_used_at': lastUsedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalDescriptionHintsCompanion copyWith({
    Value<String>? ownerId,
    Value<String>? kind,
    Value<String>? descriptionKey,
    Value<String>? categoryId,
    Value<String>? walletId,
    Value<String>? scope,
    Value<String>? privacyMode,
    Value<int>? useCount,
    Value<DateTime>? lastUsedAt,
    Value<int>? rowid,
  }) {
    return LocalDescriptionHintsCompanion(
      ownerId: ownerId ?? this.ownerId,
      kind: kind ?? this.kind,
      descriptionKey: descriptionKey ?? this.descriptionKey,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      scope: scope ?? this.scope,
      privacyMode: privacyMode ?? this.privacyMode,
      useCount: useCount ?? this.useCount,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (descriptionKey.present) {
      map['description_key'] = Variable<String>(descriptionKey.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (privacyMode.present) {
      map['privacy_mode'] = Variable<String>(privacyMode.value);
    }
    if (useCount.present) {
      map['use_count'] = Variable<int>(useCount.value);
    }
    if (lastUsedAt.present) {
      map['last_used_at'] = Variable<DateTime>(lastUsedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalDescriptionHintsCompanion(')
          ..write('ownerId: $ownerId, ')
          ..write('kind: $kind, ')
          ..write('descriptionKey: $descriptionKey, ')
          ..write('categoryId: $categoryId, ')
          ..write('walletId: $walletId, ')
          ..write('scope: $scope, ')
          ..write('privacyMode: $privacyMode, ')
          ..write('useCount: $useCount, ')
          ..write('lastUsedAt: $lastUsedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalWalletsTable localWallets = $LocalWalletsTable(this);
  late final $LocalCategoriesTable localCategories = $LocalCategoriesTable(
    this,
  );
  late final $LocalDashboardTable localDashboard = $LocalDashboardTable(this);
  late final $LocalTransactionsTable localTransactions =
      $LocalTransactionsTable(this);
  late final $PendingMutationsTable pendingMutations = $PendingMutationsTable(
    this,
  );
  late final $CachedSyncChangesTable cachedSyncChanges =
      $CachedSyncChangesTable(this);
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  late final $SyncEventsTable syncEvents = $SyncEventsTable(this);
  late final $LocalCreditAccountsTable localCreditAccounts =
      $LocalCreditAccountsTable(this);
  late final $LocalCreditBillsTable localCreditBills = $LocalCreditBillsTable(
    this,
  );
  late final $LocalCreditNotificationsTable localCreditNotifications =
      $LocalCreditNotificationsTable(this);
  late final $LocalCreditInstallmentsTable localCreditInstallments =
      $LocalCreditInstallmentsTable(this);
  late final $LocalDescriptionHintsTable localDescriptionHints =
      $LocalDescriptionHintsTable(this);
  late final Index localTransactionsDateIdx = Index(
    'local_transactions_date_idx',
    'CREATE INDEX local_transactions_date_idx ON local_transactions (transaction_date)',
  );
  late final Index localTransactionsCategoryIdx = Index(
    'local_transactions_category_idx',
    'CREATE INDEX local_transactions_category_idx ON local_transactions (category_id)',
  );
  late final Index localTransactionsWalletIdx = Index(
    'local_transactions_wallet_idx',
    'CREATE INDEX local_transactions_wallet_idx ON local_transactions (wallet_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localWallets,
    localCategories,
    localDashboard,
    localTransactions,
    pendingMutations,
    cachedSyncChanges,
    syncCursors,
    syncEvents,
    localCreditAccounts,
    localCreditBills,
    localCreditNotifications,
    localCreditInstallments,
    localDescriptionHints,
    localTransactionsDateIdx,
    localTransactionsCategoryIdx,
    localTransactionsWalletIdx,
  ];
}

typedef $$LocalWalletsTableCreateCompanionBuilder =
    LocalWalletsCompanion Function({
      required String id,
      required String payloadJson,
      required int sortIndex,
      Value<int> rowid,
    });
typedef $$LocalWalletsTableUpdateCompanionBuilder =
    LocalWalletsCompanion Function({
      Value<String> id,
      Value<String> payloadJson,
      Value<int> sortIndex,
      Value<int> rowid,
    });

class $$LocalWalletsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalWalletsTable> {
  $$LocalWalletsTableFilterComposer({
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

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortIndex => $composableBuilder(
    column: $table.sortIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalWalletsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalWalletsTable> {
  $$LocalWalletsTableOrderingComposer({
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

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortIndex => $composableBuilder(
    column: $table.sortIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalWalletsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalWalletsTable> {
  $$LocalWalletsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortIndex =>
      $composableBuilder(column: $table.sortIndex, builder: (column) => column);
}

class $$LocalWalletsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalWalletsTable,
          LocalWallet,
          $$LocalWalletsTableFilterComposer,
          $$LocalWalletsTableOrderingComposer,
          $$LocalWalletsTableAnnotationComposer,
          $$LocalWalletsTableCreateCompanionBuilder,
          $$LocalWalletsTableUpdateCompanionBuilder,
          (
            LocalWallet,
            BaseReferences<_$AppDatabase, $LocalWalletsTable, LocalWallet>,
          ),
          LocalWallet,
          PrefetchHooks Function()
        > {
  $$LocalWalletsTableTableManager(_$AppDatabase db, $LocalWalletsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalWalletsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalWalletsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalWalletsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> sortIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalWalletsCompanion(
                id: id,
                payloadJson: payloadJson,
                sortIndex: sortIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String payloadJson,
                required int sortIndex,
                Value<int> rowid = const Value.absent(),
              }) => LocalWalletsCompanion.insert(
                id: id,
                payloadJson: payloadJson,
                sortIndex: sortIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalWalletsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalWalletsTable,
      LocalWallet,
      $$LocalWalletsTableFilterComposer,
      $$LocalWalletsTableOrderingComposer,
      $$LocalWalletsTableAnnotationComposer,
      $$LocalWalletsTableCreateCompanionBuilder,
      $$LocalWalletsTableUpdateCompanionBuilder,
      (
        LocalWallet,
        BaseReferences<_$AppDatabase, $LocalWalletsTable, LocalWallet>,
      ),
      LocalWallet,
      PrefetchHooks Function()
    >;
typedef $$LocalCategoriesTableCreateCompanionBuilder =
    LocalCategoriesCompanion Function({
      required String id,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$LocalCategoriesTableUpdateCompanionBuilder =
    LocalCategoriesCompanion Function({
      Value<String> id,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$LocalCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCategoriesTable> {
  $$LocalCategoriesTableFilterComposer({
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

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCategoriesTable> {
  $$LocalCategoriesTableOrderingComposer({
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

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCategoriesTable> {
  $$LocalCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$LocalCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCategoriesTable,
          LocalCategory,
          $$LocalCategoriesTableFilterComposer,
          $$LocalCategoriesTableOrderingComposer,
          $$LocalCategoriesTableAnnotationComposer,
          $$LocalCategoriesTableCreateCompanionBuilder,
          $$LocalCategoriesTableUpdateCompanionBuilder,
          (
            LocalCategory,
            BaseReferences<_$AppDatabase, $LocalCategoriesTable, LocalCategory>,
          ),
          LocalCategory,
          PrefetchHooks Function()
        > {
  $$LocalCategoriesTableTableManager(
    _$AppDatabase db,
    $LocalCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCategoriesCompanion(
                id: id,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => LocalCategoriesCompanion.insert(
                id: id,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCategoriesTable,
      LocalCategory,
      $$LocalCategoriesTableFilterComposer,
      $$LocalCategoriesTableOrderingComposer,
      $$LocalCategoriesTableAnnotationComposer,
      $$LocalCategoriesTableCreateCompanionBuilder,
      $$LocalCategoriesTableUpdateCompanionBuilder,
      (
        LocalCategory,
        BaseReferences<_$AppDatabase, $LocalCategoriesTable, LocalCategory>,
      ),
      LocalCategory,
      PrefetchHooks Function()
    >;
typedef $$LocalDashboardTableCreateCompanionBuilder =
    LocalDashboardCompanion Function({
      required String key,
      required String payloadJson,
      required DateTime syncedAt,
      Value<int> rowid,
    });
typedef $$LocalDashboardTableUpdateCompanionBuilder =
    LocalDashboardCompanion Function({
      Value<String> key,
      Value<String> payloadJson,
      Value<DateTime> syncedAt,
      Value<int> rowid,
    });

class $$LocalDashboardTableFilterComposer
    extends Composer<_$AppDatabase, $LocalDashboardTable> {
  $$LocalDashboardTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalDashboardTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalDashboardTable> {
  $$LocalDashboardTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalDashboardTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalDashboardTable> {
  $$LocalDashboardTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$LocalDashboardTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalDashboardTable,
          LocalDashboardData,
          $$LocalDashboardTableFilterComposer,
          $$LocalDashboardTableOrderingComposer,
          $$LocalDashboardTableAnnotationComposer,
          $$LocalDashboardTableCreateCompanionBuilder,
          $$LocalDashboardTableUpdateCompanionBuilder,
          (
            LocalDashboardData,
            BaseReferences<
              _$AppDatabase,
              $LocalDashboardTable,
              LocalDashboardData
            >,
          ),
          LocalDashboardData,
          PrefetchHooks Function()
        > {
  $$LocalDashboardTableTableManager(
    _$AppDatabase db,
    $LocalDashboardTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalDashboardTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalDashboardTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalDashboardTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> syncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalDashboardCompanion(
                key: key,
                payloadJson: payloadJson,
                syncedAt: syncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String payloadJson,
                required DateTime syncedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalDashboardCompanion.insert(
                key: key,
                payloadJson: payloadJson,
                syncedAt: syncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalDashboardTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalDashboardTable,
      LocalDashboardData,
      $$LocalDashboardTableFilterComposer,
      $$LocalDashboardTableOrderingComposer,
      $$LocalDashboardTableAnnotationComposer,
      $$LocalDashboardTableCreateCompanionBuilder,
      $$LocalDashboardTableUpdateCompanionBuilder,
      (
        LocalDashboardData,
        BaseReferences<_$AppDatabase, $LocalDashboardTable, LocalDashboardData>,
      ),
      LocalDashboardData,
      PrefetchHooks Function()
    >;
typedef $$LocalTransactionsTableCreateCompanionBuilder =
    LocalTransactionsCompanion Function({
      required String localId,
      Value<String?> serverId,
      Value<String?> clientReferenceId,
      required String ownerUserId,
      required String kind,
      required String status,
      required String scope,
      required String privacy,
      required bool isOwner,
      required DateTime transactionDate,
      required String amount,
      Value<String?> direction,
      Value<String?> description,
      Value<String?> walletId,
      Value<String?> walletName,
      Value<String?> counterpartWalletId,
      Value<String?> counterpartWalletName,
      Value<String?> counterpartName,
      Value<String?> categoryId,
      Value<String?> categoryName,
      Value<String?> reversalOfId,
      Value<String?> correctionOfId,
      required String syncState,
      Value<String?> errorMessage,
      Value<int> serverVersion,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalTransactionsTableUpdateCompanionBuilder =
    LocalTransactionsCompanion Function({
      Value<String> localId,
      Value<String?> serverId,
      Value<String?> clientReferenceId,
      Value<String> ownerUserId,
      Value<String> kind,
      Value<String> status,
      Value<String> scope,
      Value<String> privacy,
      Value<bool> isOwner,
      Value<DateTime> transactionDate,
      Value<String> amount,
      Value<String?> direction,
      Value<String?> description,
      Value<String?> walletId,
      Value<String?> walletName,
      Value<String?> counterpartWalletId,
      Value<String?> counterpartWalletName,
      Value<String?> counterpartName,
      Value<String?> categoryId,
      Value<String?> categoryName,
      Value<String?> reversalOfId,
      Value<String?> correctionOfId,
      Value<String> syncState,
      Value<String?> errorMessage,
      Value<int> serverVersion,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalTransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalTransactionsTable> {
  $$LocalTransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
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

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get privacy => $composableBuilder(
    column: $table.privacy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOwner => $composableBuilder(
    column: $table.isOwner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get transactionDate => $composableBuilder(
    column: $table.transactionDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get walletId => $composableBuilder(
    column: $table.walletId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get walletName => $composableBuilder(
    column: $table.walletName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterpartWalletId => $composableBuilder(
    column: $table.counterpartWalletId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterpartWalletName => $composableBuilder(
    column: $table.counterpartWalletName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterpartName => $composableBuilder(
    column: $table.counterpartName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryName => $composableBuilder(
    column: $table.categoryName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get correctionOfId => $composableBuilder(
    column: $table.correctionOfId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalTransactionsTable> {
  $$LocalTransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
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

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get privacy => $composableBuilder(
    column: $table.privacy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOwner => $composableBuilder(
    column: $table.isOwner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get transactionDate => $composableBuilder(
    column: $table.transactionDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get walletId => $composableBuilder(
    column: $table.walletId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get walletName => $composableBuilder(
    column: $table.walletName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterpartWalletId => $composableBuilder(
    column: $table.counterpartWalletId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterpartWalletName => $composableBuilder(
    column: $table.counterpartWalletName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterpartName => $composableBuilder(
    column: $table.counterpartName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryName => $composableBuilder(
    column: $table.categoryName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctionOfId => $composableBuilder(
    column: $table.correctionOfId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalTransactionsTable> {
  $$LocalTransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get localId =>
      $composableBuilder(column: $table.localId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get privacy =>
      $composableBuilder(column: $table.privacy, builder: (column) => column);

  GeneratedColumn<bool> get isOwner =>
      $composableBuilder(column: $table.isOwner, builder: (column) => column);

  GeneratedColumn<DateTime> get transactionDate => $composableBuilder(
    column: $table.transactionDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get walletId =>
      $composableBuilder(column: $table.walletId, builder: (column) => column);

  GeneratedColumn<String> get walletName => $composableBuilder(
    column: $table.walletName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterpartWalletId => $composableBuilder(
    column: $table.counterpartWalletId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterpartWalletName => $composableBuilder(
    column: $table.counterpartWalletName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterpartName => $composableBuilder(
    column: $table.counterpartName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryName => $composableBuilder(
    column: $table.categoryName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reversalOfId => $composableBuilder(
    column: $table.reversalOfId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get correctionOfId => $composableBuilder(
    column: $table.correctionOfId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncState =>
      $composableBuilder(column: $table.syncState, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalTransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalTransactionsTable,
          LocalTransaction,
          $$LocalTransactionsTableFilterComposer,
          $$LocalTransactionsTableOrderingComposer,
          $$LocalTransactionsTableAnnotationComposer,
          $$LocalTransactionsTableCreateCompanionBuilder,
          $$LocalTransactionsTableUpdateCompanionBuilder,
          (
            LocalTransaction,
            BaseReferences<
              _$AppDatabase,
              $LocalTransactionsTable,
              LocalTransaction
            >,
          ),
          LocalTransaction,
          PrefetchHooks Function()
        > {
  $$LocalTransactionsTableTableManager(
    _$AppDatabase db,
    $LocalTransactionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTransactionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> localId = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<String?> clientReferenceId = const Value.absent(),
                Value<String> ownerUserId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<String> privacy = const Value.absent(),
                Value<bool> isOwner = const Value.absent(),
                Value<DateTime> transactionDate = const Value.absent(),
                Value<String> amount = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> walletId = const Value.absent(),
                Value<String?> walletName = const Value.absent(),
                Value<String?> counterpartWalletId = const Value.absent(),
                Value<String?> counterpartWalletName = const Value.absent(),
                Value<String?> counterpartName = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<String?> categoryName = const Value.absent(),
                Value<String?> reversalOfId = const Value.absent(),
                Value<String?> correctionOfId = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTransactionsCompanion(
                localId: localId,
                serverId: serverId,
                clientReferenceId: clientReferenceId,
                ownerUserId: ownerUserId,
                kind: kind,
                status: status,
                scope: scope,
                privacy: privacy,
                isOwner: isOwner,
                transactionDate: transactionDate,
                amount: amount,
                direction: direction,
                description: description,
                walletId: walletId,
                walletName: walletName,
                counterpartWalletId: counterpartWalletId,
                counterpartWalletName: counterpartWalletName,
                counterpartName: counterpartName,
                categoryId: categoryId,
                categoryName: categoryName,
                reversalOfId: reversalOfId,
                correctionOfId: correctionOfId,
                syncState: syncState,
                errorMessage: errorMessage,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String localId,
                Value<String?> serverId = const Value.absent(),
                Value<String?> clientReferenceId = const Value.absent(),
                required String ownerUserId,
                required String kind,
                required String status,
                required String scope,
                required String privacy,
                required bool isOwner,
                required DateTime transactionDate,
                required String amount,
                Value<String?> direction = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> walletId = const Value.absent(),
                Value<String?> walletName = const Value.absent(),
                Value<String?> counterpartWalletId = const Value.absent(),
                Value<String?> counterpartWalletName = const Value.absent(),
                Value<String?> counterpartName = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<String?> categoryName = const Value.absent(),
                Value<String?> reversalOfId = const Value.absent(),
                Value<String?> correctionOfId = const Value.absent(),
                required String syncState,
                Value<String?> errorMessage = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalTransactionsCompanion.insert(
                localId: localId,
                serverId: serverId,
                clientReferenceId: clientReferenceId,
                ownerUserId: ownerUserId,
                kind: kind,
                status: status,
                scope: scope,
                privacy: privacy,
                isOwner: isOwner,
                transactionDate: transactionDate,
                amount: amount,
                direction: direction,
                description: description,
                walletId: walletId,
                walletName: walletName,
                counterpartWalletId: counterpartWalletId,
                counterpartWalletName: counterpartWalletName,
                counterpartName: counterpartName,
                categoryId: categoryId,
                categoryName: categoryName,
                reversalOfId: reversalOfId,
                correctionOfId: correctionOfId,
                syncState: syncState,
                errorMessage: errorMessage,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalTransactionsTable,
      LocalTransaction,
      $$LocalTransactionsTableFilterComposer,
      $$LocalTransactionsTableOrderingComposer,
      $$LocalTransactionsTableAnnotationComposer,
      $$LocalTransactionsTableCreateCompanionBuilder,
      $$LocalTransactionsTableUpdateCompanionBuilder,
      (
        LocalTransaction,
        BaseReferences<
          _$AppDatabase,
          $LocalTransactionsTable,
          LocalTransaction
        >,
      ),
      LocalTransaction,
      PrefetchHooks Function()
    >;
typedef $$PendingMutationsTableCreateCompanionBuilder =
    PendingMutationsCompanion Function({
      required String clientReferenceId,
      required String operation,
      Value<String?> aggregateId,
      required String payloadJson,
      Value<String> syncStatus,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> ownerUserId,
      Value<String?> localTransactionId,
      Value<int> rowid,
    });
typedef $$PendingMutationsTableUpdateCompanionBuilder =
    PendingMutationsCompanion Function({
      Value<String> clientReferenceId,
      Value<String> operation,
      Value<String?> aggregateId,
      Value<String> payloadJson,
      Value<String> syncStatus,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> ownerUserId,
      Value<String?> localTransactionId,
      Value<int> rowid,
    });

class $$PendingMutationsTableFilterComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localTransactionId => $composableBuilder(
    column: $table.localTransactionId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingMutationsTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localTransactionId => $composableBuilder(
    column: $table.localTransactionId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingMutationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingMutationsTable> {
  $$PendingMutationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clientReferenceId => $composableBuilder(
    column: $table.clientReferenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get aggregateId => $composableBuilder(
    column: $table.aggregateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerUserId => $composableBuilder(
    column: $table.ownerUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localTransactionId => $composableBuilder(
    column: $table.localTransactionId,
    builder: (column) => column,
  );
}

class $$PendingMutationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingMutationsTable,
          PendingMutation,
          $$PendingMutationsTableFilterComposer,
          $$PendingMutationsTableOrderingComposer,
          $$PendingMutationsTableAnnotationComposer,
          $$PendingMutationsTableCreateCompanionBuilder,
          $$PendingMutationsTableUpdateCompanionBuilder,
          (
            PendingMutation,
            BaseReferences<
              _$AppDatabase,
              $PendingMutationsTable,
              PendingMutation
            >,
          ),
          PendingMutation,
          PrefetchHooks Function()
        > {
  $$PendingMutationsTableTableManager(
    _$AppDatabase db,
    $PendingMutationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingMutationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingMutationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingMutationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> clientReferenceId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String?> aggregateId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> ownerUserId = const Value.absent(),
                Value<String?> localTransactionId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingMutationsCompanion(
                clientReferenceId: clientReferenceId,
                operation: operation,
                aggregateId: aggregateId,
                payloadJson: payloadJson,
                syncStatus: syncStatus,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                ownerUserId: ownerUserId,
                localTransactionId: localTransactionId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String clientReferenceId,
                required String operation,
                Value<String?> aggregateId = const Value.absent(),
                required String payloadJson,
                Value<String> syncStatus = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> ownerUserId = const Value.absent(),
                Value<String?> localTransactionId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingMutationsCompanion.insert(
                clientReferenceId: clientReferenceId,
                operation: operation,
                aggregateId: aggregateId,
                payloadJson: payloadJson,
                syncStatus: syncStatus,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                updatedAt: updatedAt,
                ownerUserId: ownerUserId,
                localTransactionId: localTransactionId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingMutationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingMutationsTable,
      PendingMutation,
      $$PendingMutationsTableFilterComposer,
      $$PendingMutationsTableOrderingComposer,
      $$PendingMutationsTableAnnotationComposer,
      $$PendingMutationsTableCreateCompanionBuilder,
      $$PendingMutationsTableUpdateCompanionBuilder,
      (
        PendingMutation,
        BaseReferences<_$AppDatabase, $PendingMutationsTable, PendingMutation>,
      ),
      PendingMutation,
      PrefetchHooks Function()
    >;
typedef $$CachedSyncChangesTableCreateCompanionBuilder =
    CachedSyncChangesCompanion Function({
      required String entityType,
      required String entityId,
      required String householdId,
      required String operation,
      required BigInt serverSequence,
      Value<bool> tombstone,
      required DateTime changedAt,
      Value<int> rowid,
    });
typedef $$CachedSyncChangesTableUpdateCompanionBuilder =
    CachedSyncChangesCompanion Function({
      Value<String> entityType,
      Value<String> entityId,
      Value<String> householdId,
      Value<String> operation,
      Value<BigInt> serverSequence,
      Value<bool> tombstone,
      Value<DateTime> changedAt,
      Value<int> rowid,
    });

class $$CachedSyncChangesTableFilterComposer
    extends Composer<_$AppDatabase, $CachedSyncChangesTable> {
  $$CachedSyncChangesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get serverSequence => $composableBuilder(
    column: $table.serverSequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tombstone => $composableBuilder(
    column: $table.tombstone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedSyncChangesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedSyncChangesTable> {
  $$CachedSyncChangesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get serverSequence => $composableBuilder(
    column: $table.serverSequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tombstone => $composableBuilder(
    column: $table.tombstone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedSyncChangesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedSyncChangesTable> {
  $$CachedSyncChangesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<BigInt> get serverSequence => $composableBuilder(
    column: $table.serverSequence,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get tombstone =>
      $composableBuilder(column: $table.tombstone, builder: (column) => column);

  GeneratedColumn<DateTime> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);
}

class $$CachedSyncChangesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedSyncChangesTable,
          CachedSyncChange,
          $$CachedSyncChangesTableFilterComposer,
          $$CachedSyncChangesTableOrderingComposer,
          $$CachedSyncChangesTableAnnotationComposer,
          $$CachedSyncChangesTableCreateCompanionBuilder,
          $$CachedSyncChangesTableUpdateCompanionBuilder,
          (
            CachedSyncChange,
            BaseReferences<
              _$AppDatabase,
              $CachedSyncChangesTable,
              CachedSyncChange
            >,
          ),
          CachedSyncChange,
          PrefetchHooks Function()
        > {
  $$CachedSyncChangesTableTableManager(
    _$AppDatabase db,
    $CachedSyncChangesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedSyncChangesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedSyncChangesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedSyncChangesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<BigInt> serverSequence = const Value.absent(),
                Value<bool> tombstone = const Value.absent(),
                Value<DateTime> changedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedSyncChangesCompanion(
                entityType: entityType,
                entityId: entityId,
                householdId: householdId,
                operation: operation,
                serverSequence: serverSequence,
                tombstone: tombstone,
                changedAt: changedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityType,
                required String entityId,
                required String householdId,
                required String operation,
                required BigInt serverSequence,
                Value<bool> tombstone = const Value.absent(),
                required DateTime changedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedSyncChangesCompanion.insert(
                entityType: entityType,
                entityId: entityId,
                householdId: householdId,
                operation: operation,
                serverSequence: serverSequence,
                tombstone: tombstone,
                changedAt: changedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedSyncChangesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedSyncChangesTable,
      CachedSyncChange,
      $$CachedSyncChangesTableFilterComposer,
      $$CachedSyncChangesTableOrderingComposer,
      $$CachedSyncChangesTableAnnotationComposer,
      $$CachedSyncChangesTableCreateCompanionBuilder,
      $$CachedSyncChangesTableUpdateCompanionBuilder,
      (
        CachedSyncChange,
        BaseReferences<
          _$AppDatabase,
          $CachedSyncChangesTable,
          CachedSyncChange
        >,
      ),
      CachedSyncChange,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String householdId,
      Value<BigInt> cursor,
      Value<DateTime?> lastSuccessAt,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> householdId,
      Value<BigInt> cursor,
      Value<DateTime?> lastSuccessAt,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSuccessAt => $composableBuilder(
    column: $table.lastSuccessAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSuccessAt => $composableBuilder(
    column: $table.lastSuccessAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSuccessAt => $composableBuilder(
    column: $table.lastSuccessAt,
    builder: (column) => column,
  );
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$AppDatabase db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> householdId = const Value.absent(),
                Value<BigInt> cursor = const Value.absent(),
                Value<DateTime?> lastSuccessAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                householdId: householdId,
                cursor: cursor,
                lastSuccessAt: lastSuccessAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String householdId,
                Value<BigInt> cursor = const Value.absent(),
                Value<DateTime?> lastSuccessAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                householdId: householdId,
                cursor: cursor,
                lastSuccessAt: lastSuccessAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (
        SyncCursor,
        BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
      ),
      SyncCursor,
      PrefetchHooks Function()
    >;
typedef $$SyncEventsTableCreateCompanionBuilder =
    SyncEventsCompanion Function({
      Value<int> id,
      required String eventType,
      Value<String?> operation,
      Value<String?> errorCode,
      Value<DateTime> occurredAt,
    });
typedef $$SyncEventsTableUpdateCompanionBuilder =
    SyncEventsCompanion Function({
      Value<int> id,
      Value<String> eventType,
      Value<String?> operation,
      Value<String?> errorCode,
      Value<DateTime> occurredAt,
    });

class $$SyncEventsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncEventsTable> {
  $$SyncEventsTableFilterComposer({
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

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncEventsTable> {
  $$SyncEventsTableOrderingComposer({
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

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncEventsTable> {
  $$SyncEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get errorCode =>
      $composableBuilder(column: $table.errorCode, builder: (column) => column);

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );
}

class $$SyncEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncEventsTable,
          SyncEvent,
          $$SyncEventsTableFilterComposer,
          $$SyncEventsTableOrderingComposer,
          $$SyncEventsTableAnnotationComposer,
          $$SyncEventsTableCreateCompanionBuilder,
          $$SyncEventsTableUpdateCompanionBuilder,
          (
            SyncEvent,
            BaseReferences<_$AppDatabase, $SyncEventsTable, SyncEvent>,
          ),
          SyncEvent,
          PrefetchHooks Function()
        > {
  $$SyncEventsTableTableManager(_$AppDatabase db, $SyncEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<String?> operation = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
              }) => SyncEventsCompanion(
                id: id,
                eventType: eventType,
                operation: operation,
                errorCode: errorCode,
                occurredAt: occurredAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String eventType,
                Value<String?> operation = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
              }) => SyncEventsCompanion.insert(
                id: id,
                eventType: eventType,
                operation: operation,
                errorCode: errorCode,
                occurredAt: occurredAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncEventsTable,
      SyncEvent,
      $$SyncEventsTableFilterComposer,
      $$SyncEventsTableOrderingComposer,
      $$SyncEventsTableAnnotationComposer,
      $$SyncEventsTableCreateCompanionBuilder,
      $$SyncEventsTableUpdateCompanionBuilder,
      (SyncEvent, BaseReferences<_$AppDatabase, $SyncEventsTable, SyncEvent>),
      SyncEvent,
      PrefetchHooks Function()
    >;
typedef $$LocalCreditAccountsTableCreateCompanionBuilder =
    LocalCreditAccountsCompanion Function({
      required String id,
      required String householdId,
      required String payloadJson,
      Value<int> serverVersion,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCreditAccountsTableUpdateCompanionBuilder =
    LocalCreditAccountsCompanion Function({
      Value<String> id,
      Value<String> householdId,
      Value<String> payloadJson,
      Value<int> serverVersion,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCreditAccountsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCreditAccountsTable> {
  $$LocalCreditAccountsTableFilterComposer({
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

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCreditAccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCreditAccountsTable> {
  $$LocalCreditAccountsTableOrderingComposer({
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

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCreditAccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCreditAccountsTable> {
  $$LocalCreditAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCreditAccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCreditAccountsTable,
          LocalCreditAccount,
          $$LocalCreditAccountsTableFilterComposer,
          $$LocalCreditAccountsTableOrderingComposer,
          $$LocalCreditAccountsTableAnnotationComposer,
          $$LocalCreditAccountsTableCreateCompanionBuilder,
          $$LocalCreditAccountsTableUpdateCompanionBuilder,
          (
            LocalCreditAccount,
            BaseReferences<
              _$AppDatabase,
              $LocalCreditAccountsTable,
              LocalCreditAccount
            >,
          ),
          LocalCreditAccount,
          PrefetchHooks Function()
        > {
  $$LocalCreditAccountsTableTableManager(
    _$AppDatabase db,
    $LocalCreditAccountsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCreditAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCreditAccountsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCreditAccountsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditAccountsCompanion(
                id: id,
                householdId: householdId,
                payloadJson: payloadJson,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String householdId,
                required String payloadJson,
                Value<int> serverVersion = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditAccountsCompanion.insert(
                id: id,
                householdId: householdId,
                payloadJson: payloadJson,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCreditAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCreditAccountsTable,
      LocalCreditAccount,
      $$LocalCreditAccountsTableFilterComposer,
      $$LocalCreditAccountsTableOrderingComposer,
      $$LocalCreditAccountsTableAnnotationComposer,
      $$LocalCreditAccountsTableCreateCompanionBuilder,
      $$LocalCreditAccountsTableUpdateCompanionBuilder,
      (
        LocalCreditAccount,
        BaseReferences<
          _$AppDatabase,
          $LocalCreditAccountsTable,
          LocalCreditAccount
        >,
      ),
      LocalCreditAccount,
      PrefetchHooks Function()
    >;
typedef $$LocalCreditBillsTableCreateCompanionBuilder =
    LocalCreditBillsCompanion Function({
      required String id,
      required String creditAccountId,
      required String householdId,
      required String payloadJson,
      Value<DateTime?> dueDate,
      required String status,
      Value<int> serverVersion,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCreditBillsTableUpdateCompanionBuilder =
    LocalCreditBillsCompanion Function({
      Value<String> id,
      Value<String> creditAccountId,
      Value<String> householdId,
      Value<String> payloadJson,
      Value<DateTime?> dueDate,
      Value<String> status,
      Value<int> serverVersion,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCreditBillsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCreditBillsTable> {
  $$LocalCreditBillsTableFilterComposer({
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

  ColumnFilters<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCreditBillsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCreditBillsTable> {
  $$LocalCreditBillsTableOrderingComposer({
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

  ColumnOrderings<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCreditBillsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCreditBillsTable> {
  $$LocalCreditBillsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCreditBillsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCreditBillsTable,
          LocalCreditBill,
          $$LocalCreditBillsTableFilterComposer,
          $$LocalCreditBillsTableOrderingComposer,
          $$LocalCreditBillsTableAnnotationComposer,
          $$LocalCreditBillsTableCreateCompanionBuilder,
          $$LocalCreditBillsTableUpdateCompanionBuilder,
          (
            LocalCreditBill,
            BaseReferences<
              _$AppDatabase,
              $LocalCreditBillsTable,
              LocalCreditBill
            >,
          ),
          LocalCreditBill,
          PrefetchHooks Function()
        > {
  $$LocalCreditBillsTableTableManager(
    _$AppDatabase db,
    $LocalCreditBillsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCreditBillsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCreditBillsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalCreditBillsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> creditAccountId = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime?> dueDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditBillsCompanion(
                id: id,
                creditAccountId: creditAccountId,
                householdId: householdId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                status: status,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String creditAccountId,
                required String householdId,
                required String payloadJson,
                Value<DateTime?> dueDate = const Value.absent(),
                required String status,
                Value<int> serverVersion = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditBillsCompanion.insert(
                id: id,
                creditAccountId: creditAccountId,
                householdId: householdId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                status: status,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCreditBillsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCreditBillsTable,
      LocalCreditBill,
      $$LocalCreditBillsTableFilterComposer,
      $$LocalCreditBillsTableOrderingComposer,
      $$LocalCreditBillsTableAnnotationComposer,
      $$LocalCreditBillsTableCreateCompanionBuilder,
      $$LocalCreditBillsTableUpdateCompanionBuilder,
      (
        LocalCreditBill,
        BaseReferences<_$AppDatabase, $LocalCreditBillsTable, LocalCreditBill>,
      ),
      LocalCreditBill,
      PrefetchHooks Function()
    >;
typedef $$LocalCreditNotificationsTableCreateCompanionBuilder =
    LocalCreditNotificationsCompanion Function({
      required String eventKey,
      Value<String?> creditAccountId,
      required String payloadJson,
      Value<DateTime?> dueDate,
      Value<bool> isRead,
      Value<bool> dismissed,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCreditNotificationsTableUpdateCompanionBuilder =
    LocalCreditNotificationsCompanion Function({
      Value<String> eventKey,
      Value<String?> creditAccountId,
      Value<String> payloadJson,
      Value<DateTime?> dueDate,
      Value<bool> isRead,
      Value<bool> dismissed,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCreditNotificationsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCreditNotificationsTable> {
  $$LocalCreditNotificationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventKey => $composableBuilder(
    column: $table.eventKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dismissed => $composableBuilder(
    column: $table.dismissed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCreditNotificationsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCreditNotificationsTable> {
  $$LocalCreditNotificationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventKey => $composableBuilder(
    column: $table.eventKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dismissed => $composableBuilder(
    column: $table.dismissed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCreditNotificationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCreditNotificationsTable> {
  $$LocalCreditNotificationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventKey =>
      $composableBuilder(column: $table.eventKey, builder: (column) => column);

  GeneratedColumn<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<bool> get isRead =>
      $composableBuilder(column: $table.isRead, builder: (column) => column);

  GeneratedColumn<bool> get dismissed =>
      $composableBuilder(column: $table.dismissed, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCreditNotificationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCreditNotificationsTable,
          LocalCreditNotification,
          $$LocalCreditNotificationsTableFilterComposer,
          $$LocalCreditNotificationsTableOrderingComposer,
          $$LocalCreditNotificationsTableAnnotationComposer,
          $$LocalCreditNotificationsTableCreateCompanionBuilder,
          $$LocalCreditNotificationsTableUpdateCompanionBuilder,
          (
            LocalCreditNotification,
            BaseReferences<
              _$AppDatabase,
              $LocalCreditNotificationsTable,
              LocalCreditNotification
            >,
          ),
          LocalCreditNotification,
          PrefetchHooks Function()
        > {
  $$LocalCreditNotificationsTableTableManager(
    _$AppDatabase db,
    $LocalCreditNotificationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCreditNotificationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalCreditNotificationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCreditNotificationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> eventKey = const Value.absent(),
                Value<String?> creditAccountId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime?> dueDate = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> dismissed = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditNotificationsCompanion(
                eventKey: eventKey,
                creditAccountId: creditAccountId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                isRead: isRead,
                dismissed: dismissed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventKey,
                Value<String?> creditAccountId = const Value.absent(),
                required String payloadJson,
                Value<DateTime?> dueDate = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> dismissed = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditNotificationsCompanion.insert(
                eventKey: eventKey,
                creditAccountId: creditAccountId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                isRead: isRead,
                dismissed: dismissed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCreditNotificationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCreditNotificationsTable,
      LocalCreditNotification,
      $$LocalCreditNotificationsTableFilterComposer,
      $$LocalCreditNotificationsTableOrderingComposer,
      $$LocalCreditNotificationsTableAnnotationComposer,
      $$LocalCreditNotificationsTableCreateCompanionBuilder,
      $$LocalCreditNotificationsTableUpdateCompanionBuilder,
      (
        LocalCreditNotification,
        BaseReferences<
          _$AppDatabase,
          $LocalCreditNotificationsTable,
          LocalCreditNotification
        >,
      ),
      LocalCreditNotification,
      PrefetchHooks Function()
    >;
typedef $$LocalCreditInstallmentsTableCreateCompanionBuilder =
    LocalCreditInstallmentsCompanion Function({
      required String id,
      required String creditAccountId,
      required String householdId,
      required String payloadJson,
      required DateTime dueDate,
      required String status,
      Value<int> serverVersion,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCreditInstallmentsTableUpdateCompanionBuilder =
    LocalCreditInstallmentsCompanion Function({
      Value<String> id,
      Value<String> creditAccountId,
      Value<String> householdId,
      Value<String> payloadJson,
      Value<DateTime> dueDate,
      Value<String> status,
      Value<int> serverVersion,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCreditInstallmentsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCreditInstallmentsTable> {
  $$LocalCreditInstallmentsTableFilterComposer({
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

  ColumnFilters<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCreditInstallmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCreditInstallmentsTable> {
  $$LocalCreditInstallmentsTableOrderingComposer({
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

  ColumnOrderings<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCreditInstallmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCreditInstallmentsTable> {
  $$LocalCreditInstallmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get creditAccountId => $composableBuilder(
    column: $table.creditAccountId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCreditInstallmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCreditInstallmentsTable,
          LocalCreditInstallment,
          $$LocalCreditInstallmentsTableFilterComposer,
          $$LocalCreditInstallmentsTableOrderingComposer,
          $$LocalCreditInstallmentsTableAnnotationComposer,
          $$LocalCreditInstallmentsTableCreateCompanionBuilder,
          $$LocalCreditInstallmentsTableUpdateCompanionBuilder,
          (
            LocalCreditInstallment,
            BaseReferences<
              _$AppDatabase,
              $LocalCreditInstallmentsTable,
              LocalCreditInstallment
            >,
          ),
          LocalCreditInstallment,
          PrefetchHooks Function()
        > {
  $$LocalCreditInstallmentsTableTableManager(
    _$AppDatabase db,
    $LocalCreditInstallmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCreditInstallmentsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalCreditInstallmentsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCreditInstallmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> creditAccountId = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> dueDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditInstallmentsCompanion(
                id: id,
                creditAccountId: creditAccountId,
                householdId: householdId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                status: status,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String creditAccountId,
                required String householdId,
                required String payloadJson,
                required DateTime dueDate,
                required String status,
                Value<int> serverVersion = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCreditInstallmentsCompanion.insert(
                id: id,
                creditAccountId: creditAccountId,
                householdId: householdId,
                payloadJson: payloadJson,
                dueDate: dueDate,
                status: status,
                serverVersion: serverVersion,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCreditInstallmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCreditInstallmentsTable,
      LocalCreditInstallment,
      $$LocalCreditInstallmentsTableFilterComposer,
      $$LocalCreditInstallmentsTableOrderingComposer,
      $$LocalCreditInstallmentsTableAnnotationComposer,
      $$LocalCreditInstallmentsTableCreateCompanionBuilder,
      $$LocalCreditInstallmentsTableUpdateCompanionBuilder,
      (
        LocalCreditInstallment,
        BaseReferences<
          _$AppDatabase,
          $LocalCreditInstallmentsTable,
          LocalCreditInstallment
        >,
      ),
      LocalCreditInstallment,
      PrefetchHooks Function()
    >;
typedef $$LocalDescriptionHintsTableCreateCompanionBuilder =
    LocalDescriptionHintsCompanion Function({
      required String ownerId,
      required String kind,
      required String descriptionKey,
      required String categoryId,
      required String walletId,
      required String scope,
      required String privacyMode,
      Value<int> useCount,
      required DateTime lastUsedAt,
      Value<int> rowid,
    });
typedef $$LocalDescriptionHintsTableUpdateCompanionBuilder =
    LocalDescriptionHintsCompanion Function({
      Value<String> ownerId,
      Value<String> kind,
      Value<String> descriptionKey,
      Value<String> categoryId,
      Value<String> walletId,
      Value<String> scope,
      Value<String> privacyMode,
      Value<int> useCount,
      Value<DateTime> lastUsedAt,
      Value<int> rowid,
    });

class $$LocalDescriptionHintsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalDescriptionHintsTable> {
  $$LocalDescriptionHintsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get descriptionKey => $composableBuilder(
    column: $table.descriptionKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get walletId => $composableBuilder(
    column: $table.walletId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get privacyMode => $composableBuilder(
    column: $table.privacyMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get useCount => $composableBuilder(
    column: $table.useCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalDescriptionHintsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalDescriptionHintsTable> {
  $$LocalDescriptionHintsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get descriptionKey => $composableBuilder(
    column: $table.descriptionKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get walletId => $composableBuilder(
    column: $table.walletId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get privacyMode => $composableBuilder(
    column: $table.privacyMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get useCount => $composableBuilder(
    column: $table.useCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalDescriptionHintsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalDescriptionHintsTable> {
  $$LocalDescriptionHintsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get descriptionKey => $composableBuilder(
    column: $table.descriptionKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get walletId =>
      $composableBuilder(column: $table.walletId, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get privacyMode => $composableBuilder(
    column: $table.privacyMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get useCount =>
      $composableBuilder(column: $table.useCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => column,
  );
}

class $$LocalDescriptionHintsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalDescriptionHintsTable,
          LocalDescriptionHint,
          $$LocalDescriptionHintsTableFilterComposer,
          $$LocalDescriptionHintsTableOrderingComposer,
          $$LocalDescriptionHintsTableAnnotationComposer,
          $$LocalDescriptionHintsTableCreateCompanionBuilder,
          $$LocalDescriptionHintsTableUpdateCompanionBuilder,
          (
            LocalDescriptionHint,
            BaseReferences<
              _$AppDatabase,
              $LocalDescriptionHintsTable,
              LocalDescriptionHint
            >,
          ),
          LocalDescriptionHint,
          PrefetchHooks Function()
        > {
  $$LocalDescriptionHintsTableTableManager(
    _$AppDatabase db,
    $LocalDescriptionHintsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalDescriptionHintsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalDescriptionHintsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalDescriptionHintsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> ownerId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> descriptionKey = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> walletId = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<String> privacyMode = const Value.absent(),
                Value<int> useCount = const Value.absent(),
                Value<DateTime> lastUsedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalDescriptionHintsCompanion(
                ownerId: ownerId,
                kind: kind,
                descriptionKey: descriptionKey,
                categoryId: categoryId,
                walletId: walletId,
                scope: scope,
                privacyMode: privacyMode,
                useCount: useCount,
                lastUsedAt: lastUsedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ownerId,
                required String kind,
                required String descriptionKey,
                required String categoryId,
                required String walletId,
                required String scope,
                required String privacyMode,
                Value<int> useCount = const Value.absent(),
                required DateTime lastUsedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalDescriptionHintsCompanion.insert(
                ownerId: ownerId,
                kind: kind,
                descriptionKey: descriptionKey,
                categoryId: categoryId,
                walletId: walletId,
                scope: scope,
                privacyMode: privacyMode,
                useCount: useCount,
                lastUsedAt: lastUsedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalDescriptionHintsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalDescriptionHintsTable,
      LocalDescriptionHint,
      $$LocalDescriptionHintsTableFilterComposer,
      $$LocalDescriptionHintsTableOrderingComposer,
      $$LocalDescriptionHintsTableAnnotationComposer,
      $$LocalDescriptionHintsTableCreateCompanionBuilder,
      $$LocalDescriptionHintsTableUpdateCompanionBuilder,
      (
        LocalDescriptionHint,
        BaseReferences<
          _$AppDatabase,
          $LocalDescriptionHintsTable,
          LocalDescriptionHint
        >,
      ),
      LocalDescriptionHint,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalWalletsTableTableManager get localWallets =>
      $$LocalWalletsTableTableManager(_db, _db.localWallets);
  $$LocalCategoriesTableTableManager get localCategories =>
      $$LocalCategoriesTableTableManager(_db, _db.localCategories);
  $$LocalDashboardTableTableManager get localDashboard =>
      $$LocalDashboardTableTableManager(_db, _db.localDashboard);
  $$LocalTransactionsTableTableManager get localTransactions =>
      $$LocalTransactionsTableTableManager(_db, _db.localTransactions);
  $$PendingMutationsTableTableManager get pendingMutations =>
      $$PendingMutationsTableTableManager(_db, _db.pendingMutations);
  $$CachedSyncChangesTableTableManager get cachedSyncChanges =>
      $$CachedSyncChangesTableTableManager(_db, _db.cachedSyncChanges);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
  $$SyncEventsTableTableManager get syncEvents =>
      $$SyncEventsTableTableManager(_db, _db.syncEvents);
  $$LocalCreditAccountsTableTableManager get localCreditAccounts =>
      $$LocalCreditAccountsTableTableManager(_db, _db.localCreditAccounts);
  $$LocalCreditBillsTableTableManager get localCreditBills =>
      $$LocalCreditBillsTableTableManager(_db, _db.localCreditBills);
  $$LocalCreditNotificationsTableTableManager get localCreditNotifications =>
      $$LocalCreditNotificationsTableTableManager(
        _db,
        _db.localCreditNotifications,
      );
  $$LocalCreditInstallmentsTableTableManager get localCreditInstallments =>
      $$LocalCreditInstallmentsTableTableManager(
        _db,
        _db.localCreditInstallments,
      );
  $$LocalDescriptionHintsTableTableManager get localDescriptionHints =>
      $$LocalDescriptionHintsTableTableManager(_db, _db.localDescriptionHints);
}
