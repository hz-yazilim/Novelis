import 'dart:async';
import 'dart:convert';
import 'dart:collection';
import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../ai/data/ai_context_repository.dart';
import '../../ai/data/supabase_ai_assistant_gateway.dart';
import '../../ai/domain/ai_writing_action.dart';
import '../../ai/domain/ai_writing_request.dart';
import '../../../core/backend/supabase_auth_service.dart';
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
  Timer? _historyTimer;
  Future<void> _saveQueue = Future<void>.value();
  String _lastSavedText = '';
  String _sessionStartText = '';
  String? _saveError;
  bool _isSaving = false;
  bool _isLeaving = false;
  int _wordGoal = 1000;
  String _editorTheme = 'paper';
  double _fontSize = 18;
  double _lineHeight = 1.8;
  bool _focusMode = false;
  final _undoHistory = ListQueue<String>();
  final _redoHistory = <String>[];
  bool _applyingHistory = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastSavedText = widget.chapter.body;
    _sessionStartText = widget.chapter.body;
    _undoHistory.addLast(widget.chapter.body);
    _controller = TextEditingController(text: widget.chapter.body)
      ..addListener(_onTextChanged);
    _loadWordGoal();
    _loadEditorPreferences();
  }

  Future<void> _loadWordGoal() async {
    try {
      final goal = await _repository.getWordGoal(widget.chapter.id);
      if (mounted) setState(() => _wordGoal = goal);
    } catch (_) {
      // Editing should remain available if optional local metadata is missing.
    }
  }

  Future<void> _loadEditorPreferences() async {
    try {
      final preferences = await _repository.getEditorPreferences(widget.chapter.id);
      if (!mounted) return;
      setState(() {
        _editorTheme = preferences['theme'] as String;
        _fontSize = (preferences['font_size'] as num).toDouble();
        _lineHeight = (preferences['line_height'] as num).toDouble();
      });
    } catch (_) {
      // Keep the editor usable with default appearance settings.
    }
  }

  Color get _editorBackground => switch (_editorTheme) {
        'dark' => const Color(0xFF191816),
        'sepia' => const Color(0xFFF0E4CE),
        _ => const Color(0xFFFFFEFB),
      };

  Color get _editorForeground => _editorTheme == 'dark'
      ? const Color(0xFFF2EEE6)
      : const Color(0xFF25231F);

  Future<void> _showAppearanceSettings() async {
    var theme = _editorTheme;
    var fontSize = _fontSize;
    var lineHeight = _lineHeight;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Yazı alanı görünümü'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Sayfa teması'),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'paper', label: Text('Kâğıt')),
                    ButtonSegment(value: 'sepia', label: Text('Roman')),
                    ButtonSegment(value: 'dark', label: Text('Koyu')),
                  ],
                  selected: {theme},
                  onSelectionChanged: (values) => setDialogState(() => theme = values.first),
                ),
                const SizedBox(height: 20),
                Text('Yazı boyutu: ${fontSize.round()}'),
                Slider(
                  value: fontSize,
                  min: 14,
                  max: 30,
                  divisions: 16,
                  label: fontSize.round().toString(),
                  onChanged: (value) => setDialogState(() => fontSize = value),
                ),
                Text('Satır aralığı: ${lineHeight.toStringAsFixed(1)}'),
                Slider(
                  value: lineHeight,
                  min: 1.2,
                  max: 2.4,
                  divisions: 12,
                  label: lineHeight.toStringAsFixed(1),
                  onChanged: (value) => setDialogState(() => lineHeight = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await _repository.saveEditorPreferences(
        chapterId: widget.chapter.id,
        theme: theme,
        fontSize: fontSize,
        lineHeight: lineHeight,
      );
      if (!mounted) return;
      setState(() {
        _editorTheme = theme;
        _fontSize = fontSize;
        _lineHeight = lineHeight;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text('Görünüm ayarları kaydedilemedi: $error')),
      );
    }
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
    final changedText = _controller.text;
    if (!_applyingHistory) {
      _redoHistory.clear();
      _historyTimer?.cancel();
      _historyTimer = Timer(const Duration(milliseconds: 650), () {
        if (_recordHistorySnapshot() && mounted) setState(() {});
      });
    }
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 850), () {
      _enqueueSave(_controller.text, createRevision: false);
    });
  }

  bool _recordHistorySnapshot() {
    final text = _controller.text;
    if (_undoHistory.isNotEmpty && _undoHistory.last == text) return false;
    _undoHistory.addLast(text);
    if (_undoHistory.length > 80) _undoHistory.removeFirst();
    _redoHistory.clear();
    return true;
  }

  void _undo() {
    _historyTimer?.cancel();
    _recordHistorySnapshot();
    if (_undoHistory.length < 2) return;
    _redoHistory.add(_undoHistory.removeLast());
    final text = _undoHistory.last;
    _applyingHistory = true;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _applyingHistory = false;
  }

  void _redo() {
    if (_redoHistory.isEmpty) return;
    final text = _redoHistory.removeLast();
    _undoHistory.addLast(text);
    _applyingHistory = true;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _applyingHistory = false;
  }

  Future<void> _setWordGoal() async {
    final input = TextEditingController(text: _wordGoal.toString());
    final goal = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bölüm kelime hedefi'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Kelime sayısı',
            suffixText: 'kelime',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(input.text.trim());
              if (value != null && value > 0 && value <= 100000) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Hedefi ayarla'),
          ),
        ],
      ),
    );
    input.dispose();
    if (goal != null && mounted) {
      try {
        await _repository.saveWordGoal(widget.chapter.id, goal);
        if (!mounted) return;
        setState(() => _wordGoal = goal);
      } catch (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kelime hedefi kaydedilemedi: $error')),
        );
      }
    }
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
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(exportedText)),
        mimeType: markdown ? 'text/markdown' : 'text/plain',
        name: fileName,
      );
      await Share.shareXFiles(
        [file],
        subject: widget.chapter.title,
        text: 'Novelis bölümünü dışa aktar',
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

  Future<void> _openAiAssistant({
    AiWritingAction initialAction = AiWritingAction.continueWriting,
  }) async {
    _debounce?.cancel();
    await _saveQueue;
    if (!mounted) return;

    if (_controller.text != _lastSavedText) {
      _enqueueSave(_controller.text, createRevision: false);
      await _saveQueue;
    }
    if (!mounted) return;
    if (_saveError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI işleminden önce metni kaydetmeliyiz.')),
      );
      return;
    }

    final selection = _controller.selection;
    final selectedText = selection.isValid && !selection.isCollapsed
        ? selection.textInside(_controller.text)
        : '';
    final instructionController = TextEditingController();
    var selectedAction = initialAction;
    var isGenerating = false;
    String? generatedText;
    String? errorText;
    String? usageText;
    String? memoryStatus;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Novelis AI yazma asistanı'),
          content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bu istekle seçtiğin metin ve kitap hafızası güvenli sunucu üzerinden AI sağlayıcısına gönderilir. Öneri otomatik uygulanmaz; metnine eklemeyi sen seçersin.',
                  ),
                  const SizedBox(height: 14),
                  if (!SupabaseAuthService().isSignedIn) ...[
                    Text(
                      SupabaseAuthService().isConfigured
                          ? 'AI kullanımı için Google hesabınla giriş yapmalısın.'
                          : 'AI için Supabase proje ayarları henüz yapılmamış.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (SupabaseAuthService().isConfigured) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: isGenerating
                            ? null
                            : () async {
                                try {
                                  await SupabaseAuthService().signInWithGoogle();
                                  if (!dialogContext.mounted) return;
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Google giriş penceresi açıldı. Giriş tamamlanınca asistanı yeniden aç.',
                                      ),
                                    ),
                                  );
                                } catch (error) {
                                  if (!dialogContext.mounted) return;
                                  setDialogState(() => errorText = error.toString());
                                }
                              },
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Google ile giriş yap'),
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                  DropdownButtonFormField<AiWritingAction>(
                    value: selectedAction,
                    decoration: const InputDecoration(labelText: 'Yardım türü'),
                    items: AiWritingAction.values
                        .map(
                          (action) => DropdownMenuItem(
                            value: action,
                            child: Text(action.label),
                          ),
                        )
                        .toList(),
                    onChanged: isGenerating || generatedText != null
                        ? null
                        : (value) {
                            if (value != null) {
                              setDialogState(() => selectedAction = value);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: instructionController,
                    enabled: !isGenerating && generatedText == null,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Asistana ne yapmasını istediğini anlat',
                      hintText: 'Örn. Sahnenin gerilimini artır ama karakterin kararını değiştirme.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (selectedText.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Seçili metin: ${selectedText.length} karakter',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (memoryStatus != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      memoryStatus!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (isGenerating) ...[
                    const SizedBox(height: 18),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 8),
                    const Center(child: Text('Kitap hafızası hazırlanıyor…')),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      errorText!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  if (generatedText != null) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    Text(
                      selectedAction == AiWritingAction.consistencyCheck
                          ? 'Tutarlılık raporu — kontrol edip karar ver'
                          : 'AI önerisi — metnine eklemeden önce incele',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(generatedText!),
                    if (usageText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        usageText!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ],
              ),
          ),
          actions: [
            TextButton(
              onPressed: isGenerating
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: Text(generatedText == null ? 'Kapat' : 'Bitti'),
            ),
            if (generatedText == null)
              FilledButton.icon(
                onPressed: isGenerating || !SupabaseAuthService().isSignedIn
                    ? null
                    : () async {
                        setDialogState(() {
                          isGenerating = true;
                          errorText = null;
                        });
                        try {
                          final memory = await AiContextRepository()
                              .buildForProject(widget.chapter.projectId);
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              memoryStatus = memory.includedChapterCount == 0
                                  ? 'Kitap hafızasında henüz yazılmış bölüm yok; karakter ve dünya notları yine de kullanılacak.'
                                  : 'Kitap hafızası bu isteğe ${memory.includedChapterCount} bölümün özetini ve son metin kesitlerini ekledi${memory.truncated ? ' (bağlam uzun olduğu için bazı eski bilgiler kapsam dışında kalmış olabilir)' : ''}.';
                            });
                          }
                          final result = await SupabaseAiAssistantGateway().generate(
                            AiWritingRequest(
                              projectId: widget.chapter.projectId,
                              action: selectedAction,
                              contextText: memory.contextText,
                              instruction: instructionController.text.trim(),
                              selectedText: selectedText,
                            ),
                          );
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            generatedText = result.text;
                            if (result.used != null && result.dailyLimit != null) {
                              final planLabel = result.plan == 'pro' ? 'Pro' : 'Ücretsiz';
                              usageText = '$planLabel plan · Günlük AI kullanımı: ${result.used}/${result.dailyLimit}';
                            }
                          });
                        } catch (error) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() => errorText = error.toString());
                        } finally {
                          if (dialogContext.mounted) {
                            setDialogState(() => isGenerating = false);
                          }
                        }
                      },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Öneri oluştur'),
              ),
            if (generatedText != null && selectedAction != AiWritingAction.consistencyCheck) ...[
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: generatedText!));
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('AI önerisi kopyalandı.')),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Kopyala'),
              ),
              FilledButton(
                onPressed: () {
                  final current = _controller.text;
                  final currentSelection = _controller.selection;
                  final insertionPoint = currentSelection.isValid
                      ? currentSelection.end
                      : current.length;
                  final before = current.substring(0, insertionPoint);
                  final after = current.substring(insertionPoint);
                  final separator =
                      before.isNotEmpty && !before.endsWith('\n') ? '\n\n' : '';
                  final insertion = '$separator${generatedText!}';
                  final updated = '$before$insertion$after';
                  _controller.value = TextEditingValue(
                    text: updated,
                    selection: TextSelection.collapsed(
                      offset: before.length + insertion.length,
                    ),
                  );
                  Navigator.pop(dialogContext);
                },
                child: const Text('Metne ekle'),
              ),
            ],
          ],
        ),
      ),
    );

    instructionController.dispose();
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
    _historyTimer?.cancel();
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
        backgroundColor: _editorBackground,
        floatingActionButton: _focusMode
            ? FloatingActionButton.small(
                onPressed: () => setState(() => _focusMode = false),
                tooltip: 'Odak modundan çık',
                child: const Icon(Icons.center_focus_strong),
              )
            : null,
        appBar: _focusMode ? null : AppBar(
          backgroundColor: _editorBackground,
          foregroundColor: _editorForeground,
          leading: IconButton(
            tooltip: 'Geri',
            onPressed: _leaveEditor,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(widget.chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Editör seçenekleri',
              enabled: !_isSaving,
              onSelected: (value) {
                if (value == 'appearance') _showAppearanceSettings();
                if (value == 'focus') setState(() => _focusMode = true);
                if (value == 'txt') _exportChapter(markdown: false);
                if (value == 'md') _exportChapter(markdown: true);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'appearance',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.palette_outlined),
                    title: Text('Yazı alanı görünümü'),
                  ),
                ),
                PopupMenuItem(
                  value: 'focus',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.center_focus_strong),
                    title: Text('Odak modu'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(value: 'txt', child: Text('TXT olarak dışa aktar')),
                PopupMenuItem(value: 'md', child: Text('Markdown olarak dışa aktar')),
              ],
              icon: const Icon(Icons.more_vert_rounded),
            ),
            IconButton(
              tooltip: 'Bul ve değiştir',
              onPressed: _isSaving ? null : _findAndReplace,
              icon: const Icon(Icons.find_replace_rounded),
            ),
            IconButton(
              tooltip: 'AI yazma asistanı',
              onPressed: _isSaving ? null : _openAiAssistant,
              icon: const Icon(Icons.auto_awesome_rounded),
            ),
            IconButton(
              tooltip: 'Roman tutarlılığını kontrol et',
              onPressed: _isSaving
                  ? null
                  : () => _openAiAssistant(
                        initialAction: AiWritingAction.consistencyCheck,
                      ),
              icon: const Icon(Icons.fact_check_outlined),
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
            if (!_focusMode) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$_wordCount / $_wordGoal kelime  ·  ${_controller.text.length} karakter',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _setWordGoal,
                    icon: const Icon(Icons.flag_outlined, size: 17),
                    label: const Text('Hedef'),
                  ),
                  IconButton(
                    tooltip: 'Geri al',
                    onPressed: _undoHistory.length < 2 ? null : _undo,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  IconButton(
                    tooltip: 'Yinele',
                    onPressed: _redoHistory.isEmpty ? null : _redo,
                    icon: const Icon(Icons.redo_rounded),
                  ),
                ],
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
                  IconButton(tooltip: 'Numaralı liste', visualDensity: VisualDensity.compact, onPressed: () => _prefixCurrentLine('1. '), icon: const Icon(Icons.format_list_numbered_rounded)),
                  IconButton(tooltip: 'Ayraç ekle', visualDensity: VisualDensity.compact, onPressed: () => _prefixCurrentLine('---\n'), icon: const Icon(Icons.horizontal_rule_rounded)),
                ],
              ),
            ),
            const Divider(height: 1),
            ],
            Expanded(
              child: TextField(
                controller: _controller,
                expands: true,
                minLines: null,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  fontSize: _fontSize,
                  height: _lineHeight,
                  color: _editorForeground,
                ),
                decoration: InputDecoration(
                  hintText: 'Yazmaya başla…',
                  hintStyle: TextStyle(color: _editorForeground.withValues(alpha: 0.55)),
                  contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                  filled: false,
                  border: InputBorder.none,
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
