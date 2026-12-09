class Chapter {
  const Chapter({
    required this.id,
    required this.projectId,
    required this.title,
    required this.body,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final String title;
  final String body;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Chapter.fromMap(Map<String, Object?> map) => Chapter(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        title: map['title']! as String,
        body: map['body'] as String? ?? '',
        sortOrder: map['sort_order']! as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}
