import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/chapter.dart';

class ChapterRepository {
  ChapterRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

  Future<int> getWordGoal(String chapterId) async {
    final db = await _database.database;
    final rows = await db.query(
      'sync_state',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['chapter_word_goal_$chapterId'],
      limit: 1,
    );
    return rows.isEmpty
        ? 1000
        : int.tryParse(rows.first['value'] as String) ?? 1000;
  }

  Future<void> saveWordGoal(String chapterId, int wordGoal) async {
    if (wordGoal <= 0 || wordGoal > 100000) {
      throw ArgumentError.value(
        wordGoal,
        'wordGoal',
        'Kelime hedefi 1–100000 arasında olmalı.',
      );
    }
    final db = await _database.database;
    await db.insert(
      'sync_state',
      {
        'key': 'chapter_word_goal_$chapterId',
        'value': wordGoal.toString(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, Object>> getEditorPreferences(String chapterId) async {
    final db = await _database.database;
    final keys = [
      'editor_theme_$chapterId',
      'editor_font_size_$chapterId',
      'editor_line_height_$chapterId',
    ];
    final rows = await db.query(
      'sync_state',
      columns: ['key', 'value'],
      where: 'key IN (${keys.map((_) => '?').join(',')})',
      whereArgs: keys,
    );
    final values = {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    final theme = values[keys[0]] ?? 'paper';
    final fontSize = double.tryParse(values[keys[1]] ?? '') ?? 18.0;
    final lineHeight = double.tryParse(values[keys[2]] ?? '') ?? 1.8;
    return {
      'theme': const {'paper', 'dark', 'sepia'}.contains(theme) ? theme : 'paper',
      'font_size': fontSize.clamp(14.0, 30.0),
      'line_height': lineHeight.clamp(1.2, 2.4),
    };
  }

  Future<void> saveEditorPreferences({
    required String chapterId,
    required String theme,
    required double fontSize,
    required double lineHeight,
  }) async {
    if (!const {'paper', 'dark', 'sepia'}.contains(theme)) {
      throw ArgumentError.value(theme, 'theme');
    }
    if (fontSize < 14 || fontSize > 30 || lineHeight < 1.2 || lineHeight > 2.4) {
      throw ArgumentError('Editör görünüm ayarları geçersiz.');
    }
    final db = await _database.database;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final values = {
      'editor_theme_$chapterId': theme,
      'editor_font_size_$chapterId': fontSize.toString(),
      'editor_line_height_$chapterId': lineHeight.toString(),
    };
    final batch = db.batch();
    for (final entry in values.entries) {
      batch.insert(
        'sync_state',
        {'key': entry.key, 'value': entry.value, 'updated_at': timestamp},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<Chapter>> getChapters(String projectId) async {
    final db = await _database.database;
    final rows = await db.query(
      'chapters',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(Chapter.fromMap).toList(growable: false);
  }

  Future<Chapter> createChapter({
    required String projectId,
    required String title,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Bölüm başlığı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final id = _uuid.v4();

    return db.transaction((txn) async {
      final project = await txn.query(
        'projects',
        columns: ['id'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [projectId],
        limit: 1,
      );
      if (project.isEmpty) {
        throw StateError('Bu proje bulunamadı veya silinmiş.');
      }

      final maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM chapters WHERE project_id = ?',
        [projectId],
      );
      final nextOrder = (maxRows.first['max_order'] as int) + 1;

      await txn.insert('chapters', {
        'id': id,
        'project_id': projectId,
        'title': normalizedTitle,
        'body': '',
        'sort_order': nextOrder,
        'created_at': timestamp,
        'updated_at': timestamp,
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      return Chapter(
        id: id,
        projectId: projectId,
        title: normalizedTitle,
        body: '',
        sortOrder: nextOrder,
        createdAt: now,
        updatedAt: now,
      );
    });
  }


  /// Creates an imported chapter atomically so a failed import cannot leave
  /// an empty chapter behind.
  Future<Chapter> createChapterWithBody({
    required String projectId,
    required String title,
    required String body,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Bölüm başlığı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final id = _uuid.v4();

    return db.transaction((txn) async {
      final project = await txn.query(
        'projects',
        columns: ['id'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [projectId],
        limit: 1,
      );
      if (project.isEmpty) {
        throw StateError('Bu proje bulunamadı veya silinmiş.');
      }

      final maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM chapters WHERE project_id = ?',
        [projectId],
      );
      final nextOrder = (maxRows.first['max_order'] as int) + 1;

      await txn.insert('chapters', {
        'id': id,
        'project_id': projectId,
        'title': normalizedTitle,
        'body': body,
        'sort_order': nextOrder,
        'created_at': timestamp,
        'updated_at': timestamp,
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      return Chapter(
        id: id,
        projectId: projectId,
        title: normalizedTitle,
        body: body,
        sortOrder: nextOrder,
        createdAt: now,
        updatedAt: now,
      );
    });
  }

  Future<void> updateChapterTitle({
    required String chapterId,
    required String title,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Bölüm başlığı boş olamaz.');
    }
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'chapters',
        columns: ['project_id'],
        where: 'id = ?',
        whereArgs: [chapterId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Bölüm artık mevcut değil.');
      final updatedAt = DateTime.now().millisecondsSinceEpoch;
      await txn.update(
        'chapters',
        {'title': normalizedTitle, 'updated_at': updatedAt},
        where: 'id = ?',
        whereArgs: [chapterId],
      );
      await txn.update(
        'projects',
        {'updated_at': updatedAt},
        where: 'id = ?',
        whereArgs: [rows.first['project_id']],
      );
    });
  }

  Future<void> deleteChapter(String chapterId) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'chapters',
        columns: ['project_id'],
        where: 'id = ?',
        whereArgs: [chapterId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'chapter',
        'record_id': chapterId,
        'project_id': rows.first['project_id'],
        'deleted_at': timestamp,
      });
      await txn.delete('chapters', where: 'id = ?', whereArgs: [chapterId]);
      await txn.delete(
        'sync_state',
        where: 'key = ?',
        whereArgs: ['chapter_word_goal_$chapterId'],
      );
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [rows.first['project_id']],
      );
    });
  }

  Future<void> reorderChapters(String projectId, List<String> chapterIds) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'chapters',
        columns: ['id'],
        where: 'project_id = ?',
        whereArgs: [projectId],
      );
      final existingIds = existingRows.map((row) => row['id'] as String).toSet();
      if (chapterIds.length != existingIds.length ||
          chapterIds.toSet().length != chapterIds.length ||
          !chapterIds.toSet().containsAll(existingIds)) {
        throw ArgumentError('Bölüm sıralaması geçersiz.');
      }

      final batch = txn.batch();
      for (var index = 0; index < chapterIds.length; index++) {
        batch.update(
          'chapters',
          {'sort_order': index},
          where: 'id = ? AND project_id = ?',
          whereArgs: [chapterIds[index], projectId],
        );
      }
      await batch.commit(noResult: true);
      await txn.update(
        'projects',
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });
  }

  Future<void> saveChapterBody(
    String chapterId,
    String body, {
    bool createRevision = false,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'chapters',
        columns: ['body', 'project_id'],
        where: 'id = ?',
        whereArgs: [chapterId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Bölüm artık mevcut değil.');

      final previousBody = rows.first['body'] as String? ?? '';
      if (previousBody == body) return;

      if (createRevision) {
        await txn.insert('revisions', {
          'id': _uuid.v4(),
          'chapter_id': chapterId,
          'body_snapshot': previousBody,
          'word_count': _countWords(previousBody),
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      }

      final updatedAt = DateTime.now().millisecondsSinceEpoch;
      await txn.update(
        'chapters',
        {
          'body': body,
          'updated_at': updatedAt,
        },
        where: 'id = ?',
        whereArgs: [chapterId],
      );
      await txn.update(
        'projects',
        {'updated_at': updatedAt},
        where: 'id = ?',
        whereArgs: [rows.first['project_id']],
      );
    });
  }

  Future<void> createRevisionSnapshot({
    required String chapterId,
    required String bodySnapshot,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final chapterRows = await txn.query(
        'chapters',
        columns: ['project_id'],
        where: 'id = ?',
        whereArgs: [chapterId],
        limit: 1,
      );
      if (chapterRows.isEmpty) throw StateError('Bölüm artık mevcut değil.');

      final latestRows = await txn.query(
        'revisions',
        columns: ['body_snapshot'],
        where: 'chapter_id = ?',
        whereArgs: [chapterId],
        orderBy: 'created_at DESC',
        limit: 1,
      );
      if (latestRows.isNotEmpty &&
          latestRows.first['body_snapshot'] == bodySnapshot) {
        return;
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await txn.insert('revisions', {
        'id': _uuid.v4(),
        'chapter_id': chapterId,
        'body_snapshot': bodySnapshot,
        'word_count': _countWords(bodySnapshot),
        'created_at': timestamp,
      });
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [chapterRows.first['project_id']],
      );
    });
  }

  Future<List<ChapterRevision>> getRevisions(String chapterId) async {
    final db = await _database.database;
    final rows = await db.query(
      'revisions',
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
      orderBy: 'created_at DESC',
    );
    return rows.map(ChapterRevision.fromMap).toList(growable: false);
  }

  Future<void> restoreRevision({
    required String chapterId,
    required String revisionId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final chapterRows = await txn.query(
        'chapters',
        columns: ['body', 'project_id'],
        where: 'id = ?',
        whereArgs: [chapterId],
        limit: 1,
      );
      final revisionRows = await txn.query(
        'revisions',
        columns: ['body_snapshot'],
        where: 'id = ? AND chapter_id = ?',
        whereArgs: [revisionId, chapterId],
        limit: 1,
      );
      if (chapterRows.isEmpty || revisionRows.isEmpty) {
        throw StateError('Bölüm veya sürüm artık mevcut değil.');
      }

      final currentBody = chapterRows.first['body'] as String? ?? '';
      final restoredBody = revisionRows.first['body_snapshot'] as String? ?? '';
      if (currentBody == restoredBody) return;

      // Preserve the current manuscript before restoring an older snapshot.
      await txn.insert('revisions', {
        'id': _uuid.v4(),
        'chapter_id': chapterId,
        'body_snapshot': currentBody,
        'word_count': _countWords(currentBody),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      final updatedAt = DateTime.now().millisecondsSinceEpoch;
      await txn.update(
        'chapters',
        {
          'body': restoredBody,
          'updated_at': updatedAt,
        },
        where: 'id = ?',
        whereArgs: [chapterId],
      );
      await txn.update(
        'projects',
        {'updated_at': updatedAt},
        where: 'id = ?',
        whereArgs: [chapterRows.first['project_id']],
      );
    });
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<Map<String, Object?>> getReaderPreferences(String projectId) async {
    final db = await _database.database;
    final keys = [
      'reader_page_size_$projectId',
      'reader_paper_theme_$projectId',
      'reader_font_size_$projectId',
      'reader_line_height_$projectId',
      'reader_page_index_$projectId',
    ];
    final rows = await db.query(
      'sync_state',
      columns: ['key', 'value'],
      where: 'key IN (${keys.map((_) => '?').join(',')})',
      whereArgs: keys,
    );
    final values = {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    return {
      'page_size': values[keys[0]] ?? 'novel',
      'paper_theme': values[keys[1]] ?? 'ivory',
      'font_size': double.tryParse(values[keys[2]] ?? '') ?? 16.0,
      'line_height': double.tryParse(values[keys[3]] ?? '') ?? 1.65,
      'page_index': int.tryParse(values[keys[4]] ?? '') ?? 0,
    };
  }

  Future<void> saveReaderPreferences({
    required String projectId,
    required String pageSize,
    required String paperTheme,
    required double fontSize,
    required double lineHeight,
    required int pageIndex,
  }) async {
    if (!const {'a4', 'a5', 'novel'}.contains(pageSize)) {
      throw ArgumentError.value(pageSize, 'pageSize');
    }
    if (!const {'ivory', 'white', 'dark'}.contains(paperTheme)) {
      throw ArgumentError.value(paperTheme, 'paperTheme');
    }
    if (fontSize < 12 || fontSize > 24 ||
        lineHeight < 1.3 || lineHeight > 2.1 || pageIndex < 0) {
      throw ArgumentError('Okuma ayarları geçersiz.');
    }
    final db = await _database.database;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final values = <String, String>{
      'reader_page_size_$projectId': pageSize,
      'reader_paper_theme_$projectId': paperTheme,
      'reader_font_size_$projectId': fontSize.toString(),
      'reader_line_height_$projectId': lineHeight.toString(),
      'reader_page_index_$projectId': pageIndex.toString(),
    };
    final batch = db.batch();
    for (final entry in values.entries) {
      batch.insert(
        'sync_state',
        {
          'key': entry.key,
          'value': entry.value,
          'updated_at': timestamp,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}

class ChapterRevision {
  const ChapterRevision({
    required this.id,
    required this.chapterId,
    required this.bodySnapshot,
    required this.wordCount,
    required this.createdAt,
  });

  final String id;
  final String chapterId;
  final String bodySnapshot;
  final int wordCount;
  final DateTime createdAt;

  factory ChapterRevision.fromMap(Map<String, Object?> map) => ChapterRevision(
        id: map['id']! as String,
        chapterId: map['chapter_id']! as String,
        bodySnapshot: map['body_snapshot']! as String,
        wordCount: map['word_count']! as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
      );
}
