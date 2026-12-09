import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../projects/domain/project.dart';
import '../data/chapter_repository.dart';
import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';
import '../../characters/presentation/characters_screen.dart';
import '../../sources/presentation/sources_screen.dart';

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


  Future<void> _importTextFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md'],
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      const maxBytes = 8 * 1024 * 1024;
      if (file.size > maxBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dosya en fazla 8 MB olabilir.')),
        );
        return;
      }
      final bytes = file.bytes;
      if (bytes == null) {
        throw const FormatException('Dosya içeriği okunamadı.');
      }

      var body = utf8.decode(bytes, allowMalformed: false);
      if (body.startsWith('\uFEFF')) body = body.substring(1);
      if (body.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Boş bir belge içe aktarılamaz.')),
        );
        return;
      }

      final rawName = file.name.replaceFirst(RegExp(r'\.(txt|md)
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

  Future<void> _renameChapter(Chapter chapter) async {
    final controller = TextEditingController(text: chapter.title);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bölüm adını düzenle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Bölüm adı'),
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
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _repository.updateChapterTitle(
          chapterId: chapter.id,
          title: controller.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Bölüm adı değiştirilemedi: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  Future<void> _deleteChapter(Chapter chapter) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bölüm silinsin mi?'),
        content: Text(
          '"${chapter.title}" ve bu bölüme ait sürüm geçmişi kalıcı olarak silinecek.',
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
      await _repository.deleteChapter(chapter.id);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bölüm silinemedi: $error')),
        );
      }
    }
  }

  Future<void> _reorderChapters(
    List<Chapter> chapters,
    int oldIndex,
    int newIndex,
  ) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = chapters.map((chapter) => chapter.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    try {
      await _repository.reorderChapters(widget.project.id, ids);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bölüm sıralaması kaydedilemedi: $error')),
        );
      }
    }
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
      appBar: AppBar(
        title: Text(widget.project.title),
        actions: [
          IconButton(
            tooltip: 'TXT / Markdown içe aktar',
            onPressed: _importTextFile,
            icon: const Icon(Icons.file_open_outlined),
          ),
          if (widget.project.type == ProjectType.fiction)
            IconButton(
              tooltip: 'Karakterler',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CharactersScreen(projectId: widget.project.id),
                ),
              ),
              icon: const Icon(Icons.people_alt_outlined),
            ),
          if (widget.project.type == ProjectType.nonfiction)
            IconButton(
              tooltip: 'Kaynakça',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SourcesScreen(projectId: widget.project.id),
                ),
              ),
              icon: const Icon(Icons.library_books_outlined),
            ),
        ],
      ),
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
          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
            itemCount: chapters.length,
            onReorder: (oldIndex, newIndex) =>
                _reorderChapters(chapters, oldIndex, newIndex),
            itemBuilder: (context, index) {
              final chapter = chapters[index];
              final trimmed = chapter.body.trim();
              final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text('${index + 1}', style: const TextStyle(color: Color(0xFF8B6D3F))),
                  ),
                  title: Text(chapter.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Adını düzenle')),
                      PopupMenuItem(value: 'delete', child: Text('Bölümü sil')),
                    ],
                  ),
                  onTap: () => _openChapter(chapter),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
, caseSensitive: false), '');
      final titleController = TextEditingController(text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Belgeyi içe aktar'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Bölüm adı'),
              ),
              const SizedBox(height: 12),
              Text(
                '${body.length} karakter · ${body.trim().split(RegExp(r'\\s+')).length} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text('Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.'),
            ],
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
              child: const Text('İçe aktar'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        final chapter = await _repository.createChapterWithBody(
          projectId: widget.project.id,
          title: titleController.text,
          body: body,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"'${chapter.title}'" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dosya UTF-8 metin biçiminde değil veya bozuk.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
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

  Future<void> _renameChapter(Chapter chapter) async {
    final controller = TextEditingController(text: chapter.title);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bölüm adını düzenle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Bölüm adı'),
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
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _repository.updateChapterTitle(
          chapterId: chapter.id,
          title: controller.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Bölüm adı değiştirilemedi: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  Future<void> _deleteChapter(Chapter chapter) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bölüm silinsin mi?'),
        content: Text(
          '"${chapter.title}" ve bu bölüme ait sürüm geçmişi kalıcı olarak silinecek.',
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
      await _repository.deleteChapter(chapter.id);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bölüm silinemedi: $error')),
        );
      }
    }
  }

  Future<void> _reorderChapters(
    List<Chapter> chapters,
    int oldIndex,
    int newIndex,
  ) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = chapters.map((chapter) => chapter.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    try {
      await _repository.reorderChapters(widget.project.id, ids);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bölüm sıralaması kaydedilemedi: $error')),
        );
      }
    }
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
      appBar: AppBar(
        title: Text(widget.project.title),
        actions: [
          if (widget.project.type == ProjectType.fiction)
            IconButton(
              tooltip: 'Karakterler',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CharactersScreen(projectId: widget.project.id),
                ),
              ),
              icon: const Icon(Icons.people_alt_outlined),
            ),
          if (widget.project.type == ProjectType.nonfiction)
            IconButton(
              tooltip: 'Kaynakça',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SourcesScreen(projectId: widget.project.id),
                ),
              ),
              icon: const Icon(Icons.library_books_outlined),
            ),
        ],
      ),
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
          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
            itemCount: chapters.length,
            onReorder: (oldIndex, newIndex) =>
                _reorderChapters(chapters, oldIndex, newIndex),
            itemBuilder: (context, index) {
              final chapter = chapters[index];
              final trimmed = chapter.body.trim();
              final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text('${index + 1}', style: const TextStyle(color: Color(0xFF8B6D3F))),
                  ),
                  title: Text(chapter.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Adını düzenle')),
                      PopupMenuItem(value: 'delete', child: Text('Bölümü sil')),
                    ],
                  ),
                  onTap: () => _openChapter(chapter),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
