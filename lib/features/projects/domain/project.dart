enum ProjectType { fiction, nonfiction }

class Project {
  const Project({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final ProjectType type;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Project.fromMap(Map<String, Object?> map) {
    return Project(
      id: map['id']! as String,
      title: map['title']! as String,
      description: map['description'] as String? ?? '',
      type: map['project_type'] == 'nonfiction'
          ? ProjectType.nonfiction
          : ProjectType.fiction,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
    );
  }
}
