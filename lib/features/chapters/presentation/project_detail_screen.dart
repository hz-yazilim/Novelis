import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:docx_creator/docx_creator.dart';
import 'package:epub_builder/epub_builder.dart' as epub_builder;
import 'package:epubx/epubx.dart' as epubx;
import 'package:html/parser.dart' show parse;
import 'package:share_plus/share_plus.dart';

import '../../characters/presentation/characters_screen.dart';
import '../../projects/domain/project.dart';
import '../../sources/presentation/sources_screen.dart';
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
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _chaptersFuture = _repository.getChapters(widget.project.id);
  }

  String _safeFileName(String value) {
    final normalized = value
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return normalized.isEmpty ? 'novelis-kitap' : normalized;
  }

  Future<void> _importTextFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md', 'docx', 'pdf', 'epub'],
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
      if (bytes == null || bytes.isEmpty) {
        throw const FormatException('Dosya içeriği okunamadı.');
      }

      final extension = file.name.split('.').last.toLowerCase();
      late final String body;
      switch (extension) {
        case 'pdf':
          body = (await PdfReader.loadFromBytes(bytes)).text;
          break;
        case 'epub':
          final book = await epubx.EpubReader.readBook(bytes);
          body = _extractEpubChapters(book.Chapters);
          break;
        case 'docx':
          final document = await DocxReader.loadFromBytes(bytes);
          body = document.elements
              .whereType<DocxParagraph>()
              .map(
                (paragraph) => paragraph.children
                    .whereType<DocxText>()
                    .map((run) => run.content)
                    .join(),
              )
              .where((paragraph) => paragraph.trim().isNotEmpty)
              .join('\n\n');
          break;
        case 'txt':
        case 'md':
          body = utf8.decode(bytes, allowMalformed: false);
          break;
        default:
          throw const FormatException('Bu dosya biçimi desteklenmiyor.');
      }

      final normalizedBody =
          body.startsWith('\uFEFF') ? body.substring(1) : body;
      if (normalizedBody.trim().isEmpty) {
        throw const FormatException(
          'Belgede aktarılabilir metin bulunamadı. Taranmış PDF dosyaları OCR gerektirir.',
        );
      }

      final rawName = file.name.replaceFirst(
        RegExp(r'\.(txt|md|docx|pdf|epub),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  String _extractEpubChapters(List<epubx.EpubChapter> chapters) {
    final parts = <String>[];
    for (final chapter in chapters) {
      final title = chapter.Title ?? '';
      final htmlBody = chapter.HtmlContent ?? '';
      final textBody = parse(htmlBody).body?.text ?? '';
      if (title.trim().isNotEmpty) parts.add(title.trim());
      if (textBody.trim().isNotEmpty) parts.add(textBody.trim());
      final nested = _extractEpubChapters(chapter.SubChapters);
      if (nested.isNotEmpty) parts.add(nested);
    }
    return parts.join('\n\n');
  }

  String _escapeHtml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  String _chapterBodyAsHtml(String value) {
    final normalized = value.replaceAll('\r\n', '\n');
    return normalized
        .split(RegExp(r'\n\s*\n'))
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .map(
          (paragraph) =>
              '<p>${_escapeHtml(paragraph.trim()).replaceAll('\n', '<br/>')}</p>',
        )
        .join('\n');
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsEpub() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final book = epub_builder.EpubBook.create(
        title: widget.project.title,
        authors: const ['Novelis'],
      );
      for (final chapter in chapters) {
        book.add(
          epub_builder.EpubChapter.fromBodyHtml(
            chapter.title,
            _chapterBodyAsHtml(chapter.body),
          ),
        );
      }
      final encoded = epub_builder.EpubWriter(book).encode();
      if (encoded == null || encoded.isEmpty) {
        throw StateError('EPUB dosyası oluşturulamadı.');
      }
      final fileName = '${_safeFileName(widget.project.title)}.epub';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(encoded),
              mimeType: 'application/epub+zip',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını EPUB aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('EPUB dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);
              if (value == 'docx') _exportBookAsOffice(pdf: false);
              if (value == 'pdf') _exportBookAsOffice(pdf: true);
              if (value == 'epub') _exportBookAsEpub();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / MD / DOCX / PDF / EPUB içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'epub',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.menu_book_outlined),
                  title: Text('Kitabın tamamını EPUB aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"\\${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"\\${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);
              if (value == 'docx') _exportBookAsOffice(pdf: false);
              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"\\${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
, caseSensitive: false),
        '',
      );
      final titleController = TextEditingController(
        text: rawName.trim().isEmpty ? 'İçe aktarılan bölüm' : rawName,
      );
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
                '${normalizedBody.length} karakter · ${_countWords(normalizedBody)} kelime',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir.',
              ),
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
          body: normalizedBody,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"\\${chapter.title}" yeni bölüm olarak eklendi.')),
        );
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final buffer = StringBuffer();
      if (markdown) {
        buffer.writeln('# ${widget.project.title}');
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln('## ${chapter.title}');
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln('---');
            buffer.writeln();
          }
        }
      } else {
        buffer.writeln(widget.project.title);
        buffer.writeln(List<String>.filled(widget.project.title.length, '=').join());
        buffer.writeln();
        for (var index = 0; index < chapters.length; index++) {
          final chapter = chapters[index];
          buffer.writeln(chapter.title);
          buffer.writeln(List<String>.filled(chapter.title.length, '-').join());
          buffer.writeln();
          buffer.writeln(chapter.body.trimRight());
          if (index != chapters.length - 1) {
            buffer.writeln();
            buffer.writeln();
          }
        }
      }

      final extension = markdown ? 'md' : 'txt';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(buffer.toString())),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: 'Novelis kitabını dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kitap dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsOffice({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _repository.getChapters(widget.project.id);
      if (!mounted) return;
      if (chapters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dışa aktarılacak bölüm bulunmuyor.')),
        );
        return;
      }

      final builder = docx()..h1(widget.project.title);
      for (final chapter in chapters) {
        builder.h2(chapter.title);
        final paragraphs = chapter.body
            .replaceAll('\r\n', '\n')
            .split(RegExp(r'\n\s*\n'));
        for (final paragraph in paragraphs) {
          if (paragraph.trim().isNotEmpty) builder.p(paragraph.trim());
        }
      }
      final document = builder.build();
      final bytes = pdf
          ? await PdfExporter().exportToBytes(document)
          : await DocxExporter().exportToBytes(document);
      final extension = pdf ? 'pdf' : 'docx';
      final fileName = '${_safeFileName(widget.project.title)}.$extension';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: pdf
                  ? 'application/pdf'
                  : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.project.title,
          title: pdf ? 'Novelis kitabını PDF aktar' : 'Novelis kitabını Word aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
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
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);\n              if (value == 'docx') _exportBookAsOffice(pdf: false);\n              if (value == 'pdf') _exportBookAsOffice(pdf: true);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / Markdown içe aktar'),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'txt',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.description_outlined),
                  title: Text('Kitabın tamamını TXT aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'md',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.code_rounded),
                  title: Text('Kitabın tamamını Markdown aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'docx',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined),
                  title: Text('Kitabın tamamını Word (DOCX) aktar'),
                ),
              ),
              PopupMenuItem(
                value: 'pdf',
                enabled: !_isExporting,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Kitabın tamamını PDF aktar'),
                ),
              ),
            ],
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
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 54,
                      color: Color(0xFFC7A66A),
                    ),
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
              final words = _countWords(chapter.body);
              return Card(
                key: ValueKey(chapter.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF1E8D8),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Color(0xFF8B6D3F)),
                    ),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$words kelime'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Bölüm işlemleri',
                    onSelected: (value) {
                      if (value == 'rename') _renameChapter(chapter);
                      if (value == 'delete') _deleteChapter(chapter);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Adını düzenle'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Bölümü sil'),
                      ),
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
