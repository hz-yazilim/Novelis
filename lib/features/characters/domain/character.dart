class StoryCharacter {
  const StoryCharacter({
    required this.id,
    required this.projectId,
    required this.name,
    required this.role,
    required this.description,
    required this.traits,
    required this.backstory,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final String name;
  final String role;
  final String description;
  final String traits;
  final String backstory;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory StoryCharacter.fromMap(Map<String, Object?> map) =>
      StoryCharacter(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        name: map['name']! as String,
        role: map['role'] as String? ?? '',
        description: map['description'] as String? ?? '',
        traits: map['traits'] as String? ?? '',
        backstory: map['backstory'] as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}

class CharacterRelationship {
  const CharacterRelationship({
    required this.id,
    required this.projectId,
    required this.fromCharacterId,
    required this.toCharacterId,
    required this.relationshipType,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final String fromCharacterId;
  final String toCharacterId;
  final String relationshipType;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory CharacterRelationship.fromMap(Map<String, Object?> map) =>
      CharacterRelationship(
        id: map['id']! as String,
        projectId: map['project_id']! as String,
        fromCharacterId: map['from_character_id']! as String,
        toCharacterId: map['to_character_id']! as String,
        relationshipType: map['relationship_type']! as String,
        description: map['description'] as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
      );
}
