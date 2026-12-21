import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../domain/chapter.dart';
import 'chapter_editor_screen.dart';

class ImportedPdfScreen extends StatelessWidget {
  const ImportedPdfScreen({
    super.key,
    required this.filePath,
    required this.chapter,
  });

  final String filePath;
  final Chapter chapter;

  Future<void> _openEditor(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChapterEditorScreen(chapter: chapter),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Metni düzenle',
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      body: Column(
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
                      'PDF dosyan uygulama içinde açık. Sayfaları kaydırabilir ve yakınlaştırabilirsin.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _openEditor(context),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Metni düzenle'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: PdfViewer.file(
              filePath,
              params: const PdfViewerParams(
                panEnabled: true,
                scaleEnabled: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
