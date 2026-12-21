// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../chapters/data/pdf_import_service.dart';
import '../../chapters/presentation/imported_pdf_screen.dart';

import '../../../core/backend/supabase_auth_service.dart';
import '../../sync/data/cloud_sync_service.dart';
import '../../subscriptions/presentation/subscription_screen.dart';

import '../data/project_repository.dart';
import '../domain/project.dart';
import 'archived_projects_screen.dart';
import 'deleted_projects_screen.dart';
import '../../chapters/data/chapter_repository.dart';
import '../../chapters/presentation/project_detail_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _repository = ProjectRepository();
  late Future<List<Project>> _projectsFuture;
  bool _isSyncing = false;
  bool _isImportingPdf = false;

  @override
  void initState() {
    super.initState();
    _projectsFuture = _repository.getProjects();
  }

  void _reload() {
    setState(() => _projectsFuture = _repository.getProjects());
  }

  Future<void> _createProjectFromPdf() async {
    if (_isImportingPdf) return;
    setState(() => _isImportingPdf = true);
    TextEditingController? titleController;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true,
        allowMultiple: false,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final pdfAsset = await PdfImportService().importFile(file);
      final body = pdfAsset.text;

      final fileName = file.name;
      final fileTitle = fileName.toLowerCase().endsWith('.pdf')
          ? fileName.substring(0, fileName.length - 4)
          : fileName;
      titleController = TextEditingController(
        text: fileTitle.trim().isEmpty ? 'İçe aktarılan roman' : fileTitle,
      );
      var projectType = ProjectType.fiction;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('PDF ile yeni kitap oluştur'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Kitap adı'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ProjectType>(
                  value: projectType,
                  decoration: const InputDecoration(labelText: 'Kitap türü'),
                  items: const [
                    DropdownMenuItem(
                      value: ProjectType.fiction,
                      child: Text('Kurgu / Roman'),
                    ),
                    DropdownMenuItem(
                      value: ProjectType.nonfiction,
                      child: Text('Kurgu dışı'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => projectType = value);
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  body.length.toString() + ' karakter · ' +
                      body.trim().split(' ').where((word) => word.isNotEmpty).length.toString() +
                      ' kelime',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                const Text(
                  'PDF metni yeni bir kitap ve düzenlenebilir ilk bölüm olarak aktarılacak. Orijinal PDF sayfa tasarımı metin editörüne aktarılmaz.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  if (titleController!.text.trim().isNotEmpty) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Kitabı oluştur ve düzenle'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true) return;

      final project = await _repository.createProject(
        title: titleController.text,
        description: 'PDF belgesinden içe aktarıldı.',
        type: projectType,
      );
      final chapter = await ChapterRepository().createChapterWithBody(
        projectId: project.id,
        title: 'İlk bölüm',
        body: body,
      );
      if (!mounted) return;
      _reload();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImportedPdfScreen(
            filePath: pdfAsset.path,
            chapter: chapter,
          ),
        ),
      );
      if (mounted) _reload();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message.toString())),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF ile kitap oluşturulamadı: $error')),
      );
    } finally {
      titleController?.dispose();
      if (mounted) setState(() => _isImportingPdf = false);
    }
  }

  Future<void> _syncCloud() async {
    if (_isSyncing) return;
    final auth = SupabaseAuthService();
    if (!auth.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bulut senkronizasyonu için Supabase ayarları gerekli.'),
        ),
      );
      return;
    }
    if (!auth.isSignedIn) {
      try {
        await auth.signInWithGoogle();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Google girişini tamamla, ardından senkronizasyon simgesine tekrar dokun.'),
          ),
        );
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Giriş başlatılamadı: $error')),
        );
      }
      return;
    }

    final syncService = CloudSyncService();
    try {
      if (!await syncService.hasSyncConsent()) {
        if (!mounted) return;
        final consent = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Bulut senkronizasyonunu aç'),
            content: const Text(
              'Bu cihazdaki projelerin, bölüm metinlerin, sürüm geçmişin, karakterlerin, kaynakçan ve kurgu notların Supabase hesabına aktarılır. Aynı hesapla diğer cihazlarında da eşitlenir. İlk eşitlemede bu cihazın yerel kitaplığı bu hesaba bağlanır. Devam etmek istiyor musun?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Şimdi değil'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Kabul et ve devam et'),
              ),
            ],
          ),
        );
        if (!mounted || consent != true) return;
        await syncService.grantSyncConsent();
      }

      setState(() => _isSyncing = true);
      final result = await syncService.sync();
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Senkronizasyon tamamlandı · ${result.uploaded} gönderildi · ${result.downloaded} alındı · ${result.deleted} silme işlendi.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Senkronizasyon başarısız: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _showProjectDialog({Project? project}) async {
    final titleController = TextEditingController(text: project?.title ?? '');
    final descriptionController =
        TextEditingController(text: project?.description ?? '');
    var type = project?.type ?? ProjectType.fiction;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(project == null ? 'Yeni proje' : 'Projeyi düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Proje adı'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration:
                      const InputDecoration(labelText: 'Açıklama (isteğe bağlı)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ProjectType>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Proje türü'),
                  items: const [
                    DropdownMenuItem(
                      value: ProjectType.fiction,
                      child: Text('Kurgu'),
                    ),
                    DropdownMenuItem(
                      value: ProjectType.nonfiction,
                      child: Text('Kurgu dışı'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => type = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () {
                if (titleController.text.trim().isEmpty) return;
                Navigator.pop(dialogContext, true);
              },
              child: Text(project == null ? 'Oluştur' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        if (project == null) {
          await _repository.createProject(
            title: titleController.text,
            description: descriptionController.text,
            type: type,
          );
        } else {
          await _repository.updateProject(
            projectId: project.id,
            title: titleController.text,
            description: descriptionController.text,
            type: type,
          );
        }
        if (!mounted) return;
        _reload();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Proje kaydedilemedi: $error')),
        );
      }
    }
    titleController.dispose();
    descriptionController.dispose();
  }

  Future<void> _archiveProject(Project project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Proje arşivlensin mi?'),
        content: Text(
          '"${project.title}" arşive taşınacak. Bölümler ve metinler silinmeyecek; arşivden tekrar açabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Arşivle'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.archiveProject(project.id);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proje arşive taşındı.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Proje arşivlenemedi: $error')),
      );
    }
  }

  Future<void> _deleteProject(Project project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Proje silinsin mi?'),
        content: Text(
          '"${project.title}" silinmiş olarak işaretlenecek ve normal listeden kaldırılacak. Bölümler ve metinler korunur. Projeyi Çöp Kutusu ekranından geri alabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.softDeleteProject(project.id);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proje silinmiş olarak işaretlendi.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Proje silinemedi: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Novelis',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
        actions: [
          IconButton(
            tooltip: 'PDF dosyasından kitap oluştur',
            onPressed: _isImportingPdf ? null : _createProjectFromPdf,
            icon: _isImportingPdf
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Arşiv',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ArchivedProjectsScreen(),
                ),
              );
              if (mounted) _reload();
            },
            icon: const Icon(Icons.archive_outlined),
          ),
          IconButton(
            tooltip: 'Çöp kutusu',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const DeletedProjectsScreen(),
                ),
              );
              if (mounted) _reload();
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          IconButton(
            tooltip: 'Novelis Pro',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
            ),
            icon: const Icon(Icons.workspace_premium_outlined),
          ),
          IconButton(
            tooltip: 'Bulut senkronizasyonu',
            onPressed: _isSyncing ? null : _syncCloud,
            icon: _isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_sync_outlined),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProjectDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni proje'),
      ),
      body: FutureBuilder<List<Project>>(
        future: _projectsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MessageState(
              message: 'Projeler yüklenemedi.',
              actionLabel: 'Tekrar dene',
              onAction: _reload,
            );
          }

          final projects = snapshot.data ?? const <Project>[];
          if (projects.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 28),
                const Icon(Icons.auto_stories_rounded, size: 58, color: Color(0xFFC7A66A)),
                const SizedBox(height: 16),
                const Text(
                  'Yazı masan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'İlk kitabını sıfırdan oluşturabilir veya cihazındaki PDF dosyasını doğrudan içe aktarabilirsin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: _isImportingPdf ? null : _createProjectFromPdf,
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('PDF dosyasından kitap oluştur'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showProjectDialog(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Sıfırdan yeni kitap oluştur'),
                ),
              ],
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: [
                const Text(
                  'Yazı masan',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Fikirlerini düzenle, bölümlerini yaz ve kitabını adım adım tamamla.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Hızlı işlemler', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: _isImportingPdf ? null : _createProjectFromPdf,
                          icon: const Icon(Icons.picture_as_pdf_rounded),
                          label: const Text('PDF dosyasından kitap oluştur'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _showProjectDialog(),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Sıfırdan yeni kitap oluştur'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final project in projects)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(project.id),
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: Duration(milliseconds: 420 + (projects.indexOf(project) * 75).clamp(0, 525).toInt()),
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, child) => Opacity(
                      opacity: progress,
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - progress)),
                        child: child,
                      ),
                    ),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFF1E8D8),
                        child: Icon(
                          project.type == ProjectType.fiction
                              ? Icons.auto_stories_rounded
                              : Icons.menu_book_rounded,
                          color: const Color(0xFF8B6D3F),
                        ),
                      ),
                      title: Text(
                        project.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          project.description.isEmpty
                              ? (project.type == ProjectType.fiction
                                  ? 'Kurgu'
                                  : 'Kurgu dışı')
                              : project.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Proje işlemleri',
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showProjectDialog(project: project);
                          } else if (value == 'archive') {
                            _archiveProject(project);
                          } else if (value == 'delete') {
                            _deleteProject(project);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Düzenle'),
                          ),
                          PopupMenuItem(
                            value: 'archive',
                            child: Text('Arşivle'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Sil'),
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProjectDetailScreen(project: project),
                          ),
                        );
                      },
                    ),
                  ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.edit_note_rounded,
              size: 56,
              color: Color(0xFFC7A66A),
            ),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}