import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/timeline_event.dart';
import '../domain/world_note.dart';

class StoryMemoryRepository {
  StoryMemoryRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

  Future<void> _ensureFictionProject(
    DatabaseExecutor database,
    String projectId,
  ) async {
    final rows = await database.query(
      'projects',
      columns: ['project_type'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [projectId],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['project_type'] != 'fiction') {
      throw StateError('Bu işlem yalnızca mevcut kurgu projelerinde kullanılabilir.');
    }
  }

  Future<List<WorldNote>> getWorldNotes(String projectId) async {
    final db = await _database.database;
    final rows = await db.query(
      'world_notes',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'category ASC, title COLLATE NOCASE ASC',
    );
    return rows.map(WorldNote.fromMap).toList(growable: false);
  }

  Future<WorldNote> saveWorldNote({
    String? id,
    required String projectId,
    required WorldNoteCategory category,
    required String title,
    required String content,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Not başlığı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final noteId = id ?? _uuid.v4();

    return db.transaction((txn) async {
      await _ensureFictionProject(txn, projectId);
      if (id == null) {
        await txn.insert(
          'world_notes',
          {
            'id': noteId,
            'project_id': projectId,
            'category': category.databaseValue,
            'title': normalizedTitle,
            'content': content,
            'created_at': timestamp,
            'updated_at': timestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        return WorldNote(
          id: noteId,
          projectId: projectId,
          category: category,
          title: normalizedTitle,
          content: content,
          createdAt: now,
          updatedAt: now,
        );
      }

      final updated = await txn.update(
        'world_notes',
        {
          'category': category.databaseValue,
          'title': normalizedTitle,
          'content': content,
          'updated_at': timestamp,
        },
        where: 'id = ? AND project_id = ?',
        whereArgs: [noteId, projectId],
      );
      if (updated == 0) throw StateError('Evren notu artık mevcut değil.');

      final existing = await txn.query(
        'world_notes',
        columns: ['created_at'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [noteId, projectId],
        limit: 1,
      );
      return WorldNote(
        id: noteId,
        projectId: projectId,
        category: category,
        title: normalizedTitle,
        content: content,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          existing.first['created_at']! as int,
        ),
        updatedAt: now,
      );
    });
  }

  Future<void> deleteWorldNote({
    required String projectId,
    required String noteId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await _ensureFictionProject(txn, projectId);
      final existing = await txn.query(
        'world_notes',
        columns: ['id'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [noteId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) return;
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'world_note',
        'record_id': noteId,
        'project_id': projectId,
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
      });
      await txn.delete(
        'world_notes',
        where: 'id = ? AND project_id = ?',
        whereArgs: [noteId, projectId],
      );
    });
  }

  Future<List<TimelineEvent>> getTimelineEvents(String projectId) async {
    final db = await _database.database;
    final rows = await db.query(
      'timeline_events',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(TimelineEvent.fromMap).toList(growable: false);
  }

  Future<TimelineEvent> saveTimelineEvent({
    String? id,
    required String projectId,
    required String title,
    required String storyDate,
    required String description,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Olay başlığı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final eventId = id ?? _uuid.v4();

    return db.transaction((txn) async {
      await _ensureFictionProject(txn, projectId);
      if (id == null) {
        final maxRows = await txn.rawQuery(
          'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM timeline_events WHERE project_id = ?',
          [projectId],
        );
        final nextOrder = (maxRows.first['max_order'] as int) + 1;
        await txn.insert(
          'timeline_events',
          {
            'id': eventId,
            'project_id': projectId,
            'title': normalizedTitle,
            'story_date': storyDate.trim(),
            'description': description,
            'sort_order': nextOrder,
            'created_at': timestamp,
            'updated_at': timestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        return TimelineEvent(
          id: eventId,
          projectId: projectId,
          title: normalizedTitle,
          storyDate: storyDate.trim(),
          description: description,
          sortOrder: nextOrder,
          createdAt: now,
          updatedAt: now,
        );
      }

      final existing = await txn.query(
        'timeline_events',
        columns: ['created_at', 'sort_order'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [eventId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Zaman çizelgesi olayı artık mevcut değil.');
      }
      await txn.update(
        'timeline_events',
        {
          'title': normalizedTitle,
          'story_date': storyDate.trim(),
          'description': description,
          'updated_at': timestamp,
        },
        where: 'id = ? AND project_id = ?',
        whereArgs: [eventId, projectId],
      );
      return TimelineEvent(
        id: eventId,
        projectId: projectId,
        title: normalizedTitle,
        storyDate: storyDate.trim(),
        description: description,
        sortOrder: existing.first['sort_order']! as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          existing.first['created_at']! as int,
        ),
        updatedAt: now,
      );
    });
  }

  Future<void> deleteTimelineEvent({
    required String projectId,
    required String eventId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await _ensureFictionProject(txn, projectId);
      final existing = await txn.query(
        'timeline_events',
        columns: ['id'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [eventId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) return;
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'timeline_event',
        'record_id': eventId,
        'project_id': projectId,
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
      });
      await txn.delete(
        'timeline_events',
        where: 'id = ? AND project_id = ?',
        whereArgs: [eventId, projectId],
      );
    });
  }

  Future<void> reorderTimelineEvents(
    String projectId,
    List<String> eventIds,
  ) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      await _ensureFictionProject(txn, projectId);
      final rows = await txn.query(
        'timeline_events',
        columns: ['id'],
        where: 'project_id = ?',
        whereArgs: [projectId],
      );
      final existingIds = rows.map((row) => row['id'] as String).toSet();
      if (eventIds.length != existingIds.length ||
          eventIds.toSet().length != eventIds.length ||
          !eventIds.toSet().containsAll(existingIds)) {
        throw ArgumentError('Zaman çizelgesi sıralaması geçersiz.');
      }

      final batch = txn.batch();
      for (var index = 0; index < eventIds.length; index++) {
        batch.update(
          'timeline_events',
          {
            'sort_order': index,
            'updated_at': DateTime.now().millisecondsSinceEpoch,
          },
          where: 'id = ? AND project_id = ?',
          whereArgs: [eventIds[index], projectId],
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
