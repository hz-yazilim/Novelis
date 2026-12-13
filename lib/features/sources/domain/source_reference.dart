enum SourceType { book, article, website, report, other }

class SourceReference {
  const SourceReference({
    required this.id,
    required this.projectId,
    required this.type,
    required this.title,
    required this.author,
    required this.publisher,
    required this.publicationYear,
    required this.url,
    required this.accessedAt,
    required this.notes,
    this.attachmentPath = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final SourceType type;
  final String title;
  final String author;
  final String publisher;
  final int? publicationYear;
  final String url;
  final String accessedAt;
  final String notes;
  final String attachmentPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get citationText {
    final parts = <String>[];
    if (author.isNotEmpty) parts.add(author);
    if (publicationYear != null) {
      parts.add('($publicationYear).');
    }
    parts.add('$title.');
    if (publisher.isNotEmpty) parts.add('$publisher.');
    if (url.isNotEmpty) parts.add(url);
    return parts.join(' ');
  }

  factory SourceReference.fromMap(Map<String, Object?> map) =>
      SourceReference(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        type: SourceType.values.firstWhere(
          (type) => type.name == map['source_type'],
          orElse: () => SourceType.other,
        ),
        title: map['title']! as String,
        author: map['author'] as String? ?? '',
        publisher: map['publisher'] as String? ?? '',
        publicationYear: map['publication_year'] as int?,
        url: map['url'] as String? ?? '',
        accessedAt: map['accessed_at'] as String? ?? '',
        notes: map['notes'] as String? ?? '',
        attachmentPath: map['attachment_path'] as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}
