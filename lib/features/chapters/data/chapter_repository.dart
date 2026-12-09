import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/chapter.dart';

class ChapterRepository {
  ChapterRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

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

  Future<void> saveChapterBody(
    String chapterId,
    String body, {
    bool createRevision = false,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'chapters',
        columns: ['body'],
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

      await txn.update(
        'chapters',
        {
          'body': body,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [chapterId],
      );
    });
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\\s+')).length;
  }
}
