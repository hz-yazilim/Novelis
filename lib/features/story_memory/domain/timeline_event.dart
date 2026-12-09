class TimelineEvent {
  const TimelineEvent({
    required this.id,
    required this.projectId,
    required this.title,
    required this.storyDate,
    required this.description,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final String title;
  final String storyDate;
  final String description;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory TimelineEvent.fromMap(Map<String, Object?> map) => TimelineEvent(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        title: map['title']! as String,
        storyDate: map['story_date'] as String? ?? '',
        description: map['description'] as String? ?? '',
        sortOrder: map['sort_order']! as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}
