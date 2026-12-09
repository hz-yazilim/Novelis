import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/project.dart';

class ProjectRepository {
  ProjectRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;
  static const _uuid = Uuid();

  Future<List<Project>> getProjects() async {
    final db = await _database.database;
    final rows = await db.query(
      'projects',
      where: 'deleted_at IS NULL AND archived_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(Project.fromMap).toList(growable: false);
  }

  Future<List<Project>> getArchivedProjects() async {
    final db = await _database.database;
    final rows = await db.query(
      'projects',
      where: 'deleted_at IS NULL AND archived_at IS NOT NULL',
      orderBy: 'archived_at DESC',
    );
    return rows.map(Project.fromMap).toList(growable: false);
  }

  Future<List<Project>> getDeletedProjects() async {
    final db = await _database.database;
    final rows = await db.query(
      'projects',
      where: 'deleted_at IS NOT NULL',
      orderBy: 'deleted_at DESC',
    );
    return rows.map(Project.fromMap).toList(growable: false);
  }

  Future<void> restoreDeletedProject(String projectId) async {
    final db = await _database.database;
    final count = await db.update(
      'projects',
      {
        'deleted_at': null,
        'archived_at': null,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND deleted_at IS NOT NULL',
      whereArgs: [projectId],
    );
    if (count == 0) throw StateError('Silinmiş proje bulunamadı.');
  }

  Future<Project> createProject({
    required String title,
    required String description,
    required ProjectType type,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Proje başlığı boş olamaz.');
    }

    final db = await _database.database;
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final id = _uuid.v4();
    final normalizedDescription = description.trim();

    await db.insert('projects', {
      'id': id,
      'title': normalizedTitle,
      'description': normalizedDescription,
      'project_type': type == ProjectType.fiction ? 'fiction' : 'nonfiction',
      'created_at': timestamp,
      'updated_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    return Project(
      id: id,
      title: normalizedTitle,
      description: normalizedDescription,
      type: type,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateProject({
    required String projectId,
    required String title,
    required String description,
    required ProjectType type,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('Proje başlığı boş olamaz.');
    }

    final db = await _database.database;
    final count = await db.update(
      'projects',
      {
        'title': normalizedTitle,
        'description': description.trim(),
        'project_type': type == ProjectType.fiction ? 'fiction' : 'nonfiction',
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [projectId],
    );
    if (count == 0) throw StateError('Proje bulunamadı veya silinmiş.');
  }

  Future<void> archiveProject(String projectId) async {
    final db = await _database.database;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final count = await db.update(
      'projects',
      {'archived_at': timestamp, 'updated_at': timestamp},
      where: 'id = ? AND deleted_at IS NULL AND archived_at IS NULL',
      whereArgs: [projectId],
    );
    if (count == 0) throw StateError('Proje bulunamadı veya zaten arşivlenmiş.');
  }

  Future<void> restoreProject(String projectId) async {
    final db = await _database.database;
    final count = await db.update(
      'projects',
      {
        'archived_at': null,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND deleted_at IS NULL AND archived_at IS NOT NULL',
      whereArgs: [projectId],
    );
    if (count == 0) throw StateError('Arşivlenmiş proje bulunamadı.');
  }

  Future<void> softDeleteProject(String projectId) async {
    final db = await _database.database;
    final count = await db.update(
      'projects',
      {
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [projectId],
    );
    if (count == 0) throw StateError('Proje bulunamadı veya zaten silinmiş.');
  }
}
