import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _pdfController.addListener(_syncCurrentPage);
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

  Future<void> _goToPage(int page) async {
    if (!_pdfController.isReady) return;
    final target = page.clamp(1, _pdfController.pageCount).toInt();
    await _pdfController.goToPage(pageNumber: target);
    if (mounted) setState(() => _currentPage = target);
  }

  @override
  Widget build(BuildContext context) {
    final pageCount = _pdfController.isReady ? _pdfController.pageCount : 0;
    final currentPage = _currentPage.clamp(1, pageCount > 0 ? pageCount : 1).toInt();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Metni düzenle',
            onPressed: _openEditor,
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'PDF uygulama içinde açık. Kaydırabilir, yakınlaştırabilir veya alttaki tuşlarla sayfa değiştirebilirsin.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openEditor,
                      icon: const Icon(Icons.edit_rounded),
                      label: const Text('Metni düzenle'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PdfViewer.file(
                widget.filePath,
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
            Material(
              elevation: 8,
              color: Theme.of(context).colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Row(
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
                      pageCount > 0 ? '$currentPage / $pageCount' : 'PDF yükleniyor…',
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}
