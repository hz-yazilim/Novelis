import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/source_repository.dart';
import '../domain/source_reference.dart';

class SourcesScreen extends StatefulWidget {
  const SourcesScreen({super.key, required this.projectId});

  final String projectId;

  @override
  State<SourcesScreen> createState() => _SourcesScreenState();
}

class _SourcesScreenState extends State<SourcesScreen> {
  final _repository = SourceRepository();
  late Future<List<SourceReference>> _sourcesFuture;
  bool _isImportingPdf = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _sourcesFuture = _repository.getSources(widget.projectId);
  }

  String _typeLabel(SourceType type) => switch (type) {
        SourceType.book => 'Kitap',
        SourceType.article => 'Makale',
        SourceType.website => 'Web sitesi',
        SourceType.report => 'Rapor',
        SourceType.other => 'Diğer',
      };

  Future<String?> _pickAndStorePdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final picked = result.files.single;
    if (picked.size > 50 * 1024 * 1024) {
      throw StateError('PDF dosyası 50 MB sınırını aşıyor.');
    }
    final bytes = picked.bytes ??
        (picked.path == null ? null : await File(picked.path!).readAsBytes());
    if (bytes == null ||
        bytes.length < 5 ||
        String.fromCharCodes(bytes.sublist(0, 5)) != '%PDF-') {
      throw FormatException('Seçilen dosya geçerli bir PDF değil.');
    }
    final directory = await getApplicationDocumentsDirectory();
    final attachments = Directory(p.join(directory.path, 'source_pdfs'));
    await attachments.create(recursive: true);
    final safeName = p
        .basename(picked.name)
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final destination = File(
      p.join(
        attachments.path,
        '${DateTime.now().microsecondsSinceEpoch}_$safeName',
      ),
    );
    await destination.writeAsBytes(bytes, flush: true);
    return destination.path;
  }

  Future<void> _importPdf() async {
    if (_isImportingPdf) return;
    setState(() => _isImportingPdf = true);
    String? selectedPath;
    try {
      final path = await _pickAndStorePdf();
      selectedPath = path;
      if (path == null || !mounted) {
        if (path != null) {
          final abandoned = File(path);
          if (await abandoned.exists()) await abandoned.delete();
        }
        return;
      }
      final file = File(path);
      final title = p
          .basename(path)
          .replaceFirst(RegExp(r'^\d+_'), '')
          .replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '')
          .replaceAll('_', ' ');
      await _repository.saveSource(
        projectId: widget.projectId,
        type: SourceType.book,
        title: title.isEmpty ? 'PDF kaynak' : title,
        author: '',
        publisher: '',
        publicationYear: null,
        url: '',
        accessedAt: '',
        notes: '',
        attachmentPath: file.path,
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF kaynakçaya eklendi.')));
    } catch (error) {
      if (selectedPath != null) {
        final abandoned = File(selectedPath);
        if (await abandoned.exists()) await abandoned.delete();
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF eklenemedi: $error')));
    } finally {
      if (mounted) setState(() => _isImportingPdf = false);
    }
  }

  Future<void> _openPdf(SourceReference source) async {
    final file = File(source.attachmentPath);
    if (!await file.exists()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF dosyası bu cihazda bulunamadı. Yeniden seçebilirsin.')));
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PdfReaderScreen(title: source.title, path: file.path)));
  }

  Future<void> _showSourceDialog({SourceReference? source}) async {
    final originalAttachmentPath = source?.attachmentPath ?? '';
    String attachmentPath = originalAttachmentPath;
    final title = TextEditingController(text: source?.title ?? '');
    final author = TextEditingController(text: source?.author ?? '');
    final publisher = TextEditingController(text: source?.publisher ?? '');
    final year = TextEditingController(
      text: source?.publicationYear?.toString() ?? '',
    );
    final url = TextEditingController(text: source?.url ?? '');
    final accessed = TextEditingController(text: source?.accessedAt ?? '');
    final notes = TextEditingController(text: source?.notes ?? '');
    var type = source?.type ?? SourceType.book;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(source == null ? 'Kaynak ekle' : 'Kaynağı düzenle'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<SourceType>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Kaynak türü'),
                    items: [
                      for (final item in SourceType.values)
                        DropdownMenuItem(
                          value: item,
                          child: Text(_typeLabel(item)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => type = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final path = await _pickAndStorePdf();
                        if (path != null) setDialogState(() {
                          attachmentPath = path;
                          if (title.text.trim().isEmpty) {
                            title.text = p
                                .basename(path)
                                .replaceFirst(RegExp(r'^\d+_'), '')
                                .replaceFirst(
                                  RegExp(r'\.pdf$', caseSensitive: false),
                                  '',
                                )
                                .replaceAll('_', ' ');
                          }
                          type = SourceType.book;
                        });
                      } catch (error) {
                        if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('PDF seçilemedi: $error')));
                      }
                    },
                    icon: Icon(
                      attachmentPath.isEmpty
                          ? Icons.picture_as_pdf_outlined
                          : Icons.check_circle_outline,
                    ),
                    label: Text(
                      attachmentPath.isEmpty
                          ? 'PDF dosyası seç'
                          : 'PDF eklendi · Değiştir',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: title,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Başlık *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: author,
                    decoration: const InputDecoration(labelText: 'Yazar / kurum'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: publisher,
                    decoration: const InputDecoration(
                      labelText: 'Yayınevi / yayıncı / site adı',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: year,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Yayın yılı',
                      hintText: 'Örn. 2024',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: url,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL (isteğe bağlı)',
                      hintText: 'https://',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: accessed,
                    decoration: const InputDecoration(
                      labelText: 'Erişim tarihi',
                      hintText: 'Örn. 09.12.2026',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Notlar / alıntı notları',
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
                final parsedYear = int.tryParse(year.text.trim());
                if (title.text.trim().isEmpty ||
                    (year.text.trim().isNotEmpty && parsedYear == null)) {
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (saved != true &&
        attachmentPath.isNotEmpty &&
        attachmentPath != originalAttachmentPath) {
      final abandoned = File(attachmentPath);
      if (await abandoned.exists()) await abandoned.delete();
    }
    if (saved == true) {
      try {
        await _repository.saveSource(
          sourceId: source?.id,
          projectId: widget.projectId,
          type: type,
          title: title.text,
          author: author.text,
          publisher: publisher.text,
          publicationYear: year.text.trim().isEmpty
              ? null
              : int.parse(year.text.trim()),
          url: url.text,
          accessedAt: accessed.text,
          notes: notes.text,
          attachmentPath: attachmentPath,
        );
        if (originalAttachmentPath.isNotEmpty &&
            originalAttachmentPath != attachmentPath) {
          final oldFile = File(originalAttachmentPath);
          try {
            if (await oldFile.exists()) await oldFile.delete();
          } on FileSystemException {
            // The database now points at the new PDF; a leftover old file is
            // safer than reporting a failed save or removing the new one.
          }
        }
        if (!mounted) return;
        setState(_reload);
      } catch (error) {
        if (attachmentPath.isNotEmpty &&
            attachmentPath != originalAttachmentPath) {
          final abandoned = File(attachmentPath);
          if (await abandoned.exists()) await abandoned.delete();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaynak kaydedilemedi: $error')),
        );
      }
    }

    title.dispose();
    author.dispose();
    publisher.dispose();
    year.dispose();
    url.dispose();
    accessed.dispose();
    notes.dispose();
  }

  Future<void> _deleteSource(SourceReference source) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kaynak silinsin mi?'),
        content: Text('"${source.title}" kaynakçasından kaldırılacak.'),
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
      await _repository.deleteSource(
        projectId: widget.projectId,
        sourceId: source.id,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaynak silinemedi: $error')),
      );
    }
  }

  Future<void> _copyCitation(SourceReference source) async {
    await Clipboard.setData(ClipboardData(text: source.citationText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kaynak künyesi kopyalandı.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kaynakça'), actions: [IconButton(tooltip: 'PDF seç ve ekle', onPressed: _isImportingPdf ? null : _importPdf, icon: _isImportingPdf ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.picture_as_pdf_outlined))]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSourceDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kaynak ekle'),
      ),
      body: FutureBuilder<List<SourceReference>>(
        future: _sourcesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(_reload),
                child: const Text('Kaynakça yüklenemedi · Tekrar dene'),
              ),
            );
          }
          final sources = snapshot.data ?? const <SourceReference>[];
          if (sources.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Henüz kaynak eklemedin. Kitap, makale, web sayfası ve rapor künyelerini bu projede saklayabilirsin.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: sources.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final source = sources[index];
              return Card(
                child: ExpansionTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1E8D8),
                    child: Icon(
                      Icons.library_books_outlined,
                      color: Color(0xFF8B6D3F),
                    ),
                  ),
                  title: Text(
                    source.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${_typeLabel(source.type)}'
                    '${source.author.isEmpty ? '' : ' · ${source.author}'}'
                    '${source.publicationYear == null ? '' : ' · ${source.publicationYear}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    if (source.attachmentPath.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openPdf(source),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('PDF’yi aç ve oku'),
                        ),
                      ),
                    if (source.publisher.isNotEmpty)
                      _SourceDetail(label: 'Yayıncı', value: source.publisher),
                    if (source.url.isNotEmpty)
                      _SourceDetail(label: 'URL', value: source.url),
                    if (source.accessedAt.isNotEmpty)
                      _SourceDetail(label: 'Erişim tarihi', value: source.accessedAt),
                    if (source.notes.isNotEmpty)
                      _SourceDetail(label: 'Notlar', value: source.notes),
                    const SizedBox(height: 8),
                    SelectableText(
                      source.citationText,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => _copyCitation(source),
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('Künyeyi kopyala'),
                        ),
                        TextButton.icon(
                          onPressed: () => _showSourceDialog(source: source),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Düzenle'),
                        ),
                        TextButton.icon(
                          onPressed: () => _deleteSource(source),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Sil'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _SourceDetail extends StatelessWidget {
  const _SourceDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF8B6D3F),
              ),
            ),
            const SizedBox(height: 3),
            SelectableText(value),
          ],
        ),
      ),
    );
  }
}

class _PdfReaderScreen extends StatelessWidget {
  const _PdfReaderScreen({required this.title, required this.path});

  final String title;
  final String path;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: PdfViewer.file(
          path,
          params: PdfViewerParams(
            enableTextSelection: true,
            pageDropShadow: const BoxShadow(color: Colors.black26, blurRadius: 4),
          ),
        ),
      );
}
