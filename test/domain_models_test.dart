import 'package:flutter_test/flutter_test.dart';
import 'package:novelis/features/chapters/domain/chapter.dart';
import 'package:novelis/features/characters/domain/character.dart';
import 'package:novelis/features/projects/domain/project.dart';
import 'package:novelis/features/story_memory/domain/timeline_event.dart';
import 'package:novelis/features/story_memory/domain/world_note.dart';

void main() {
  group('Local manuscript domain models', () {
    test('project maps fiction and nonfiction types safely', () {
      final fiction = Project.fromMap({
        'id': 'p1',
        'title': 'Roman',
        'description': '',
        'project_type': 'fiction',
        'created_at': 1000,
        'updated_at': 2000,
      });
      final nonfiction = Project.fromMap({
        'id': 'p2',
        'title': 'Deneme',
        'description': '',
        'project_type': 'nonfiction',
        'created_at': 1000,
        'updated_at': 2000,
      });

      expect(fiction.type, ProjectType.fiction);
      expect(nonfiction.type, ProjectType.nonfiction);
    });

    test('chapter preserves editable body and order', () {
      final chapter = Chapter.fromMap({
        'id': 'c1',
        'project_id': 'p1',
        'title': 'Birinci bölüm',
        'body': 'Düzenlenebilir roman metni.',
        'sort_order': 3,
        'created_at': 1000,
        'updated_at': 2000,
      });

      expect(chapter.body, 'Düzenlenebilir roman metni.');
      expect(chapter.sortOrder, 3);
    });

    test('character accepts older rows with optional fields missing', () {
      final character = StoryCharacter.fromMap({
        'id': 'ch1',
        'project_id': 'p1',
        'name': 'Ada',
        'created_at': 1000,
        'updated_at': 2000,
      });

      expect(character.name, 'Ada');
      expect(character.role, isEmpty);
      expect(character.traits, isEmpty);
      expect(character.backstory, isEmpty);
    });

    test('unknown world categories fall back to other', () {
      final note = WorldNote.fromMap({
        'id': 'w1',
        'project_id': 'p1',
        'category': 'future_category',
        'title': 'Kanon notu',
        'content': 'Dünya kuralı.',
        'created_at': 1000,
        'updated_at': 2000,
      });

      expect(note.category, WorldNoteCategory.other);
    });

    test('timeline event keeps manually written story dates', () {
      final event = TimelineEvent.fromMap({
        'id': 't1',
        'project_id': 'p1',
        'title': 'Kırılma noktası',
        'story_date': 'Üçüncü çağın sonbaharı',
        'description': 'Krallık ikiye ayrılır.',
        'sort_order': 1,
        'created_at': 1000,
        'updated_at': 2000,
      });

      expect(event.storyDate, 'Üçüncü çağın sonbaharı');
      expect(event.description, 'Krallık ikiye ayrılır.');
    });
  });
}
