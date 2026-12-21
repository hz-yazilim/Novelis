// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:docx_creator/docx_creator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:html/parser.dart' show parse;
import 'package:share_plus/share_plus.dart';
import 'package:xml/xml.dart';

import '../../characters/presentation/characters_screen.dart';
import '../../projects/domain/project.dart';
import '../../sources/presentation/sources_screen.dart';
import '../../story_memory/presentation/story_memory_screen.dart';
import '../data/chapter_repository.dart';
import '../data/pdf_import_service.dart';
import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';
import 'paged_reader_screen.dart';
import 'imported_pdf_screen.dart';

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

  int _countWords(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  }

  String _extractEpubText(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final containerFile = archive.findFile('META-INF/container.xml');
    if (containerFile == null) {
      throw const FormatException('EPUB içindekiler dosyası bulunamadı.');
    }
    final containerXml = XmlDocument.parse(
      utf8.decode(containerFile.content as List<int>, allowMalformed: false),
    );
    final rootfiles = containerXml.descendants
        .whereType<XmlElement>()
        .where((element) => element.name.local == 'rootfile');
    final packagePath = rootfiles.isEmpty
        ? null
        : rootfiles.first.getAttribute('full-path');
    if (packagePath == null || packagePath.isEmpty) {
      throw const FormatException('EPUB kitap paketi yolu okunamadı.');
    }
    final packageFile = archive.findFile(packagePath);
    if (packageFile == null) {
      throw const FormatException('EPUB kitap içeriği bulunamadı.');
    }
    final packageXml = XmlDocument.parse(
      utf8.decode(packageFile.content as List<int>, allowMalformed: false),
    );
    final manifest = <String, String>{};
    for (final item in packageXml.descendants.whereType<XmlElement>().where(
      (element) => element.name.local == 'item',
    )) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      final mediaType = item.getAttribute('media-type') ?? '';
      if (id != null &&
          href != null &&
          (mediaType.contains('xhtml') || href.toLowerCase().endsWith('.html'))) {
        manifest[id] = href;
      }
    }

    String resolvePath(String base, String relative) {
      final decoded = Uri.decodeComponent(relative.split('#').first.split('?').first);
      final segments = <String>[];
      for (final segment in ('$base$decoded').split('/')) {
        if (segment.isEmpty || segment == '.') continue;
        if (segment == '..') {
          if (segments.isNotEmpty) segments.removeLast();
        } else {
          segments.add(segment);
        }
      }
      return segments.join('/');
    }

    final packageDirectory = packagePath.contains('/')
        ? packagePath.substring(0, packagePath.lastIndexOf('/') + 1)
        : '';
    final spineIds = packageXml.descendants
        .whereType<XmlElement>()
        .where((element) => element.name.local == 'itemref')
        .map((item) => item.getAttribute('idref'))
        .whereType<String>();
    final parts = <String>[];
    for (final id in spineIds) {
      final href = manifest[id];
      if (href == null) continue;
      final contentFile = archive.findFile(resolvePath(packageDirectory, href));
      if (contentFile == null) continue;
      final html = utf8.decode(
        contentFile.content as List<int>,
        allowMalformed: true,
      );
      final normalizedHtml = html
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(
            RegExp(
              r'</(p|div|h[1-6]|li|blockquote|section|article)\s*>',
              caseSensitive: false,
            ),
            '\n\n',
          );
      final parsed = parse(normalizedHtml);
      final title = (parsed.querySelector('title')?.text ??
              parsed.querySelector('h1')?.text ??
              parsed.querySelector('h2')?.text ??
              '')
          .trim();
      final text = (parsed.body?.text ?? '').trim();
      if (title.isNotEmpty) parts.add(title);
      if (text.isNotEmpty && text != title) parts.add(text);
    }
    if (parts.isEmpty) {
      throw const FormatException('EPUB içinde aktarılabilir bölüm metni bulunamadı.');
    }
    return parts.join('\n\n');
  }

  String _extractDocxText(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final documentFile = archive.findFile('word/document.xml');
    if (documentFile == null) {
      throw const FormatException('DOCX belgesinde ana metin bulunamadı.');
    }
    final xml = XmlDocument.parse(
      utf8.decode(documentFile.content as List<int>, allowMalformed: false),
    );
    final paragraphs = <String>[];

    void collectParagraphText(XmlNode node, StringBuffer output) {
      for (final child in node.children) {
        if (child is XmlElement &&
            child.name.local == 't' &&
            child.name.prefix == 'w') {
          output.write(child.innerText);
        } else if (child is XmlElement &&
            (child.name.local == 'tab' || child.name.local == 'br') &&
            child.name.prefix == 'w') {
          output.write(child.name.local == 'tab' ? '\t' : '\n');
        } else {
          collectParagraphText(child, output);
        }
      }
    }

    void visit(XmlElement element) {
      if (element.name.local == 'p' && element.name.prefix == 'w') {
        final paragraph = StringBuffer();
        collectParagraphText(element, paragraph);
        if (paragraph.toString().trim().isNotEmpty) {
          paragraphs.add(paragraph.toString());
        }
        return;
      }
      for (final child in element.childElements) {
        visit(child);
      }
    }

    visit(xml.rootElement);
    return paragraphs.join('\n\n');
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

  Future<void> _importTextFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md', 'epub', 'docx', 'pdf'],
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final extension = file.name.split('.').last.toLowerCase();
      final bytes = file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      ImportedPdfAsset? pdfAsset;
      late final String body;
      switch (extension) {
        case 'epub':
          if (bytes == null || bytes.isEmpty) {
            throw const FormatException('EPUB dosyasının içeriği okunamadı.');
          }
          body = _extractEpubText(bytes);
          break;
        case 'txt':
        case 'md':
          if (bytes == null || bytes.isEmpty) {
            throw const FormatException('Metin dosyasının içeriği okunamadı.');
          }
          body = utf8.decode(bytes, allowMalformed: false);
          break;
        case 'docx':
          if (bytes == null || bytes.isEmpty) {
            throw const FormatException('Word dosyasının içeriği okunamadı.');
          }
          body = _extractDocxText(bytes);
          break;
        case 'pdf':
          pdfAsset = await PdfImportService().importFile(file);
          body = pdfAsset.text;
          break;
        default:
          throw const FormatException(
            'Bu dosya biçimi desteklenmiyor. TXT, MD, EPUB, DOCX ve PDF içe aktarılabilir.',
          );
      }

      final normalizedBody =
          body.startsWith('\uFEFF') ? body.substring(1) : body;
      if (normalizedBody.trim().isEmpty) {
        throw const FormatException(
          'Belgede aktarılabilir metin bulunamadı.',
        );
      }

      final rawName = file.name.replaceFirst(
        RegExp(r'\.(txt|md|epub|docx|pdf)$', caseSensitive: false),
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
                'Mevcut bölümlerin silinmez; belge yeni bir bölüm olarak eklenir. PDF ve Word belgelerinden metin çıkarılır; taranmış PDF için OCR gerekir.',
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
        if (!mounted) {
          titleController.dispose();
          return;
        }
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belge düzenlenebilir bölüm olarak içe aktarıldı.')),
        );
        final importedPdf = pdfAsset;
        if (extension == 'pdf' && importedPdf != null) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ImportedPdfScreen(
                filePath: importedPdf.path,
                chapter: chapter,
              ),
            ),
          );
        } else {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChapterEditorScreen(chapter: chapter),
            ),
          );
        }
        if (mounted) setState(_reload);
      }
      titleController.dispose();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message.toString())),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Belge içe aktarılamadı: $error')),
      );
    }
  }

  Future<List<Chapter>> _loadExportableChapters() async {
    final chapters = await _repository.getChapters(widget.project.id);
    if (chapters.isEmpty) {
      throw StateError('Dışa aktarılacak bölüm bulunmuyor.');
    }
    return chapters;
  }

  Future<void> _shareBytes({
    required List<int> bytes,
    required String extension,
    required String mimeType,
    required String title,
  }) async {
    final fileName = '${_safeFileName(widget.project.title)}.$extension';
    final file = XFile.fromData(
      Uint8List.fromList(bytes),
      mimeType: mimeType,
      name: fileName,
    );
    await Share.shareXFiles(
      [file],
      subject: widget.project.title,
      text: title,
    );
  }

  Future<void> _exportBook({required bool markdown}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _loadExportableChapters();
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
        buffer.writeln(
          List<String>.filled(widget.project.title.length, '=').join(),
        );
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
      await _shareBytes(
        bytes: utf8.encode(buffer.toString()),
        extension: extension,
        mimeType: markdown ? 'text/markdown' : 'text/plain',
        title: 'Novelis kitabını dışa aktar',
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

  Future<void> _exportBookAsDocx() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _loadExportableChapters();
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
      final bytes = await DocxExporter().exportToBytes(document);
      await _shareBytes(
        bytes: bytes,
        extension: 'docx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        title: 'Novelis kitabını Word aktar',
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

  Future<void> _exportBookAsPdf() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _loadExportableChapters();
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
      final bytes = await PdfExporter().exportToBytes(document);
      await _shareBytes(
        bytes: bytes,
        extension: 'pdf',
        mimeType: 'application/pdf',
        title: 'Novelis kitabını PDF aktar',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF dışa aktarılamadı: $error')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportBookAsEpub() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final chapters = await _loadExportableChapters();
      final archive = Archive();

      void addTextFile(String path, String value) {
        final bytes = utf8.encode(value);
        archive.addFile(ArchiveFile(path, bytes.length, bytes));
      }

      final mimeBytes = utf8.encode('application/epub+zip');
      archive.addFile(ArchiveFile('mimetype', mimeBytes.length, mimeBytes));
      addTextFile(
        'META-INF/container.xml',
        '''<?xml version="1.0" encoding="UTF-8"?>
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container" version="1.0">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
      );

      final manifestItems = <String>[
        '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>',
      ];
      final spineItems = <String>[];
      final navigationItems = <String>[];

      for (var index = 0; index < chapters.length; index++) {
        final chapter = chapters[index];
        final chapterId = 'chapter-${index + 1}';
        final chapterFile = 'chapter-${index + 1}.xhtml';
        manifestItems.add(
          '<item id="$chapterId" href="$chapterFile" media-type="application/xhtml+xml"/>',
        );
        spineItems.add('<itemref idref="$chapterId"/>');
        navigationItems.add(
          '<li><a href="$chapterFile">${_escapeHtml(chapter.title)}</a></li>',
        );

        addTextFile(
          'OEBPS/$chapterFile',
          '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="tr">
  <head><title>${_escapeHtml(chapter.title)}</title></head>
  <body>
    <section epub:type="chapter">
      <h1>${_escapeHtml(chapter.title)}</h1>
      ${_chapterBodyAsHtml(chapter.body)}
    </section>
  </body>
</html>''',
        );
      }

      addTextFile(
        'OEBPS/nav.xhtml',
        '''<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="tr">
  <head><title>İçindekiler</title></head>
  <body>
    <nav epub:type="toc" id="toc">
      <h1>İçindekiler</h1>
      <ol>${navigationItems.join()}</ol>
    </nav>
  </body>
</html>''',
      );

      final modified = DateTime.now().toUtc().toIso8601String();
      addTextFile(
        'OEBPS/content.opf',
        '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="pub-id" xml:lang="tr">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="pub-id">urn:novelis:${widget.project.id}</dc:identifier>
    <dc:title>${_escapeHtml(widget.project.title)}</dc:title>
    <dc:language>tr</dc:language>
    <dc:creator>Novelis</dc:creator>
    <meta property="dcterms:modified">${modified}</meta>
  </metadata>
  <manifest>${manifestItems.join()}</manifest>
  <spine>${spineItems.join()}</spine>
</package>''',
      );

      final encoded = ZipEncoder().encode(archive, level: 0);
      await _shareBytes(
        bytes: encoded,
        extension: 'epub',
        mimeType: 'application/epub+zip',
        title: 'Novelis kitabını EPUB aktar',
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
        if (!mounted) {
          controller.dispose();
          return;
        }
        setState(_reload);
      } catch (error) {
        if (!mounted) {
          controller.dispose();
          return;
        }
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

  Future<void> _openPagedReader() async {
    final chapters = await _repository.getChapters(widget.project.id);
    if (!mounted) return;
    if (chapters.isEmpty || chapters.every((chapter) => chapter.body.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Okumak için önce kitaba metin eklemelisin.')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PagedReaderScreen(
          projectId: widget.project.id,
          bookTitle: widget.project.title,
        ),
      ),
    );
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
            tooltip: 'Sayfa sayfa oku',
            onPressed: _openPagedReader,
            icon: const Icon(Icons.menu_book_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Kitap ve belge işlemleri',
            onSelected: (value) {
              if (value == 'import') _importTextFile();
              if (value == 'txt') _exportBook(markdown: false);
              if (value == 'md') _exportBook(markdown: true);
              if (value == 'docx') _exportBookAsDocx();
              if (value == 'pdf') _exportBookAsPdf();
              if (value == 'epub') _exportBookAsEpub();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.file_open_outlined),
                  title: Text('TXT / MD / EPUB / DOCX / PDF içe aktar'),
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
          if (widget.project.type == ProjectType.fiction)
            IconButton(
              tooltip: 'Kurgu hafızası',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StoryMemoryScreen(projectId: widget.project.id),
                ),
              ),
              icon: const Icon(Icons.public_outlined),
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
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _importTextFile,
                      icon: const Icon(Icons.file_open_rounded),
                      label: const Text('PDF / Word / EPUB / TXT içe aktar'),
                    ),
                    const SizedBox(height: 10),
                    if (widget.project.type == ProjectType.fiction) ...[
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CharactersScreen(projectId: widget.project.id),
                        )),
                        icon: const Icon(Icons.people_alt_outlined),
                        label: const Text('Karakterleri yönet'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => StoryMemoryScreen(projectId: widget.project.id),
                        )),
                        icon: const Icon(Icons.public_outlined),
                        label: const Text('Dünya ve kurgu hafızası'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _importTextFile,
                    icon: const Icon(Icons.file_open_rounded),
                    label: const Text('Dosyadan içe aktar (PDF / Word / EPUB / TXT)'),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openPagedReader,
                    icon: const Icon(Icons.menu_book_rounded, size: 23),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Kitabı oku',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Sayfa sayfa okuma görünümünü aç',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.project.type == ProjectType.fiction)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => CharactersScreen(projectId: widget.project.id),
                          )),
                          icon: const Icon(Icons.people_alt_outlined),
                          label: const Text('Karakterler'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => StoryMemoryScreen(projectId: widget.project.id),
                          )),
                          icon: const Icon(Icons.public_outlined),
                          label: const Text('Dünya / Kurgu'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (widget.project.type == ProjectType.nonfiction)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SourcesScreen(projectId: widget.project.id),
                      )),
                      icon: const Icon(Icons.library_books_outlined),
                      label: const Text('Kaynakça ve referanslar'),
                    ),
                  ),
                ),
              Expanded(
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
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
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
