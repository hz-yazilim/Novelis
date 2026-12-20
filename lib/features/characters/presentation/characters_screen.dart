// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../data/character_repository.dart';
import '../domain/character.dart';

class CharactersScreen extends StatefulWidget {
  const CharactersScreen({super.key, required this.projectId});

  final String projectId;

  @override
  State<CharactersScreen> createState() => _CharactersScreenState();
}

class _CharactersScreenState extends State<CharactersScreen> {
  final _repository = CharacterRepository();
  late Future<List<StoryCharacter>> _charactersFuture;
  late Future<List<CharacterRelationship>> _relationshipsFuture;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _charactersFuture = _repository.getCharacters(widget.projectId);
    _relationshipsFuture = _repository.getRelationships(widget.projectId);
  }

  Future<void> _showCharacterDialog({StoryCharacter? character}) async {
    final name = TextEditingController(text: character?.name ?? '');
    final role = TextEditingController(text: character?.role ?? '');
    final description =
        TextEditingController(text: character?.description ?? '');
    final traits = TextEditingController(text: character?.traits ?? '');
    final backstory = TextEditingController(text: character?.backstory ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(character == null ? 'Yeni karakter' : 'Karakteri düzenle'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Karakter adı *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: role,
                  decoration: const InputDecoration(
                    labelText: 'Hikâyedeki rolü',
                    hintText: 'Örn. ana karakter, mentor, antagonist',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Görünüş ve kimlik',
                    hintText: 'Yaş, görünüş, köken, meslek, ayırt edici detaylar…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: traits,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Kişilik, değerler ve kusurlar',
                    hintText: 'Güçlü yönler, zayıflıklar, korkular, alışkanlıklar…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: backstory,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Geçmiş, motivasyon ve karakter gelişimi',
                    hintText: 'Geçmiş olaylar, hedef, motivasyon, sırlar, iç çatışma ve dönüşüm…',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (saved == true) {
      try {
        await _repository.saveCharacter(
          characterId: character?.id,
          projectId: widget.projectId,
          name: name.text,
          role: role.text,
          description: description.text,
          traits: traits.text,
          backstory: backstory.text,
        );
        if (!mounted) return;
        setState(_reload);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Karakter kaydedilemedi: $error')),
        );
      }
    }

    name.dispose();
    role.dispose();
    description.dispose();
    traits.dispose();
    backstory.dispose();
  }

  Future<void> _deleteCharacter(StoryCharacter character) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Karakter silinsin mi?'),
        content: Text(
          '"${character.name}" ve bu karaktere bağlı ilişkiler silinecek. Bölüm metinlerindeki adı geçen yerler değiştirilmeyecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteCharacter(
        projectId: widget.projectId,
        characterId: character.id,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Karakter silinemedi: $error')),
      );
    }
  }

  Future<void> _showRelationshipDialog(
    List<StoryCharacter> characters, {
    CharacterRelationship? relationship,
  }) async {
    if (characters.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlişki eklemek için en az iki karakter oluştur.')),
      );
      return;
    }

    String fromId = relationship?.fromCharacterId ?? characters.first.id;
    String toId = relationship?.toCharacterId ?? characters[1].id;
    final type = TextEditingController(text: relationship?.relationshipType ?? '');
    final description = TextEditingController(text: relationship?.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(relationship == null ? 'Karakter ilişkisi ekle' : 'Karakter ilişkisini düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: fromId,
                  decoration: const InputDecoration(labelText: 'Birinci karakter'),
                  items: [
                    for (final character in characters)
                      DropdownMenuItem(
                        value: character.id,
                        child: Text(character.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() {
                      fromId = value;
                      if (toId == fromId) {
                        toId = characters.firstWhere((c) => c.id != fromId).id;
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: toId,
                  decoration: const InputDecoration(labelText: 'İkinci karakter'),
                  items: [
                    for (final character in characters.where((c) => c.id != fromId))
                      DropdownMenuItem(
                        value: character.id,
                        child: Text(character.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => toId = value);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: type,
                  decoration: const InputDecoration(
                    labelText: 'İlişki türü *',
                    hintText: 'Örn. kardeş, dost, rakip',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'İlişki hakkında not',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () {
                if (type.text.trim().isNotEmpty && fromId != toId) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await _repository.saveRelationship(
          relationshipId: relationship?.id,
          projectId: widget.projectId,
          fromCharacterId: fromId,
          toCharacterId: toId,
          relationshipType: type.text,
          description: description.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İlişki kaydedilemedi: $error')),
        );
      }
    }
    type.dispose();
    description.dispose();
  }

  Future<void> _deleteRelationship(CharacterRelationship relationship) async {
    try {
      await _repository.deleteRelationship(
        projectId: widget.projectId,
        relationshipId: relationship.id,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İlişki silinemedi: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Karakterler'),
        actions: [
          IconButton(
            tooltip: 'İlişki ekle',
            onPressed: () async {
              final characters = await _charactersFuture;
              if (!mounted) return;
              _showRelationshipDialog(characters);
            },
            icon: const Icon(Icons.hub_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCharacterDialog(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Karakter ekle'),
      ),
      body: FutureBuilder<List<StoryCharacter>>(
        future: _charactersFuture,
        builder: (context, characterSnapshot) {
          if (characterSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (characterSnapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(_reload),
                child: const Text('Karakterler yüklenemedi · Tekrar dene'),
              ),
            );
          }
          final characters =
              characterSnapshot.data ?? const <StoryCharacter>[];
          return FutureBuilder<List<CharacterRelationship>>(
            future: _relationshipsFuture,
            builder: (context, relationshipSnapshot) {
              if (relationshipSnapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final relationships =
                  relationshipSnapshot.data ?? const <CharacterRelationship>[];
              final names = {
                for (final character in characters) character.id: character.name,
              };
              if (characters.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text(
                      'Henüz karakter eklemedin. Hikâyendeki kişileri burada tanımlayabilir, aralarındaki bağları kaydedebilirsin.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  Text(
                    '${characters.length} karakter',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Karakter, rol veya özellik ara',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 12),
                  for (final character in characters.where((character) {
                    final query = _query.trim().toLowerCase();
                    if (query.isEmpty) return true;
                    return [character.name, character.role, character.description, character.traits, character.backstory]
                        .any((value) => value.toLowerCase().contains(query));
                  }))
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ExpansionTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFF1E8D8),
                          child: Icon(
                            Icons.person_outline_rounded,
                            color: Color(0xFF8B6D3F),
                          ),
                        ),
                        title: Text(
                          character.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          character.role.isEmpty ? 'Rol belirtilmedi' : character.role,
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        children: [
                          if (character.description.isNotEmpty)
                            _InfoBlock(title: 'Tanım', value: character.description),
                          if (character.traits.isNotEmpty)
                            _InfoBlock(title: 'Özellikler', value: character.traits),
                          if (character.backstory.isNotEmpty)
                            _InfoBlock(title: 'Geçmiş', value: character.backstory),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    _showCharacterDialog(character: character),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Düzenle'),
                              ),
                              TextButton.icon(
                                onPressed: () => _deleteCharacter(character),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Sil'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  if (!characters.any((character) {
                    final query = _query.trim().toLowerCase();
                    return query.isEmpty || [character.name, character.role, character.description, character.traits, character.backstory]
                        .any((value) => value.toLowerCase().contains(query));
                  }))
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text('Aramana uygun karakter bulunamadı.'),
                    ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Karakter ilişkileri',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showRelationshipDialog(characters),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Ekle'),
                      ),
                    ],
                  ),
                  if (relationships.isEmpty)
                    Text(
                      'Henüz ilişki tanımlanmadı.',
                      style: TextStyle(color: Colors.grey.shade700),
                    )
                  else
                    for (final relationship in relationships)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.compare_arrows_rounded),
                          title: Text(
                            '${names[relationship.fromCharacterId] ?? 'Silinmiş karakter'} · ${relationship.relationshipType} · ${names[relationship.toCharacterId] ?? 'Silinmiş karakter'}',
                          ),
                          subtitle: relationship.description.isEmpty
                              ? null
                              : Text(relationship.description),
                          trailing: Wrap(
                            spacing: 0,
                            children: [
                              IconButton(
                                tooltip: 'İlişkiyi düzenle',
                                onPressed: () => _showRelationshipDialog(
                                  characters,
                                  relationship: relationship,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'İlişkiyi sil',
                                onPressed: () => _deleteRelationship(relationship),
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  const _InfoBlock({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF8B6D3F),
              ),
            ),
            const SizedBox(height: 3),
            Text(value),
          ],
        ),
      ),
    );
  }
}
