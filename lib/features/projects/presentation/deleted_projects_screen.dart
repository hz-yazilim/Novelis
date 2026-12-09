import 'package:flutter/material.dart';

import '../data/project_repository.dart';
import '../domain/project.dart';

class DeletedProjectsScreen extends StatefulWidget {
  const DeletedProjectsScreen({super.key});

  @override
  State<DeletedProjectsScreen> createState() => _DeletedProjectsScreenState();
}

class _DeletedProjectsScreenState extends State<DeletedProjectsScreen> {
  final _repository = ProjectRepository();
  late Future<List<Project>> _projectsFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _projectsFuture = _repository.getDeletedProjects();
  }

  Future<void> _restore(Project project) async {
    try {
      await _repository.restoreDeletedProject(project.id);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('" ${project.title}" projesi geri yüklendi.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Proje geri yüklenemedi: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Çöp kutusu')),
      body: FutureBuilder<List<Project>>(
        future: _projectsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(_reload),
                child: const Text('Çöp kutusu yüklenemedi · Tekrar dene'),
              ),
            );
          }
          final projects = snapshot.data ?? const <Project>[];
          if (projects.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text('Çöp kutusu boş. Silinen projelerin burada görünür.'),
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
                  trailing: TextButton.icon(
                    onPressed: () => _restore(project),
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Geri al'),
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
