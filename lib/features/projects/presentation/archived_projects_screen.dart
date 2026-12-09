import 'package:flutter/material.dart';

import '../data/project_repository.dart';
import '../domain/project.dart';
import '../../chapters/presentation/project_detail_screen.dart';

class ArchivedProjectsScreen extends StatefulWidget {
  const ArchivedProjectsScreen({super.key});

  @override
  State<ArchivedProjectsScreen> createState() => _ArchivedProjectsScreenState();
}

class _ArchivedProjectsScreenState extends State<ArchivedProjectsScreen> {
  final _repository = ProjectRepository();
  late Future<List<Project>> _projectsFuture;

  @override
  void initState() {
    super.initState();
    _projectsFuture = _repository.getArchivedProjects();
  }

  void _reload() {
    setState(() => _projectsFuture = _repository.getArchivedProjects());
  }

  Future<void> _restore(Project project) async {
    try {
      await _repository.restoreProject(project.id);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('" ${project.title}" projesi geri alındı.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Proje geri alınamadı: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Arşiv')),
      body: FutureBuilder<List<Project>>(
        future: _projectsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Arşiv yüklenemedi · Tekrar dene'),
              ),
            );
          }
          final projects = snapshot.data ?? const <Project>[];
          if (projects.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text('Arşivlenmiş projen bulunmuyor.'),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: projects.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final project = projects[index];
              return Card(
                child: ListTile(
                  title: Text(project.title),
                  subtitle: Text(
                    project.type == ProjectType.fiction ? 'Kurgu' : 'Kurgu dışı',
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProjectDetailScreen(project: project),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Arşivden çıkar',
                    onPressed: () => _restore(project),
                    icon: const Icon(Icons.unarchive_outlined),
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
