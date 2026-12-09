import 'package:flutter/material.dart';

import '../data/chapter_repository.dart';

class RevisionHistoryScreen extends StatefulWidget {
  const RevisionHistoryScreen({super.key, required this.chapterId});

  final String chapterId;

  @override
  State<RevisionHistoryScreen> createState() => _RevisionHistoryScreenState();
}

class _RevisionHistoryScreenState extends State<RevisionHistoryScreen> {
  final _repository = ChapterRepository();
  late Future<List<ChapterRevision>> _revisionsFuture;
  bool _isRestoring = false;

  @override
  void initState() {
    super.initState();
    _revisionsFuture = _repository.getRevisions(widget.chapterId);
  }

  Future<void> _restore(ChapterRevision revision) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bu sürüme dönülsün mü?'),
        content: const Text(
          'Mevcut metnin de sürüm geçmişine yedeklenecek. Bu işlem yalnızca bu bölümü etkiler.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sürümü geri yükle'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isRestoring = true);
    try {
      await _repository.restoreRevision(
        chapterId: widget.chapterId,
        revisionId: revision.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop(revision.bodySnapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isRestoring = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sürüm geri yüklenemedi: $error')),
      );
    }
  }

  String _preview(String body) {
    final normalized = body.replaceAll(RegExp(r'\\s+'), ' ').trim();
    if (normalized.isEmpty) return 'Boş metin';
    return normalized.length > 140
        ? '${normalized.substring(0, 140)}…'
        : normalized;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sürüm geçmişi')),
      body: FutureBuilder<List<ChapterRevision>>(
        future: _revisionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Sürüm geçmişi yüklenemedi.'));
          }
          final revisions = snapshot.data ?? const <ChapterRevision>[];
          if (revisions.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Henüz kayıtlı bir eski sürüm yok. Bölümden çıkarken yapılan anlamlı değişiklikler burada saklanır.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: revisions.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final revision = revisions[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.history_rounded, color: Color(0xFF8B6D3F)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              revision.createdAt.toLocal().toString().substring(0, 16),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${revision.wordCount} kelime',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(_preview(revision.bodySnapshot)),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: _isRestoring ? null : () => _restore(revision),
                          child: const Text('Bu sürüme dön'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
