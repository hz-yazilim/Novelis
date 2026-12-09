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

    await db.insert('projects', {
      'id': id,
      'title': normalizedTitle,
      'description': description.trim(),
      'project_type': type == ProjectType.fiction ? 'fiction' : 'nonfiction',
      'created_at': timestamp,
      'updated_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    return Project(
      id: id,
      title: normalizedTitle,
      description: description.trim(),
      type: type,
      createdAt: now,
      updatedAt: now,
    );
  }
}
