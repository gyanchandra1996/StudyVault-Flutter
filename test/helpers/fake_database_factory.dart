import 'dart:io';
import 'package:sqflite/sqflite.dart';

/// Minimal in-memory [DatabaseFactory] stub for Flutter widget/unit tests on
/// desktop hosts where `sqflite_common_ffi` is not configured.
class FakeDatabaseFactory implements DatabaseFactory {
  final FakeDatabase _db = FakeDatabase();

  @override
  Future<String> getDatabasesPath() async => Directory.systemTemp.path;

  @override
  Future<Database> openDatabase(String path,
      {OpenDatabaseOptions? options}) async {
    return _db;
  }

  @override
  Future<bool> databaseExists(String path) async => false;

  @override
  Future<void> deleteDatabase(String path) async {}

  @override
  Future<void> setDatabasesPath(String path) async {}

  Future<T> debugInvokeMethod<T>(String method, [Object? arguments]) async {
    throw UnimplementedError(method);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDatabase implements Database {
  @override
  bool get isOpen => true;

  @override
  String get path => ':memory:';

  @override
  Future<void> close() async {}

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {}

  @override
  Future<int> rawInsert(String sql, [List<Object?>? arguments]) async => 1;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async =>
      1;

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async =>
      <Map<String, Object?>>[];

  @override
  Future<List<Map<String, Object?>>> rawQuery(String sql,
      [List<Object?>? arguments]) async {
    final lower = sql.toLowerCase();
    if (!lower.contains('group by') &&
        (lower.contains('count(') || lower.contains('sum('))) {
      return <Map<String, Object?>>[
        <String, Object?>{
          'COUNT(*)': 1,
          'count': 1,
          'cnt': 1,
          'total': 0,
          'total_secs': 0,
          'minutes': 0,
          'duration_minutes': 0,
        },
      ];
    }
    return <Map<String, Object?>>[];
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async =>
      1;

  @override
  Future<int> rawUpdate(String sql, [List<Object?>? arguments]) async => 1;

  @override
  Future<int> delete(String table,
          {String? where, List<Object?>? whereArgs}) async =>
      1;

  @override
  Future<int> rawDelete(String sql, [List<Object?>? arguments]) async => 1;

  @override
  Batch batch() => _FakeBatch();

  @override
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action,
      {bool? exclusive}) async {
    return action(_FakeTransaction());
  }

  @override
  Future<T> readTransaction<T>(
      Future<T> Function(Transaction txn) action) async {
    return action(_FakeTransaction());
  }

  @override
  Future<QueryCursor> queryCursor(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
    int? bufferSize,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<QueryCursor> rawQueryCursor(
    String sql,
    List<Object?>? arguments, {
    int? bufferSize,
  }) async {
    throw UnimplementedError();
  }

  @override
  Database get database => this;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTransaction extends FakeDatabase implements Transaction {}

class _FakeBatch implements Batch {
  @override
  Future<List<Object?>> commit(
          {bool? exclusive, bool? noResult, bool? continueOnError}) async =>
      const <Object?>[];

  @override
  Future<List<Object?>> apply({bool? noResult, bool? continueOnError}) async =>
      const <Object?>[];

  @override
  void delete(String table, {String? where, List<Object?>? whereArgs}) {}

  @override
  void execute(String sql, [List<Object?>? arguments]) {}

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {}

  @override
  void query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) {}

  @override
  void rawDelete(String sql, [List<Object?>? arguments]) {}

  @override
  void rawInsert(String sql, [List<Object?>? arguments]) {}

  @override
  void rawQuery(String sql, [List<Object?>? arguments]) {}

  @override
  void rawUpdate(String sql, [List<Object?>? arguments]) {}

  @override
  void update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {}

  @override
  int get length => 0;
}
