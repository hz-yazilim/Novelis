enum WorldNoteCategory {
  place,
  organization,
  rule,
  object,
  culture,
  other,
}

extension WorldNoteCategoryLabel on WorldNoteCategory {
  String get label {
    switch (this) {
      case WorldNoteCategory.place:
        return 'Mekân';
      case WorldNoteCategory.organization:
        return 'Kurum / grup';
      case WorldNoteCategory.rule:
        return 'Evren kuralı';
      case WorldNoteCategory.object:
        return 'Önemli nesne';
      case WorldNoteCategory.culture:
        return 'Kültür';
      case WorldNoteCategory.other:
        return 'Diğer';
    }
  }

  String get databaseValue => name;
}

class WorldNote {
  const WorldNote({
    required this.id,
    required this.projectId,
    required this.category,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final WorldNoteCategory category;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory WorldNote.fromMap(Map<String, Object?> map) => WorldNote(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        category: WorldNoteCategory.values.firstWhere(
          (value) => value.name == map['category'],
          orElse: () => WorldNoteCategory.other,
        ),
        title: map['title']! as String,
        content: map['content'] as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}
