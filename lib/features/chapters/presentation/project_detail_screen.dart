import 'package:flutter/material.dart';

import '../../projects/domain/project.dart';
import '../data/chapter_repository.dart';
import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';

class ProjectDetailScreen extends StatefulWidget {
  const ProjectDetailScreen({super.key, required this.project});

  final Project project;

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  final _repository = ChapterRepository();
  late Future<List<Chapter>> _chaptersFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _chaptersFuture = _repository.getChapters(widget.project.id);
  }

  Future<void> _createChapter() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yeni bölüm'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Bölüm adı'),
          onSubmitted: (_) {
            if (controller.text.trim().isNotEmpty) {
              Navigator.pop(dialogContext, true);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _repository.createChapter(
          projectId: widget.project.id,
          title: controller.text,
        );
        if (!mounted) return;
        setState(_reload);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bölüm oluşturulamadı: $error')),
        );
      }
    }
    controller.dispose();
  }

  Future<void> _openChapter(Chapter chapter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChapterEditorScreen(chapter: chapter),
      ),
    );
    if (!mounted) return;
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createChapter,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni bölüm'),
      ),
      body: FutureBuilder<List<Chapter>>(
        future: _chaptersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Bölümler yüklenemedi.'),
                  TextButton(
                    onPressed: () => setState(_reload),
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            );
          }
          final chapters = snapshot.data ?? const <Chapter>[];
          if (chapters.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_rounded, size: 54, color: Color(0xFFC7A66A)),
                    const SizedBox(height: 14),
                    const Text('Bu projede henüz bölüm yok.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _createChapter,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('İlk bölümü oluştur'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              itemCount: chapters.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final chapter = chapters[index];
                final trimmed = chapter.body.trim();
                final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\\s+')).length;
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFF1E8D8),
                      child: Text('${index + 1}', style: const TextStyle(color: Color(0xFF8B6D3F))),
                    ),
                    title: Text(chapter.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('$words kelime'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openChapter(chapter),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
