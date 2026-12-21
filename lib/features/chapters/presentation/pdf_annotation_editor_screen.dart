import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdf_annotations/pdf_annotations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class PdfAnnotationEditorScreen extends StatefulWidget {
  const PdfAnnotationEditorScreen({super.key, required this.pdfPath});

  final String pdfPath;

  @override
  State<PdfAnnotationEditorScreen> createState() =>
      _PdfAnnotationEditorScreenState();
}

class _PdfAnnotationEditorScreenState extends State<PdfAnnotationEditorScreen> {
  final PdfAnnotationsViewController _controller =
      PdfAnnotationsViewController();
  EditMode _editMode = EditMode.pan;
  LineMode _lineMode = LineMode.pen;
  Color _annotationColor = Colors.red;
  double _fontSize = 18;
  bool _toolsExpanded = true;
  bool _saving = false;
  String? _error;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.setEditMode(_editMode);
    });
  }

  Future<void> _setMode(EditMode mode) async {
    setState(() => _editMode = mode);
    await _controller.setEditMode(mode);
    if (mode == EditMode.text) {
      await _controller.setFontSize(_fontSize);
    }
  }

  Future<void> _saveAndReturn() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _controller.saveAnnotations();
      final bakedPath = _controller.getBakedPath();
      if (!mounted) return;
      if (bakedPath.isEmpty || !await File(bakedPath).exists()) {
        throw const FileSystemException('Düzenlenmiş PDF dosyası oluşturulamadı.');
      }
      Navigator.of(context).pop(bakedPath);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _showNotes() async {
    final noteFile = File('${widget.pdfPath}.novelis-notes.txt');
    String initial = '';
    try {
      if (await noteFile.exists()) initial = await noteFile.readAsString();
    } catch (_) {}
    if (!mounted) return;
    final controller = TextEditingController(text: initial);
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PDF notlarım'),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: controller,
            minLines: 6,
            maxLines: 14,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Bu PDF için kişisel notlarını buraya yaz…',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Notları kaydet'),
          ),
        ],
      ),
    );
    if (save == true) {
      try {
        await noteFile.writeAsString(controller.text, flush: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF notları kaydedildi.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Notlar kaydedilemedi: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  Future<void> _shareNotes() async {
    final noteFile = File('${widget.pdfPath}.novelis-notes.txt');
    if (!await noteFile.exists()) {
      await _showNotes();
      return;
    }
    await Share.shareXFiles(
      [XFile(noteFile.path)],
      text: 'Novelis PDF notları',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text('PDF düzenle • Sayfa $_page'),
        actions: [
          IconButton(
            tooltip: 'PDF notları',
            onPressed: _showNotes,
            icon: const Icon(Icons.sticky_note_2_outlined),
          ),
          IconButton(
            tooltip: 'Geri al',
            onPressed: () => _controller.undo(),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Yinele',
            onPressed: () => _controller.redo(),
            icon: const Icon(Icons.redo_rounded),
          ),
          IconButton(
            tooltip: 'Düzenlemeleri PDF olarak kaydet',
            onPressed: _saving ? null : _saveAndReturn,
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded),
          ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        maintainBottomViewPadding: true,
        child: Stack(
          children: [
            PdfAnnotationsView(
              pdfPath: widget.pdfPath,
              pdfAnnotationsViewController: _controller,
              startPage: 0,
              initialAnnotationColour: _annotationColor,
              initialFontSize: _fontSize,
              initialFontFamily: 'Arial',
              onPageChanged: (page) {
                if (mounted) setState(() => _page = page + 1);
              },
              onError: (error) {
                if (mounted) setState(() => _error = error.toString());
              },
              onPageError: (page, error) {
                if (mounted) setState(() => _error = 'Sayfa ${page + 1}: $error');
              },
            ),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<EditMode>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: EditMode.pan,
                                  icon: Icon(Icons.pan_tool_alt_rounded),
                                  label: Text('Gez'),
                                ),
                                ButtonSegment(
                                  value: EditMode.draw,
                                  icon: Icon(Icons.draw_rounded),
                                  label: Text('Çiz'),
                                ),
                                ButtonSegment(
                                  value: EditMode.text,
                                  icon: Icon(Icons.text_fields_rounded),
                                  label: Text('Metin'),
                                ),
                              ],
                              selected: {_editMode},
                              onSelectionChanged: (values) =>
                                  _setMode(values.first),
                            ),
                          ),
                          IconButton(
                            tooltip: _toolsExpanded ? 'Araçları daralt' : 'Araçları aç',
                            onPressed: () => setState(
                              () => _toolsExpanded = !_toolsExpanded,
                            ),
                            icon: Icon(
                              _toolsExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                            ),
                          ),
                        ],
                      ),
                      if (_toolsExpanded) ...[
                        const SizedBox(height: 8),
                        if (_editMode == EditMode.draw)
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Kalem'),
                                selected: _lineMode == LineMode.pen,
                                onSelected: (_) {
                                  setState(() => _lineMode = LineMode.pen);
                                  _controller.setLineMode(_lineMode);
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Fosforlu kalem'),
                                selected: _lineMode == LineMode.highlighter,
                                onSelected: (_) {
                                  setState(() => _lineMode = LineMode.highlighter);
                                  _controller.setLineMode(_lineMode);
                                },
                              ),
                            ],
                          ),
                        if (_editMode == EditMode.text)
                          Row(
                            children: [
                              const Text('Yazı boyutu'),
                              Expanded(
                                child: Slider(
                                  value: _fontSize,
                                  min: 10,
                                  max: 40,
                                  divisions: 30,
                                  label: _fontSize.round().toString(),
                                  onChanged: (value) {
                                    setState(() => _fontSize = value);
                                    _controller.setFontSize(value);
                                  },
                                ),
                              ),
                            ],
                          ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final color in <Color>[
                              Colors.red,
                              Colors.blue,
                              Colors.black,
                              Colors.green,
                              Colors.orange,
                              Colors.purple,
                            ])
                              InkWell(
                                onTap: () {
                                  setState(() => _annotationColor = color);
                                  _controller.setAnnotationColour(color);
                                },
                                child: CircleAvatar(
                                  radius: 13,
                                  backgroundColor: color,
                                  child: _annotationColor == color
                                      ? const Icon(
                                          Icons.check,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: _showNotes,
                              icon: const Icon(Icons.note_add_outlined),
                              label: const Text('Sayfa dışı not'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (_error != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: BottomAppBar(
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showNotes,
                  icon: const Icon(Icons.sticky_note_2_outlined),
                  label: const Text('Notlar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveAndReturn,
                  icon: const Icon(Icons.save_alt_rounded),
                  label: Text(_saving ? 'Kaydediliyor…' : 'PDF’yi kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
