import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

class ImportedPdfAsset {
  const ImportedPdfAsset({
    required this.path,
    required this.text,
  });

  final String path;
  final String text;
}

class PdfImportService {
  Future<ImportedPdfAsset> importFile(PlatformFile file) async {
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException(
        'PDF dosyasının içeriğine erişilemedi. Dosyayı cihazına indirip tekrar seç.',
      );
    }

    final document = await PdfDocument.openData(bytes);
    late final String text;
    try {
      final pages = <String>[];
      for (final page in document.pages) {
        final pageText = (await page.loadText()).fullText.trim();
        if (pageText.isNotEmpty) pages.add(pageText);
      }
      text = pages.join('\n\n');
    } finally {
      await document.dispose();
    }

    if (text.trim().isEmpty) {
      throw const FormatException(
        'Bu PDF seçilebilir metin içermiyor. Taranmış PDF için OCR desteği gerekir.',
      );
    }

    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('\${documents.path}/imported_pdfs');
    await directory.create(recursive: true);
    final safeName = file.name
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
    final target = File(
      '\${directory.path}/\${DateTime.now().microsecondsSinceEpoch}_\${safeName.isEmpty ? 'document' : safeName}.pdf',
    );
    await target.writeAsBytes(bytes, flush: true);

    return ImportedPdfAsset(path: target.path, text: text);
  }
}
