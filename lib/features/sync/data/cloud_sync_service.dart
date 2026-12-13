import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/backend/supabase_config.dart';
import '../../../core/database/app_database.dart';

class CloudSyncResult {
  const CloudSyncResult({
    required this.uploaded,
    required this.downloaded,
    required this.deleted,
  });

  final int uploaded;
  final int downloaded;
  final int deleted;
}

class CloudSyncService {
  CloudSyncService({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _pageSize = 400;
  static const _batchSize = 100;

  static const _entityTables = <String, String>{
    'chapter': 'novelis_chapters',
    'character': 'novelis_characters',
    'relationship': 'novelis_character_relationships',
    'source': 'novelis_sources',
    'world_note': 'novelis_world_notes',
    'timeline_event': 'novelis_timeline_events',
  };

  Future<CloudSyncResult> sync() async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Bulut senkronizasyonu için Supabase ayarları gerekli.');
    }

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Senkronizasyon için Google hesabınla giriş yapmalısın.');
    }

    final db = await _database.database;
    await _claimLocalDatabase(db, user.id);

    var uploaded = 0;
    var downloaded = 0;
    var deleted = 0;

    deleted += await _syncTombstones(
      db: db,
      client: client,
      userId: user.id,
    );

    const tables = [
      ('projects', 'novelis_projects', false),
      ('chapters', 'novelis_chapters', false),
      ('revisions', 'novelis_revisions', true),
      ('characters', 'novelis_characters', false),
      ('character_relationships', 'novelis_character_relationships', false),
      ('world_notes', 'novelis_world_notes', false),
      ('timeline_events', 'novelis_timeline_events', false),
    ];

    final syncTables = [
      ...tables,
      ('sources', 'novelis_sources', false),
    ];

    for (final table in syncTables) {
      final result = await _syncTable(
        db: db,
        client: client,
        userId: user.id,
        localTable: table.$1,
        remoteTable: table.$2,
        immutable: table.$3,
      );
      uploaded += result.$1;
      downloaded += result.$2;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'sync_state',
      {
        'key': 'last_sync_at',
        'value': timestamp.toString(),
        'updated_at': timestamp,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return CloudSyncResult(
      uploaded: uploaded,
      downloaded: downloaded,
      deleted: deleted,
    );
  }

  Future<bool> hasSyncConsent() async {
    if (!SupabaseConfig.isConfigured) return false;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return false;
    final db = await _database.database;
    final rows = await db.query(
      'sync_state',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['sync_consent_$userId'],
      limit: 1,
    );
    return rows.isNotEmpty && rows.first['value'] == 'granted';
  }

  Future<void> grantSyncConsent() async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Supabase ayarları yapılmamış.');
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) throw StateError('Önce giriş yapmalısın.');
    final db = await _database.database;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'sync_state',
      {
        'key': 'sync_consent_$userId',
        'value': 'granted',
        'updated_at': timestamp,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _claimLocalDatabase(Database db, String userId) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        'sync_state',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: ['owner_id'],
        limit: 1,
      );
      if (rows.isEmpty) {
        await txn.insert('sync_state', {
          'key': 'owner_id',
          'value': userId,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        });
        return;
      }
      if (rows.first['value'] != userId) {
        throw StateError(
          'Bu cihazdaki yerel kitaplık başka bir hesapla eşleştirilmiş. Veri karışmasını önlemek için hesap değiştirerek eşitleme durduruldu.',
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> _fetchRemoteRows(
    SupabaseClient client,
    String table,
    String userId,
  ) async {
    final allRows = <Map<String, dynamic>>[];
    var start = 0;
    while (true) {
      final page = await client
          .from(table)
          .select()
          .eq('owner_id', userId)
          .range(start, start + _pageSize - 1);
      final rows = List<Map<String, dynamic>>.from(page);
      allRows.addAll(rows);
      if (rows.length < _pageSize) break;
      start += _pageSize;
    }
    return allRows;
  }

  Future<int> _syncTombstones({
    required Database db,
    required SupabaseClient client,
    required String userId,
  }) async {
    final localTombstones = await db.query(
      'sync_tombstones',
      orderBy: 'deleted_at ASC',
    );
    final remoteTombstones = await _fetchRemoteRows(
      client,
      'novelis_sync_tombstones',
      userId,
    );

    final remoteByKey = {
      for (final row in remoteTombstones)
        '${row['entity_type']}:${row['record_id']}': row,
    };
    final pendingRemote = <Map<String, dynamic>>[];
    for (final tombstone in localTombstones) {
      final key = '${tombstone['entity_type']}:${tombstone['record_id']}';
      if (remoteByKey.containsKey(key)) continue;
      pendingRemote.add({
        'owner_id': userId,
        'entity_type': tombstone['entity_type'],
        'record_id': tombstone['record_id'],
        'project_id': tombstone['project_id'],
        'deleted_at': _toIso(tombstone['deleted_at']),
      });
    }
    await _upsertBatches(
      client,
      'novelis_sync_tombstones',
      pendingRemote,
      onConflict: 'owner_id,entity_type,record_id',
    );

    final allTombstones = <String, Map<String, dynamic>>{
      ...remoteByKey,
      for (final row in localTombstones)
        '${row['entity_type']}:${row['record_id']}': {
          ...row,
          'owner_id': userId,
        },
    };

    if (allTombstones.isEmpty) return 0;

    await db.transaction((txn) async {
      for (final tombstone in allTombstones.values) {
        final entityType = tombstone['entity_type'] as String;
        final localTable = _localTableForEntity(entityType);
        if (localTable == null) continue;
        await txn.delete(
          localTable,
          where: 'id = ?',
          whereArgs: [tombstone['record_id']],
        );
      }
    });

    final remoteDeletes = <String, Set<String>>{};
    for (final tombstone in allTombstones.values) {
      final entityType = tombstone['entity_type'] as String;
      final remoteTable = _entityTables[entityType];
      if (remoteTable == null) continue;
      remoteDeletes
          .putIfAbsent(remoteTable, () => <String>{})
          .add(tombstone['record_id'] as String);
    }
    for (final entry in remoteDeletes.entries) {
      final ids = entry.value.toList();
      for (var start = 0; start < ids.length; start += _batchSize) {
        final end = (start + _batchSize < ids.length)
            ? start + _batchSize
            : ids.length;
        await client
            .from(entry.key)
            .delete()
            .eq('owner_id', userId)
            .inFilter('id', ids.sublist(start, end));
      }
    }

    if (localTombstones.isNotEmpty) {
      final ids = localTombstones.map((row) => row['id'] as String).toList();
      for (final id in ids) {
        await db.delete(
          'sync_tombstones',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    return allTombstones.length;
  }

  String? _localTableForEntity(String entityType) {
    switch (entityType) {
      case 'chapter':
        return 'chapters';
      case 'character':
        return 'characters';
      case 'relationship':
        return 'character_relationships';
      case 'source':
        return 'sources';
      case 'world_note':
        return 'world_notes';
      case 'timeline_event':
        return 'timeline_events';
      default:
        return null;
    }
  }

  Future<(int, int)> _syncTable({
    required Database db,
    required SupabaseClient client,
    required String userId,
    required String localTable,
    required String remoteTable,
    required bool immutable,
  }) async {
    final localRows = localTable == 'revisions'
        ? await db.rawQuery('''
            SELECT revisions.*, chapters.project_id
            FROM revisions
            INNER JOIN chapters ON chapters.id = revisions.chapter_id
          ''')
        : await db.query(localTable);
    final remoteRows = await _fetchRemoteRows(client, remoteTable, userId);
    final localById = {
      for (final row in localRows) row['id'] as String: row,
    };
    final remoteById = {
      for (final row in remoteRows) row['id'] as String: row,
    };

    final localTombstones = await db.query(
      'sync_tombstones',
      columns: ['entity_type', 'record_id'],
    );
    final tombstonedIds = localTombstones
        .map((row) => '${row['entity_type']}:${row['record_id']}')
        .toSet();
    final entityType = _entityTypeForLocalTable(localTable);

    final toUpload = <Map<String, dynamic>>[];
    final toInsert = <Map<String, Object?>>[];
    final toUpdate = <Map<String, Object?>>[];

    for (final remote in remoteRows) {
      final id = remote['id'] as String;
      if (entityType != null && tombstonedIds.contains('$entityType:$id')) {
        continue;
      }

      final local = localById[id];
      if (local == null) {
        toInsert.add(_remoteToLocal(remote, localTable));
        continue;
      }

      if (!immutable &&
          _remoteTimestamp(remote, localTable) >
              _localTimestamp(local, localTable)) {
        toUpdate.add(_remoteToLocal(remote, localTable));
      } else if (!immutable) {
        toUpload.add(_localToRemote(local, userId));
      }
    }

    for (final local in localRows) {
      final id = local['id'] as String;
      if (remoteById.containsKey(id)) continue;
      if (entityType != null && tombstonedIds.contains('$entityType:$id')) {
        continue;
      }
      toUpload.add(_localToRemote(local, userId));
    }

    if (toInsert.isNotEmpty || toUpdate.isNotEmpty) {
      await db.transaction((txn) async {
        for (final row in toUpdate) {
          final id = row['id'] as String;
          final values = Map<String, Object?>.from(row)..remove('id');
          await txn.update(
            localTable,
            values,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        for (final row in toInsert) {
          await txn.insert(
            localTable,
            row,
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }
      });
    }

    await _upsertBatches(client, remoteTable, toUpload, onConflict: 'id');
    return (toUpload.length, toInsert.length + toUpdate.length);
  }

  String? _entityTypeForLocalTable(String localTable) {
    switch (localTable) {
      case 'chapters':
        return 'chapter';
      case 'characters':
        return 'character';
      case 'character_relationships':
        return 'relationship';
      case 'sources':
        return 'source';
      case 'world_notes':
        return 'world_note';
      case 'timeline_events':
        return 'timeline_event';
      default:
        return null;
    }
  }

  int _localTimestamp(Map<String, Object?> row, String localTable) {
    final value = localTable == 'revisions'
        ? row['created_at']
        : row['updated_at'];
    return (value as int? ?? 0) * 1000;
  }

  int _remoteTimestamp(Map<String, dynamic> row, String localTable) {
    final value = localTable == 'revisions'
        ? row['created_at']
        : row['updated_at'];
    if (value is! String) return 0;
    return DateTime.parse(value).microsecondsSinceEpoch;
  }

  Map<String, dynamic> _localToRemote(
    Map<String, Object?> row,
    String userId,
  ) {
    final result = Map<String, dynamic>.from(row)
      // Local PDF attachments never leave this device.
      ..remove('attachment_path');
    result['owner_id'] = userId;
    for (final column in [
      'created_at',
      'updated_at',
      'archived_at',
      'deleted_at',
    ]) {
      final value = result[column];
      if (value is int) result[column] = _toIso(value);
    }
    return result;
  }

  Map<String, Object?> _remoteToLocal(
    Map<String, dynamic> row,
    String localTable,
  ) {
    final result = Map<String, Object?>.from(row)
      ..remove('owner_id');
    if (localTable == 'sources') result['attachment_path'] = '';
    if (localTable == 'revisions') result.remove('project_id');
    for (final column in [
      'created_at',
      'updated_at',
      'archived_at',
      'deleted_at',
    ]) {
      final value = result[column];
      if (value is String) {
        result[column] = DateTime.parse(value).millisecondsSinceEpoch;
      }
    }
    return result;
  }

  String _toIso(Object? value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
          .toIso8601String();
    }
    return DateTime.now().toUtc().toIso8601String();
  }

  Future<void> _upsertBatches(
    SupabaseClient client,
    String table,
    List<Map<String, dynamic>> rows, {
    required String onConflict,
  }) async {
    for (var start = 0; start < rows.length; start += _batchSize) {
      final end = (start + _batchSize < rows.length)
          ? start + _batchSize
          : rows.length;
      await client.from(table).upsert(
            rows.sublist(start, end),
            onConflict: onConflict,
          );
    }
  }
}
