// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../data/story_memory_repository.dart';
import '../domain/timeline_event.dart';
import '../domain/world_note.dart';

class StoryMemoryScreen extends StatelessWidget {
  const StoryMemoryScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kurgu hafızası'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.public_rounded), text: 'Evren'),
              Tab(icon: Icon(Icons.timeline_rounded), text: 'Zaman çizelgesi'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _WorldNotesTab(projectId: projectId),
            _TimelineTab(projectId: projectId),
          ],
        ),
      ),
    );
  }
}

class _WorldNotesTab extends StatefulWidget {
  const _WorldNotesTab({required this.projectId});

  final String projectId;

  @override
  State<_WorldNotesTab> createState() => _WorldNotesTabState();
}

class _WorldNotesTabState extends State<_WorldNotesTab> {
  final _repository = StoryMemoryRepository();
  late Future<List<WorldNote>> _future;
  String _query = '';
  WorldNoteCategory? _categoryFilter;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _repository.getWorldNotes(widget.projectId);
  }

  Future<void> _editNote({WorldNote? note}) async {
    final titleController = TextEditingController(text: note?.title ?? '');
    final contentController = TextEditingController(text: note?.content ?? '');
    var category = note?.category ?? WorldNoteCategory.place;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(note == null ? 'Evren notu ekle' : 'Evren notunu düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<WorldNoteCategory>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: WorldNoteCategory.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(value.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => category = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Başlık'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentController,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Açıklama ve kanon bilgileri',
                    hintText: 'Geçmiş, kurallar, sınırlar, istisnalar, görünüm ve hikâyedeki etkisi…',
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
                if (titleController.text.trim().isNotEmpty) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await _repository.saveWorldNote(
          id: note?.id,
          projectId: widget.projectId,
          category: category,
          title: titleController.text,
          content: contentController.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Evren notu kaydedilemedi: $error')),
          );
        }
      }
    }
    titleController.dispose();
    contentController.dispose();
  }

  Future<void> _deleteNote(WorldNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Evren notu silinsin mi?'),
        content: Text('"${note.title}" notu kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteWorldNote(
        projectId: widget.projectId,
        noteId: note.id,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Evren notu silinemedi: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editNote(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Not ekle'),
      ),
      body: FutureBuilder<List<WorldNote>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MemoryMessage(
              message: 'Evren notları yüklenemedi.',
              action: 'Tekrar dene',
              onPressed: () => setState(_reload),
            );
          }
          final notes = snapshot.data ?? const <WorldNote>[];
          if (notes.isEmpty) {
            return const _MemoryMessage(
              message:
                  'Henüz evren bilgisi yok. Mekânları, kuralları, kültürleri ve önemli nesneleri burada saklayabilirsin.',
            );
          }
          final query = _query.trim().toLowerCase();
          final filteredNotes = notes.where((note) {
            final matchesCategory =
                _categoryFilter == null || note.category == _categoryFilter;
            final matchesQuery = query.isEmpty ||
                note.title.toLowerCase().contains(query) ||
                note.content.toLowerCase().contains(query) ||
                note.category.label.toLowerCase().contains(query);
            return matchesCategory && matchesQuery;
          }).toList(growable: false);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Evren bilgisi ara',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              SizedBox(
                height: 54,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: const Text('Tümü'),
                        selected: _categoryFilter == null,
                        onSelected: (_) => setState(() => _categoryFilter = null),
                      ),
                    ),
                    for (final category in WorldNoteCategory.values)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(category.label),
                          selected: _categoryFilter == category,
                          onSelected: (_) => setState(() => _categoryFilter = category),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: filteredNotes.isEmpty
                    ? const Center(
                        child: Text('Bu filtreyle eşleşen evren bilgisi bulunamadı.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: filteredNotes.length,
                        itemBuilder: (context, index) {
                          final note = filteredNotes[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(
                                note.title,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text(
                                  note.category.label + ' · ' + note.content,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              onTap: () => _editNote(note: note),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') _editNote(note: note);
                                  if (value == 'delete') _deleteNote(note);
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Düzenle'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Sil'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TimelineTab extends StatefulWidget {
  const _TimelineTab({required this.projectId});

  final String projectId;

  @override
  State<_TimelineTab> createState() => _TimelineTabState();
}

class _TimelineTabState extends State<_TimelineTab> {
  final _repository = StoryMemoryRepository();
  late Future<List<TimelineEvent>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _repository.getTimelineEvents(widget.projectId);
  }

  Future<void> _editEvent({TimelineEvent? event}) async {
    final titleController = TextEditingController(text: event?.title ?? '');
    final dateController = TextEditingController(text: event?.storyDate ?? '');
    final descriptionController =
        TextEditingController(text: event?.description ?? '');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(event == null ? 'Olay ekle' : 'Olayı düzenle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Olay başlığı'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: dateController,
                decoration: const InputDecoration(
                  labelText: 'Hikâye zamanı',
                  hintText: 'Örn. 3. yıl, kışın 12. günü',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                minLines: 3,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'Olayın açıklaması',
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
              if (titleController.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _repository.saveTimelineEvent(
          id: event?.id,
          projectId: widget.projectId,
          title: titleController.text,
          storyDate: dateController.text,
          description: descriptionController.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Zaman çizelgesi kaydedilemedi: $error')),
          );
        }
      }
    }
    titleController.dispose();
    dateController.dispose();
    descriptionController.dispose();
  }

  Future<void> _deleteEvent(TimelineEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Olay silinsin mi?'),
        content: Text('"${event.title}" olayı kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteTimelineEvent(
        projectId: widget.projectId,
        eventId: event.id,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Olay silinemedi: $error')),
        );
      }
    }
  }

  Future<void> _reorder(
    List<TimelineEvent> events,
    int oldIndex,
    int newIndex,
  ) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = events.map((event) => event.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    try {
      await _repository.reorderTimelineEvents(widget.projectId, ids);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Olay sıralaması kaydedilemedi: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editEvent(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Olay ekle'),
      ),
      body: FutureBuilder<List<TimelineEvent>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MemoryMessage(
              message: 'Zaman çizelgesi yüklenemedi.',
              action: 'Tekrar dene',
              onPressed: () => setState(_reload),
            );
          }
          final events = snapshot.data ?? const <TimelineEvent>[];
          if (events.isEmpty) {
            return const _MemoryMessage(
              message:
                  'Henüz olay eklenmedi. Hikâyenin olaylarını sırayla kaydet ve sürükleyerek yeniden düzenle.',
            );
          }
          final query = _query.trim().toLowerCase();
          final visibleEvents = events.where((event) {
            return query.isEmpty ||
                event.title.toLowerCase().contains(query) ||
                event.storyDate.toLowerCase().contains(query) ||
                event.description.toLowerCase().contains(query);
          }).toList(growable: false);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Olay, tarih veya açıklama ara',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: visibleEvents.isEmpty
                    ? const Center(child: Text('Aramana uygun olay bulunamadı.'))
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: query.isEmpty,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                        itemCount: visibleEvents.length,
                        onReorder: (oldIndex, newIndex) {
                          if (query.isEmpty) {
                            _reorder(events, oldIndex, newIndex);
                          }
                        },
                        itemBuilder: (context, index) {
                          final event = visibleEvents[index];
                          return Card(
                            key: ValueKey(event.id),
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFF1E8D8),
                                child: Text(
                                  (index + 1).toString(),
                                  style: const TextStyle(
                                    color: Color(0xFF8B6D3F),
                                  ),
                                ),
                              ),
                              title: Text(
                                event.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text(
                                  [
                                    if (event.storyDate.trim().isNotEmpty)
                                      event.storyDate,
                                    if (event.description.trim().isNotEmpty)
                                      event.description,
                                  ].join(' · '),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              onTap: () => _editEvent(event: event),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') _editEvent(event: event);
                                  if (value == 'delete') _deleteEvent(event);
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Düzenle'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Sil'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MemoryMessage extends StatelessWidget {
  const _MemoryMessage({
    required this.message,
    this.action,
    this.onPressed,
  });

  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.auto_stories_rounded,
              size: 48,
              color: Color(0xFFC7A66A),
            ),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center),
            if (action != null && onPressed != null) ...[
              const SizedBox(height: 14),
              TextButton(onPressed: onPressed, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}
