import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/character.dart';

class CharacterRepository {
  CharacterRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

  Future<List<StoryCharacter>> getCharacters(String projectId) async {
    final db = await _database.database;
    final rows = await db.query(
      'characters',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(StoryCharacter.fromMap).toList(growable: false);
  }

  Future<StoryCharacter> saveCharacter({
    String? characterId,
    required String projectId,
    required String name,
    required String role,
    required String description,
    required String traits,
    required String backstory,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('Karakter adı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final id = characterId ?? _uuid.v4();
    final values = {
      'project_id': projectId,
      'name': normalizedName,
      'role': role.trim(),
      'description': description.trim(),
      'traits': traits.trim(),
      'backstory': backstory.trim(),
      'updated_at': timestamp,
    };

    await db.transaction((txn) async {
      final project = await txn.query(
        'projects',
        columns: ['id', 'project_type'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [projectId],
        limit: 1,
      );
      if (project.isEmpty) throw StateError('Proje bulunamadı.');
      if (project.first['project_type'] != 'fiction') {
        throw StateError('Karakter kartları yalnızca kurgu projelerinde kullanılabilir.');
      }

      if (characterId == null) {
        await txn.insert(
          'characters',
          {
            'id': id,
            ...values,
            'created_at': timestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      } else {
        final updated = await txn.update(
          'characters',
          values,
          where: 'id = ? AND project_id = ?',
          whereArgs: [characterId, projectId],
        );
        if (updated == 0) throw StateError('Karakter bulunamadı.');
      }
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });

    return StoryCharacter(
      id: id,
      projectId: projectId,
      name: normalizedName,
      role: role.trim(),
      description: description.trim(),
      traits: traits.trim(),
      backstory: backstory.trim(),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> deleteCharacter({
    required String projectId,
    required String characterId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final existing = await txn.query(
        'characters',
        columns: ['id'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [characterId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) throw StateError('Karakter bulunamadı.');
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'character',
        'record_id': characterId,
        'project_id': projectId,
        'deleted_at': timestamp,
      });
      await txn.delete(
        'characters',
        where: 'id = ? AND project_id = ?',
        whereArgs: [characterId, projectId],
      );
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });
  }

  Future<List<CharacterRelationship>> getRelationships(
    String projectId,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'character_relationships',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'created_at ASC',
    );
    return rows
        .map(CharacterRelationship.fromMap)
        .toList(growable: false);
  }

  Future<void> saveRelationship({
    String? relationshipId,
    required String projectId,
    required String fromCharacterId,
    required String toCharacterId,
    required String relationshipType,
    required String description,
  }) async {
    final normalizedType = relationshipType.trim();
    if (normalizedType.isEmpty) {
      throw ArgumentError('İlişki türü boş olamaz.');
    }
    if (fromCharacterId == toCharacterId) {
      throw ArgumentError('Bir karakter kendisiyle ilişkilendirilemez.');
    }

    final db = await _database.database;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final count = await txn.query(
        'characters',
        columns: ['id'],
        where: 'project_id = ? AND id IN (?, ?)',
        whereArgs: [projectId, fromCharacterId, toCharacterId],
      );
      if (count.length != 2) {
        throw StateError('İlişkiye eklenecek karakterler aynı projede bulunmalı.');
      }

      final values = {
        'project_id': projectId,
        'from_character_id': fromCharacterId,
        'to_character_id': toCharacterId,
        'relationship_type': normalizedType,
        'description': description.trim(),
        'updated_at': timestamp,
      };
      if (relationshipId == null) {
        await txn.insert(
          'character_relationships',
          {
            'id': _uuid.v4(),
            ...values,
            'created_at': timestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      } else {
        final updated = await txn.update(
          'character_relationships',
          values,
          where: 'id = ? AND project_id = ?',
          whereArgs: [relationshipId, projectId],
        );
        if (updated == 0) throw StateError('Karakter ilişkisi bulunamadı.');
      }
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });
  }

  Future<void> deleteRelationship({
    required String projectId,
    required String relationshipId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final existing = await txn.query(
        'character_relationships',
        columns: ['id'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [relationshipId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Karakter ilişkisi bulunamadı.');
      }
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'relationship',
        'record_id': relationshipId,
        'project_id': projectId,
        'deleted_at': timestamp,
      });
      await txn.delete(
        'character_relationships',
        where: 'id = ? AND project_id = ?',
        whereArgs: [relationshipId, projectId],
      );
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });
  }
}
