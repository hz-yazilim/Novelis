import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';
import 'pdf_annotation_editor_screen.dart';

class ImportedPdfScreen extends StatefulWidget {
  const ImportedPdfScreen({
    super.key,
    required this.filePath,
    required this.chapter,
  });

  final String filePath;
  final Chapter chapter;

  @override
  State<ImportedPdfScreen> createState() => _ImportedPdfScreenState();
}

class _ImportedPdfScreenState extends State<ImportedPdfScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  int _currentPage = 1;
  late String _activePdfPath;

  @override
  void initState() {
    super.initState();
    _activePdfPath = widget.filePath;
    _pdfController.addListener(_syncCurrentPage);
    _restoreEditedPdf();
  }

  Future<void> _restoreEditedPdf() async {
    try {
      final pointer = File('${widget.filePath}.novelis-edited-path');
      if (!await pointer.exists()) return;
      final savedPath = (await pointer.readAsString()).trim();
      if (savedPath.isNotEmpty && await File(savedPath).exists() && mounted) {
        setState(() => _activePdfPath = savedPath);
      }
    } catch (_) {
      // The original PDF remains available if the optional edit pointer is lost.
    }
  }

  void _syncCurrentPage() {
    final page = _pdfController.pageNumber;
    if (!mounted || page == null || page == _currentPage) return;
    setState(() => _currentPage = page);
  }

  @override
  void dispose() {
    _pdfController.removeListener(_syncCurrentPage);
    super.dispose();
  }

  Future<void> _openEditor() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChapterEditorScreen(chapter: widget.chapter),
      ),
    );
  }

  Future<void> _openPdfAnnotator() async {
    final editedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PdfAnnotationEditorScreen(
          pdfPath: _activePdfPath,
          originalPdfPath: widget.filePath,
        ),
      ),
    );
    if (!mounted || editedPath == null || editedPath.isEmpty) return;
    setState(() {
      _activePdfPath = editedPath;
      _currentPage = 1;
    });
  }

  Future<void> _sharePdf() async {
    final file = File(_activePdfPath);
    if (!await file.exists()) return;
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Novelis PDF belgesi',
    );
  }

  Future<void> _goToPage(int page) async {
    if (!_pdfController.isReady) return;
    final target = page.clamp(1, _pdfController.pageCount).toInt();
    await _pdfController.goToPage(pageNumber: target);
    if (mounted) setState(() => _currentPage = target);
  }

  @override
  Widget build(BuildContext context) {
    final pageCount = _pdfController.isReady ? _pdfController.pageCount : 0;
    final currentPage =
        _currentPage.clamp(1, pageCount > 0 ? pageCount : 1).toInt();
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.chapter.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'PDF olarak paylaş',
            onPressed: _sharePdf,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: 'PDF sayfalarını düzenle',
            onPressed: _openPdfAnnotator,
            icon: const Icon(Icons.draw_rounded),
          ),
          IconButton(
            tooltip: 'PDF metnini düzenle',
            onPressed: _openEditor,
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      // Keep the complete bottom action area above Android's gesture and
      // three-button navigation areas, including edge-to-edge devices.
      body: SafeArea(
        top: false,
        bottom: true,
        maintainBottomViewPadding: true,
        child: Column(
          children: [
            Material(
              color: colors.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'PDF burada görüntülenir. Sayfaları kaydırabilir veya yakınlaştırabilirsin.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: colors.surfaceContainerLow,
                child: PdfViewer.file(
                  _activePdfPath,
                  key: ValueKey(_activePdfPath),
                  controller: _pdfController,
                  params: PdfViewerParams(
                    panEnabled: true,
                    scaleEnabled: true,
                    onPageChanged: (pageNumber) {
                      if (!mounted || pageNumber == null) return;
                      setState(() => _currentPage = pageNumber);
                    },
                  ),
                ),
              ),
            ),
            Material(
              elevation: 8,
              color: colors.surface,
              child: Padding(
                // SafeArea protects against the system bar; this extra
                // spacing keeps the controls comfortable to tap.
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          tooltip: 'Önceki sayfa',
                          onPressed: pageCount > 0 && currentPage > 1
                              ? () => _goToPage(currentPage - 1)
                              : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        const SizedBox(width: 20),
                        Text(
                          pageCount > 0
                              ? '$currentPage / $pageCount'
                              : 'PDF yükleniyor…',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(width: 20),
                        IconButton.filledTonal(
                          tooltip: 'Sonraki sayfa',
                          onPressed: pageCount > 0 && currentPage < pageCount
                              ? () => _goToPage(currentPage + 1)
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _openPdfAnnotator,
                        icon: const Icon(Icons.draw_rounded),
                        label: const Text('PDF sayfasına yaz / çiz / fosforla'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openEditor,
                        icon: const Icon(Icons.edit_document),
                        label: const Text('PDF metnini düzenle'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
