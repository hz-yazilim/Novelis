// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/chapter_repository.dart';
import '../domain/chapter.dart';

enum ReaderPageSize {
  a4('A4', 210 / 297, 'Standart belge'),
  a5('A5', 148 / 210, 'Kompakt kitap'),
  novel('Roman', 130 / 200, 'Gerçek roman sayfası');

  const ReaderPageSize(this.label, this.ratio, this.description);
  final String label;
  final double ratio;
  final String description;
}

enum ReaderPaperTheme { ivory, white, dark }

class PagedReaderScreen extends StatefulWidget {
  const PagedReaderScreen({
    super.key,
    required this.projectId,
    required this.bookTitle,
  });

  final String projectId;
  final String bookTitle;

  @override
  State<PagedReaderScreen> createState() => _PagedReaderScreenState();
}

class _PagedReaderScreenState extends State<PagedReaderScreen> {
  final _repository = ChapterRepository();
  List<Chapter> _chapters = const [];
  int _pageIndex = 0;
  ReaderPageSize _pageSize = ReaderPageSize.novel;
  ReaderPaperTheme _paperTheme = ReaderPaperTheme.ivory;
  double _fontSize = 16;
  double _lineHeight = 1.65;
  bool _isLoading = true;
  String? _error;
  String _paginationCacheKey = '';
  List<_ReaderPage> _cachedPages = const [];
  Future<void> _preferenceQueue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _repository.getChapters(widget.projectId),
        _repository.getReaderPreferences(widget.projectId),
      ]);
      final chapters = results[0] as List<Chapter>;
      final preferences = results[1] as Map<String, Object?>;
      if (!mounted) return;
      setState(() {
        _chapters = chapters;
        _pageSize = ReaderPageSize.values.firstWhere(
          (item) => item.name == preferences['page_size'],
          orElse: () => ReaderPageSize.novel,
        );
        _paperTheme = ReaderPaperTheme.values.firstWhere(
          (item) => item.name == preferences['paper_theme'],
          orElse: () => ReaderPaperTheme.ivory,
        );
        _fontSize = (preferences['font_size'] as num?)?.toDouble() ?? 16;
        _lineHeight = (preferences['line_height'] as num?)?.toDouble() ?? 1.65;
        _pageIndex = (preferences['page_index'] as int?) ?? 0;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _savePreferences() {
    _preferenceQueue = _preferenceQueue.then((_) async {
      try {
        await _repository.saveReaderPreferences(
          projectId: widget.projectId,
          pageSize: _pageSize.name,
          paperTheme: _paperTheme.name,
          fontSize: _fontSize,
          lineHeight: _lineHeight,
          pageIndex: _pageIndex,
        );
      } catch (_) {
        // Reading remains available if optional local metadata cannot be saved.
      }
    });
    return _preferenceQueue;
  }

  List<_ReaderPage> _pagesFor({
    required double width,
    required double height,
  }) {
    final key = [
      width.toStringAsFixed(1),
      height.toStringAsFixed(1),
      _fontSize.toStringAsFixed(2),
      _lineHeight.toStringAsFixed(2),
      _chapters.map((chapter) => '${chapter.id}:${chapter.updatedAt.microsecondsSinceEpoch}').join('|'),
    ].join(':');
    if (key != _paginationCacheKey) {
      _cachedPages = _paginate(width, height);
      _paginationCacheKey = key;
    }
    return _cachedPages;
  }

  TextStyle get _readingStyle => TextStyle(
        fontFamily: 'serif',
        fontSize: _fontSize,
        height: _lineHeight,
        letterSpacing: 0.05,
      );

  List<_ReaderPage> _paginate(double contentWidth, double contentHeight) {
    final result = <_ReaderPage>[];
    final direction = Directionality.of(context);
    for (final chapter in _chapters) {
      final source = chapter.body.replaceAll('\r\n', '\n').trim();
      if (source.isEmpty) {
        result.add(_ReaderPage(chapter: chapter, text: ''));
        continue;
      }
      final matches = RegExp(r'\S+\s*').allMatches(source).toList();
      var startMatch = 0;
      while (startMatch < matches.length) {
        var low = startMatch;
        var high = matches.length - 1;
        var best = startMatch;
        while (low <= high) {
          final middle = (low + high) ~/ 2;
          final end = matches[middle].end;
          final candidate = source.substring(matches[startMatch].start, end);
          final painter = TextPainter(
            text: TextSpan(text: candidate, style: _readingStyle),
            textDirection: direction,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: contentWidth);
          final fits = painter.height <= contentHeight;
          painter.dispose();
          if (fits) {
            best = middle;
            low = middle + 1;
          } else {
            high = middle - 1;
          }
        }
        final endOffset = matches[best].end;
        result.add(
          _ReaderPage(
            chapter: chapter,
            text: source.substring(matches[startMatch].start, endOffset).trim(),
          ),
        );
        startMatch = best + 1;
      }
    }
    return result;
  }

  void _goTo(int index, int total) {
    if (total == 0) return;
    final next = index.clamp(0, total - 1).toInt();
    if (next == _pageIndex) return;
    setState(() => _pageIndex = next);
    _savePreferences();
  }

  void _changePageSize(ReaderPageSize value) {
    setState(() {
      _pageSize = value;
      _pageIndex = 0;
    });
    _savePreferences();
  }

  Future<void> _showReadingSettings() async {
    var fontSize = _fontSize;
    var lineHeight = _lineHeight;
    var theme = _paperTheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Okuma ayarları', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(child: Text('Yazı boyutu')),
                    Text('${fontSize.round()}'),
                  ],
                ),
                Slider(
                  min: 12,
                  max: 24,
                  divisions: 12,
                  value: fontSize,
                  onChanged: (value) => setSheetState(() => fontSize = value),
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Satır aralığı')),
                    Text(lineHeight.toStringAsFixed(2)),
                  ],
                ),
                Slider(
                  min: 1.3,
                  max: 2.1,
                  divisions: 8,
                  value: lineHeight,
                  onChanged: (value) => setSheetState(() => lineHeight = value),
                ),
                const SizedBox(height: 8),
                const Text('Sayfa görünümü'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Krem'),
                      selected: theme == ReaderPaperTheme.ivory,
                      onSelected: (_) => setSheetState(() => theme = ReaderPaperTheme.ivory),
                    ),
                    ChoiceChip(
                      label: const Text('Beyaz'),
                      selected: theme == ReaderPaperTheme.white,
                      onSelected: (_) => setSheetState(() => theme = ReaderPaperTheme.white),
                    ),
                    ChoiceChip(
                      label: const Text('Koyu'),
                      selected: theme == ReaderPaperTheme.dark,
                      onSelected: (_) => setSheetState(() => theme = ReaderPaperTheme.dark),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _fontSize = fontSize;
                        _lineHeight = lineHeight;
                        _paperTheme = theme;
                        _pageIndex = 0;
                      });
                      _savePreferences();
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Uygula'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kitap okuma')),
        body: Center(child: Text('Kitap yüklenemedi: $_error')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          PopupMenuButton<ReaderPageSize>(
            tooltip: 'Sayfa boyutu',
            initialValue: _pageSize,
            onSelected: _changePageSize,
            icon: const Icon(Icons.crop_portrait_rounded),
            itemBuilder: (context) => ReaderPageSize.values
                .map(
                  (size) => PopupMenuItem(
                    value: size,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(size.label),
                      subtitle: Text(size.description),
                      trailing: _pageSize == size ? const Icon(Icons.check) : null,
                    ),
                  ),
                )
                .toList(),
          ),
          IconButton(
            tooltip: 'Okuma ayarları',
            onPressed: _showReadingSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
          if (_chapters.isEmpty) {
            return const Center(child: Text('Bu kitapta henüz bölüm yok.'));
          }
          final maxWidth = math.max(0.0, constraints.maxWidth - 28);
          // Reserve enough room for the page controls and slider. SafeArea keeps
          // the entire control strip above Android's gesture/navigation bar.
          final maxHeight = math.max(0.0, constraints.maxHeight - 132);
          final pageWidth = math.min(
            560.0,
            math.min(maxWidth, maxHeight * _pageSize.ratio),
          );
          final pageHeight = pageWidth / _pageSize.ratio;
          final contentWidth = math.max(80.0, pageWidth - 64);
          final contentHeight = math.max(80.0, pageHeight - 112);
          final pages = _pagesFor(width: contentWidth, height: contentHeight);
          if (pages.isEmpty) {
            return const Center(child: Text('Okunacak metin bulunamadı.'));
          }
          final current = _pageIndex.clamp(0, pages.length - 1).toInt();
          final page = pages[current];
          final dark = _paperTheme == ReaderPaperTheme.dark;
          final paperColor = dark
              ? const Color(0xFF242424)
              : _paperTheme == ReaderPaperTheme.white
                  ? Colors.white
                  : const Color(0xFFFFF9ED);
          final inkColor = dark ? const Color(0xFFECE6DA) : const Color(0xFF29251F);
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: GestureDetector(
                    onHorizontalDragEnd: (details) {
                      final velocity = details.primaryVelocity ?? 0;
                      if (velocity < -80) _goTo(current + 1, pages.length);
                      if (velocity > 80) _goTo(current - 1, pages.length);
                    },
                    child: Container(
                      width: pageWidth,
                      height: pageHeight,
                      decoration: BoxDecoration(
                        color: paperColor,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: dark ? Colors.white12 : const Color(0xFFE2D8C8),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.13),
                            blurRadius: 18,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(30, 24, 30, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              page.chapter.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: inkColor.withValues(alpha: 0.68),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Expanded(
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: Text(
                                  page.text.isEmpty ? 'Bu bölüm henüz yazılmadı.' : page.text,
                                  style: _readingStyle.copyWith(color: inkColor),
                                  textAlign: TextAlign.justify,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${current + 1}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: inkColor.withValues(alpha: 0.65),
                                fontFamily: 'serif',
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Önceki sayfa',
                          onPressed: current > 0 ? () => _goTo(current - 1, pages.length) : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text(
                          '${current + 1} / ${pages.length}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          tooltip: 'Sonraki sayfa',
                          onPressed: current < pages.length - 1
                              ? () => _goTo(current + 1, pages.length)
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    Slider(
                      min: 0,
                      max: math.max(1, pages.length - 1).toDouble(),
                      divisions: pages.length > 1 ? pages.length - 1 : null,
                      value: current.toDouble(),
                      onChanged: (value) => _goTo(value.round(), pages.length),
                    ),
                    Text(
                      '${page.chapter.title} · ${_pageSize.label} sayfa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          );
          },
        ),
      ),
    );
  }
}

class _ReaderPage {
  const _ReaderPage({required this.chapter, required this.text});
  final Chapter chapter;
  final String text;
}
