import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Future<Database>? _databaseFuture;

  Future<Database> get database {
    // Cache the opening future so concurrent first reads cannot open the same
    // SQLite database more than once.
    return _databaseFuture ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    final root = await getDatabasesPath();
    return openDatabase(
      p.join(root, 'novelis.db'),
      version: 1,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE projects (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            description TEXT NOT NULL DEFAULT '',
            project_type TEXT NOT NULL CHECK(project_type IN ('fiction', 'nonfiction')),
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            archived_at INTEGER,
            deleted_at INTEGER
          )
        ''');
        await database.execute('''
          CREATE TABLE chapters (
            id TEXT PRIMARY KEY,
            project_id TEXT NOT NULL,
            title TEXT NOT NULL,
            body TEXT NOT NULL DEFAULT '',
            sort_order INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE
          )
        ''');
        await database.execute('''
          CREATE INDEX idx_chapters_project_order
          ON chapters(project_id, sort_order)
        ''');
        await database.execute('''
          CREATE TABLE revisions (
            id TEXT PRIMARY KEY,
            chapter_id TEXT NOT NULL,
            body_snapshot TEXT NOT NULL,
            word_count INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            FOREIGN KEY(chapter_id) REFERENCES chapters(id) ON DELETE CASCADE
          )
        ''');
        await database.execute('''
          CREATE INDEX idx_revisions_chapter_date
          ON revisions(chapter_id, created_at DESC)
        ''');
      },
    );
  }
}
