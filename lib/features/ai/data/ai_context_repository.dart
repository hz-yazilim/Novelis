import '../../../core/database/app_database.dart';
import '../domain/ai_context.dart';

class AiContextRepository {
  AiContextRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  static const int defaultMaxContextCharacters = 14000;
  static const int _chapterLimit = 4;
  static const int _chapterExcerptLimit = 2400;

  Future<AiContext> buildForProject(
    String projectId, {
    int maxCharacters = defaultMaxContextCharacters,
  }) async {
    if (maxCharacters < 1000) {
      throw ArgumentError.value(
        maxCharacters,
        'maxCharacters',
        'AI bağlam sınırı en az 1000 karakter olmalı.',
      );
    }

    final db = await _database.database;
    final projectRows = await db.query(
      'projects',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [projectId],
      limit: 1,
    );
    if (projectRows.isEmpty) {
      throw StateError('Proje bulunamadı veya silinmiş.');
    }

    final project = projectRows.first;
    final projectType = project['project_type'] as String? ?? 'fiction';
    final chapters = await db.query(
      'chapters',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'updated_at DESC',
      limit: _chapterLimit,
    );
    final characters = projectType == 'fiction'
        ? await db.query(
            'characters',
            where: 'project_id = ?',
            whereArgs: [projectId],
            orderBy: 'name COLLATE NOCASE ASC',
            limit: 20,
          )
        : const <Map<String, Object?>>[];
    final worldNotes = projectType == 'fiction'
        ? await db.query(
            'world_notes',
            where: 'project_id = ?',
            whereArgs: [projectId],
            orderBy: 'category ASC, title COLLATE NOCASE ASC',
            limit: 20,
          )
        : const <Map<String, Object?>>[];
    final relationships = projectType == 'fiction'
        ? await db.rawQuery(
            '''
            SELECT
              source.name AS from_name,
              target.name AS to_name,
              rel.relationship_type,
              rel.description
            FROM character_relationships rel
            INNER JOIN characters source ON source.id = rel.from_character_id
            INNER JOIN characters target ON target.id = rel.to_character_id
            WHERE rel.project_id = ?
            ORDER BY source.name COLLATE NOCASE, target.name COLLATE NOCASE
            LIMIT 30
            ''',
            [projectId],
          )
        : const <Map<String, Object?>>[];
    final timeline = projectType == 'fiction'
        ? await db.query(
            'timeline_events',
            where: 'project_id = ?',
            whereArgs: [projectId],
            orderBy: 'sort_order ASC',
            limit: 30,
          )
        : const <Map<String, Object?>>[];
    final sources = projectType == 'nonfiction'
        ? await db.query(
            'sources',
            where: 'project_id = ?',
            whereArgs: [projectId],
            orderBy: 'title COLLATE NOCASE ASC',
            limit: 12,
          )
        : const <Map<String, Object?>>[];

    final buffer = StringBuffer();
    var remaining = maxCharacters;
    var truncated = false;

    void addSection(String heading, Iterable<String> entries) {
      if (remaining <= 0) {
        truncated = true;
        return;
      }
      final sectionEntries = entries.where((entry) => entry.trim().isNotEmpty);
      final section = StringBuffer()
        ..writeln(heading)
        ..writeln();
      var hasEntry = false;
      for (final entry in sectionEntries) {
        hasEntry = true;
        section.writeln(entry);
        section.writeln();
      }
      if (!hasEntry) return;

      final value = section.toString();
      if (value.length <= remaining) {
        buffer.write(value);
        remaining -= value.length;
      } else {
        const marker = '\n[Bağlam sınırına ulaşıldı; sonraki bilgiler eklenmedi.]';
        final available = remaining > marker.length
            ? remaining - marker.length
            : remaining;
        final clipped = String.fromCharCodes(value.runes.take(available));
        buffer
          ..write(clipped)
          ..write(remaining > marker.length ? marker : '');

        remaining = 0;
        truncated = true;
      }
    }

    final projectTitle = project['title'] as String? ?? 'İsimsiz proje';
    final description = project['description'] as String? ?? '';
    addSection('PROJE', [
      'Başlık: $projectTitle',
      'Tür: ${projectType == 'fiction' ? 'Kurgu' : 'Kurgu dışı'}',
      if (description.trim().isNotEmpty) 'Açıklama: $description',
      'Kural: Yazarın mevcut metni açık onay olmadan değiştirilmemelidir.',
    ]);

    final chapterEntries = chapters.reversed.map((row) {
      final title = row['title'] as String? ?? 'Başlıksız bölüm';
      final body = row['body'] as String? ?? '';
      final excerpt = body.length > _chapterExcerptLimit
          ? '${body.substring(0, _chapterExcerptLimit)}…'
          : body;
      return 'Bölüm: $title\n$excerpt';
    });
    addSection('SON DÜZENLENEN BÖLÜMLER', chapterEntries);

    if (projectType == 'fiction') {
      addSection(
        'KARAKTERLER',
        characters.map((row) {
          return [
            'Ad: ${row['name'] ?? ''}',
            if ((row['role'] as String? ?? '').isNotEmpty)
              'Rol: ${row['role']}',
            if ((row['description'] as String? ?? '').isNotEmpty)
              'Açıklama: ${row['description']}',
            if ((row['traits'] as String? ?? '').isNotEmpty)
              'Özellikler: ${row['traits']}',
            if ((row['backstory'] as String? ?? '').isNotEmpty)
              'Geçmiş: ${row['backstory']}',
          ].join('\n');
        }),
      );
      addSection(
        'EVREN NOTLARI',
        worldNotes.map((row) {
          return '[${row['category']}] ${row['title']}\n${row['content']}';
        }),
      );
      addSection(
        'KARAKTER İLİŞKİLERİ',
        relationships.map((row) {
          final description = row['description'] as String? ?? '';
          return [
            '${row['from_name']} → ${row['to_name']}: ${row['relationship_type']}',
            if (description.isNotEmpty) description,
          ].join('\n');
        }),
      );
      addSection(
        'OLAY ZAMAN ÇİZELGESİ',
        timeline.map((row) {
          final date = row['story_date'] as String? ?? '';
          final description = row['description'] as String? ?? '';
          return [
            if (date.isNotEmpty) 'Zaman: $date',
            'Olay: ${row['title'] ?? ''}',
            if (description.isNotEmpty) description,
          ].join('\n');
        }),
      );
    } else {
      addSection(
        'KAYNAKLAR',
        sources.map((row) {
          return [
            'Başlık: ${row['title'] ?? ''}',
            if ((row['author'] as String? ?? '').isNotEmpty)
              'Yazar: ${row['author']}',
            if ((row['publisher'] as String? ?? '').isNotEmpty)
              'Yayıncı: ${row['publisher']}',
            if ((row['publication_year'] as int?) != null)
              'Yıl: ${row['publication_year']}',
            if ((row['url'] as String? ?? '').isNotEmpty)
              'URL: ${row['url']}',
            if ((row['notes'] as String? ?? '').isNotEmpty)
              'Not: ${row['notes']}',
          ].join('\n');
        }),
      );
    }

    return AiContext(
      projectId: projectId,
      projectTitle: projectTitle,
      projectType: projectType,
      contextText: buffer.toString().trim(),
      includedChapterCount: chapters.length,
      truncated: truncated,
    );
  }
}
