import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/chapter_repository.dart';
import '../domain/chapter.dart';
import 'revision_history_screen.dart';

class ChapterEditorScreen extends StatefulWidget {
  const ChapterEditorScreen({super.key, required this.chapter});

  final Chapter chapter;

  @override
  State<ChapterEditorScreen> createState() => _ChapterEditorScreenState();
}

class _ChapterEditorScreenState extends State<ChapterEditorScreen>
    with WidgetsBindingObserver {
  final _repository = ChapterRepository();
  late final TextEditingController _controller;
  Timer? _debounce;
  Future<void> _saveQueue = Future<void>.value();
  String _lastSavedText = '';
  String _sessionStartText = '';
  String? _saveError;
  bool _isSaving = false;
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastSavedText = widget.chapter.body;
    _sessionStartText = widget.chapter.body;
    _controller = TextEditingController(text: widget.chapter.body)
      ..addListener(_onTextChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _debounce?.cancel();
      _enqueueSave(_controller.text, createRevision: false);
    }
  }

  int get _wordCount {
    final text = _controller.text.trim();
    return text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
  }

  void _onTextChanged() {
    if (_isLeaving) return;
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 850), () {
      _enqueueSave(_controller.text, createRevision: false);
    });
  }

  void _enqueueSave(String text, {required bool createRevision}) {
    // Always queue the snapshot. An earlier write may still be in flight;
    // the equality check must happen when this queued task actually executes.
    _saveQueue = _saveQueue.then((_) async {
      if (text == _lastSavedText) {
        if (mounted) {
          setState(() {
            _saveError = null;
            _isSaving = false;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _isSaving = true;
          _saveError = null;
        });
      }
      try {
        await _repository.saveChapterBody(
          widget.chapter.id,
          text,
          createRevision: createRevision,
        );
        _lastSavedText = text;
      } catch (error) {
        if (mounted) setState(() => _saveError = error.toString());
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    });
  }


  Future<void> _exportChapter({required bool markdown}) async {
    _debounce?.cancel();
    await _saveQueue;
    if (!mounted) return;

    final currentText = _controller.text;
    if (currentText != _lastSavedText) {
      _enqueueSave(currentText, createRevision: false);
      await _saveQueue;
    }
    if (!mounted) return;
    if (_saveError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dışa aktarmadan önce metin kaydedilmeli. Tekrar deneyebilirsin.'),
        ),
      );
      return;
    }

    final safeName = widget.chapter.title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final extension = markdown ? 'md' : 'txt';
    final fileName =
        '${safeName.isEmpty ? 'novelis-bolum' : safeName}.$extension';
    final exportedText = markdown
        ? '# ${widget.chapter.title}\n\n$currentText'
        : currentText;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(exportedText)),
              mimeType: markdown ? 'text/markdown' : 'text/plain',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
          subject: widget.chapter.title,
          title: 'Novelis bölümünü dışa aktar',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dışa aktarma başlatılamadı: $error')),
      );
    }
  }

  void _wrapSelection(String prefix, String suffix) {
    final value = _controller.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final selectedText = value.text.substring(start, end);
    final updatedText = value.text.replaceRange(
      start,
      end,
      '$prefix$selectedText$suffix',
    );
    final selectionStart = start + prefix.length;
    _controller.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection(
        baseOffset: selectionStart,
        extentOffset: selectionStart + selectedText.length,
      ),
      composing: TextRange.empty,
    );
  }

  void _prefixCurrentLine(String prefix) {
    final value = _controller.value;
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.isValid ? selection.start : text.length;
    final lineStart = cursor > 0 ? text.lastIndexOf('\n', cursor - 1) + 1 : 0;
    final updatedText = text.replaceRange(lineStart, lineStart, prefix);
    final shiftedSelection = selection.isValid
        ? TextSelection(
            baseOffset: selection.baseOffset + prefix.length,
            extentOffset: selection.extentOffset + prefix.length,
          )
        : TextSelection.collapsed(offset: cursor + prefix.length);
    _controller.value = TextEditingValue(
      text: updatedText,
      selection: shiftedSelection,
      composing: TextRange.empty,
    );
  }

  Future<void> _findAndReplace() async {
    final findController = TextEditingController();
    final replaceController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bul ve değiştir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: findController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Bulunacak metin'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: replaceController,
              decoration: const InputDecoration(labelText: 'Yeni metin'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              findController.text.isNotEmpty,
            ),
            child: const Text('Tümünü değiştir'),
          ),
        ],
      ),
    );

    if (confirmed == true && findController.text.isNotEmpty) {
      final source = _controller.text;
      final updated = source.replaceAll(
        findController.text,
        replaceController.text,
      );
      if (updated != source) {
        _controller.value = TextEditingValue(
          text: updated,
          selection: TextSelection.collapsed(offset: updated.length),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Eşleşen metinler değiştirildi.')),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aranan metin bulunamadı.')),
        );
      }
    }
    findController.dispose();
    replaceController.dispose();
  }

  Future<void> _openRevisionHistory() async {
    _debounce?.cancel();
    await _saveQueue;
    if (!mounted) return;

    final currentText = _controller.text;
    if (currentText != _lastSavedText) {
      _enqueueSave(currentText, createRevision: false);
      await _saveQueue;
    }
    if (!mounted) return;
    if (_saveError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce metni kaydetmeliyiz. Tekrar deneyebilirsin.')),
      );
      return;
    }

    if (currentText != _sessionStartText) {
      try {
        await _repository.createRevisionSnapshot(
          chapterId: widget.chapter.id,
          bodySnapshot: _sessionStartText,
        );
        _sessionStartText = currentText;
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sürüm kaydı oluşturulamadı: $error')),
        );
        return;
      }
    }

    final restoredText = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => RevisionHistoryScreen(chapterId: widget.chapter.id),
      ),
    );
    if (!mounted || restoredText == null) return;

    _lastSavedText = restoredText;
    _sessionStartText = restoredText;
    _controller.value = TextEditingValue(
      text: restoredText,
      selection: TextSelection.collapsed(offset: restoredText.length),
    );
    setState(() {});
  }

  Future<void> _leaveEditor() async {
    if (_isLeaving) return;
    _isLeaving = true;
    _debounce?.cancel();
    // Drain any debounced save first. Its result may change what is currently
    // persisted, so compare the latest editor text only after the queue settles.
    await _saveQueue;
    if (!mounted) return;
    final currentText = _controller.text;
    if (currentText != _lastSavedText) {
      _enqueueSave(currentText, createRevision: false);
      await _saveQueue;
    } else {
      _saveError = null;
    }
    if (!mounted) return;
    if (_saveError == null && currentText != _sessionStartText) {
      try {
        await _repository.createRevisionSnapshot(
          chapterId: widget.chapter.id,
          bodySnapshot: _sessionStartText,
        );
        _sessionStartText = currentText;
      } catch (error) {
        _saveError = error.toString();
      }
    }
    if (!mounted) return;
    if (_saveError != null) {
      _isLeaving = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Son değişiklikler kaydedilemedi. Metnin bu ekranda duruyor; tekrar deneyebilirsin.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _controller
      ..removeListener(_onTextChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) _leaveEditor();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Geri',
            onPressed: _leaveEditor,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(widget.chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Dışa aktar',
              enabled: !_isSaving,
              onSelected: (value) {
                if (value == 'txt') _exportChapter(markdown: false);
                if (value == 'md') _exportChapter(markdown: true);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'txt', child: Text('TXT olarak dışa aktar')),
                PopupMenuItem(value: 'md', child: Text('Markdown olarak dışa aktar')),
              ],
              icon: const Icon(Icons.ios_share_rounded),
            ),
            IconButton(
              tooltip: 'Bul ve değiştir',
              onPressed: _isSaving ? null : _findAndReplace,
              icon: const Icon(Icons.find_replace_rounded),
            ),
            IconButton(
              tooltip: 'Sürüm geçmişi',
              onPressed: _isSaving ? null : _openRevisionHistory,
              icon: const Icon(Icons.history_rounded),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  _isSaving
                      ? 'Kaydediliyor…'
                      : _saveError != null
                          ? 'Kaydetme hatası'
                          : 'Kaydedildi',
                  style: TextStyle(
                    fontSize: 12,
                    color: _saveError != null
                        ? Colors.red.shade700
                        : Colors.grey.shade700,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                '$_wordCount kelime  ·  ${_controller.text.length} karakter',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ),
            const Divider(height: 1),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Kalın',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _wrapSelection('**', '**'),
                    icon: const Icon(Icons.format_bold_rounded),
                  ),
                  IconButton(
                    tooltip: 'İtalik',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _wrapSelection('*', '*'),
                    icon: const Icon(Icons.format_italic_rounded),
                  ),
                  IconButton(
                    tooltip: 'Başlık',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _prefixCurrentLine('## '),
                    icon: const Icon(Icons.title_rounded),
                  ),
                  IconButton(
                    tooltip: 'Alıntı',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _prefixCurrentLine('> '),
                    icon: const Icon(Icons.format_quote_rounded),
                  ),
                  IconButton(
                    tooltip: 'Madde işareti',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _prefixCurrentLine('- '),
                    icon: const Icon(Icons.format_list_bulleted_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: TextField(
                controller: _controller,
                expands: true,
                minLines: null,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.75,
                  color: Color(0xFF25231F),
                ),
                decoration: const InputDecoration(
                  hintText: 'Yazmaya başla…',
                  contentPadding: EdgeInsets.fromLTRB(24, 24, 24, 40),
                  filled: false,
                ),
              ),
            ),
            if (_saveError != null)
              MaterialBanner(
                content: const Text('Kaydetme sırasında hata oluştu. Geri çıkmadan önce yeniden dene.'),
                actions: [
                  TextButton(
                    onPressed: () => _enqueueSave(_controller.text, createRevision: false),
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
