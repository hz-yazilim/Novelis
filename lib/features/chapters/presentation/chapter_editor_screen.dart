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


  Future<void> _exportChapter() async {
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
        const SnackBar(content: Text('Dışa aktarmadan önce metin kaydedilmeli. Tekrar deneyebilirsin.')),
      );
      return;
    }

    final safeName = widget.chapter.title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final fileName = '${safeName.isEmpty ? 'novelis-bolum' : safeName}.txt';
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(currentText)),
              mimeType: 'text/plain',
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
            IconButton(
              tooltip: 'TXT olarak dışa aktar',
              onPressed: _isSaving ? null : _exportChapter,
              icon: const Icon(Icons.ios_share_rounded),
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
