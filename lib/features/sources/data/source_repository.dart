import 'dart:io';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/source_reference.dart';

class SourceRepository {
  SourceRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

  Future<List<SourceReference>> getSources(String projectId) async {
    final db = await _database.database;
    final rows = await db.query(
      'sources',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(SourceReference.fromMap).toList(growable: false);
  }

  Future<SourceReference> saveSource({
    String? sourceId,
    required String projectId,
    required SourceType type,
    required String title,
    required String author,
    required String publisher,
    required int? publicationYear,
    required String url,
    required String accessedAt,
    required String notes,
    String attachmentPath = '',
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Kaynak başlığı boş olamaz.');
    }
    if (publicationYear != null &&
        (publicationYear < 0 || publicationYear > 9999)) {
      throw ArgumentError('Yayın yılı geçersiz.');
    }
    final normalizedUrl = url.trim();
    if (normalizedUrl.isNotEmpty) {
      final uri = Uri.tryParse(normalizedUrl);
      if (uri == null ||
          !uri.hasScheme ||
          !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
          uri.host.isEmpty) {
        throw ArgumentError('Bağlantı http:// veya https:// ile başlamalı.');
      }
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final id = sourceId ?? _uuid.v4();
    final values = {
      'project_id': projectId,
      'source_type': type.name,
      'title': normalizedTitle,
      'author': author.trim(),
      'publisher': publisher.trim(),
      'publication_year': publicationYear,
      'url': normalizedUrl,
      'accessed_at': accessedAt.trim(),
      'notes': notes.trim(),
      'attachment_path': attachmentPath.trim(),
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
      if (project.first['project_type'] != 'nonfiction') {
        throw StateError('Kaynakça yalnızca kurgu dışı projelerde kullanılabilir.');
      }

      if (sourceId == null) {
        await txn.insert(
          'sources',
          {
            'id': id,
            ...values,
            'created_at': timestamp,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      } else {
        final updated = await txn.update(
          'sources',
          values,
          where: 'id = ? AND project_id = ?',
          whereArgs: [sourceId, projectId],
        );
        if (updated == 0) throw StateError('Kaynak bulunamadı.');
      }
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });

    return SourceReference(
      id: id,
      projectId: projectId,
      type: type,
      title: normalizedTitle,
      author: author.trim(),
      publisher: publisher.trim(),
      publicationYear: publicationYear,
      url: normalizedUrl,
      accessedAt: accessedAt.trim(),
      notes: notes.trim(),
      attachmentPath: attachmentPath.trim(),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> deleteSource({
    required String projectId,
    required String sourceId,
  }) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final existing = await txn.query(
        'sources',
        columns: ['id', 'attachment_path'],
        where: 'id = ? AND project_id = ?',
        whereArgs: [sourceId, projectId],
        limit: 1,
      );
      if (existing.isEmpty) throw StateError('Kaynak bulunamadı.');
      await txn.insert('sync_tombstones', {
        'id': _uuid.v4(),
        'entity_type': 'source',
        'record_id': sourceId,
        'project_id': projectId,
        'deleted_at': timestamp,
      });
      await txn.delete(
        'sources',
        where: 'id = ? AND project_id = ?',
        whereArgs: [sourceId, projectId],
      );
      final attachmentPath = existing.first['attachment_path'] as String? ?? '';
      if (attachmentPath.isNotEmpty) {
        final attachment = File(attachmentPath);
        if (await attachment.exists()) await attachment.delete();
      }
      await txn.update(
        'projects',
        {'updated_at': timestamp},
        where: 'id = ?',
        whereArgs: [projectId],
      );
    });
  }
}
