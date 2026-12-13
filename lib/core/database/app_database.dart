import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Future<Database>? _databaseFuture;

  Future<Database> get database =>
      _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final root = await getDatabasesPath();
    return openDatabase(
      p.join(root, 'novelis.db'),
      version: 6,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (database, version) async {
        await _createCoreTables(database);
        await _createCharacterTables(database);
        await _createSourceTables(database);
        await _createStoryMemoryTables(database);
        await _createSyncTables(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createCharacterTables(database);
        }
        if (oldVersion < 3) {
          await _createSourceTables(database);
        }
        if (oldVersion < 4) {
          await _createStoryMemoryTables(database);
        }
        if (oldVersion < 5) {
          await _createSyncTables(database);
        }
        if (oldVersion < 6) {
          await database.execute(
            "ALTER TABLE sources ADD COLUMN attachment_path TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
  }

  Future<void> _createCoreTables(DatabaseExecutor database) async {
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
  }

  Future<void> _createSourceTables(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE sources (
        id TEXT PRIMARY KEY,
        project_id TEXT NOT NULL,
        source_type TEXT NOT NULL CHECK(source_type IN ('book', 'article', 'website', 'report', 'other')),
        title TEXT NOT NULL,
        author TEXT NOT NULL DEFAULT '',
        publisher TEXT NOT NULL DEFAULT '',
        publication_year INTEGER,
        url TEXT NOT NULL DEFAULT '',
        accessed_at TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        attachment_path TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_sources_project_title
      ON sources(project_id, title COLLATE NOCASE)
    ''');
  }

  Future<void> _createSyncTables(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE sync_state (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await database.execute('''
      CREATE TABLE sync_tombstones (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL CHECK(entity_type IN (
          'chapter',
          'character',
          'relationship',
          'source',
          'world_note',
          'timeline_event'
        )),
        record_id TEXT NOT NULL,
        project_id TEXT NOT NULL,
        deleted_at INTEGER NOT NULL,
        UNIQUE(entity_type, record_id)
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_sync_tombstones_deleted
      ON sync_tombstones(deleted_at)
    ''');
  }

  Future<void> _createStoryMemoryTables(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE world_notes (
        id TEXT PRIMARY KEY,
        project_id TEXT NOT NULL,
        category TEXT NOT NULL CHECK(category IN ('place', 'organization', 'rule', 'object', 'culture', 'other')),
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_world_notes_project_category
      ON world_notes(project_id, category, title COLLATE NOCASE)
    ''');
    await database.execute('''
      CREATE TABLE timeline_events (
        id TEXT PRIMARY KEY,
        project_id TEXT NOT NULL,
        title TEXT NOT NULL,
        story_date TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_timeline_events_project_order
      ON timeline_events(project_id, sort_order, created_at)
    ''');
  }

  Future<void> _createCharacterTables(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE characters (
        id TEXT PRIMARY KEY,
        project_id TEXT NOT NULL,
        name TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        traits TEXT NOT NULL DEFAULT '',
        backstory TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_characters_project_name
      ON characters(project_id, name COLLATE NOCASE)
    ''');
    await database.execute('''
      CREATE TABLE character_relationships (
        id TEXT PRIMARY KEY,
        project_id TEXT NOT NULL,
        from_character_id TEXT NOT NULL,
        to_character_id TEXT NOT NULL,
        relationship_type TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        CHECK(from_character_id <> to_character_id),
        FOREIGN KEY(project_id) REFERENCES projects(id) ON DELETE CASCADE,
        FOREIGN KEY(from_character_id) REFERENCES characters(id) ON DELETE CASCADE,
        FOREIGN KEY(to_character_id) REFERENCES characters(id) ON DELETE CASCADE,
        UNIQUE(from_character_id, to_character_id, relationship_type)
      )
    ''');
    await database.execute('''
      CREATE INDEX idx_character_relationships_project
      ON character_relationships(project_id)
    ''');
  }
}
