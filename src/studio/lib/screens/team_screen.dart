import 'package:flutter/material.dart';

import '../models/workspace.dart';
import '../services/provider_service.dart';

/// 咨询团队：按工作区看客户与项目，只读。
/// 工作区 → 项目两级；数据一律来自 provider，页面不留样例。
class TeamScreen extends StatefulWidget {
  /// 构造咨询团队页：列出全部工作区。
  const TeamScreen({super.key, required this.service});

  /// provider 读入口。
  final ProviderService service;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  late Future<List<Workspace>> _workspaces;

  @override
  void initState() {
    super.initState();
    _workspaces = widget.service.fetchWorkspaces();
  }

  void _reload() => setState(() => _workspaces = widget.service.fetchWorkspaces());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('咨询团队'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: '刷新'),
        ],
      ),
      body: FutureBuilder<List<Workspace>>(
        future: _workspaces,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _Failure(message: '${snapshot.error}', onRetry: _reload);
          }
          final workspaces = snapshot.data!;
          if (workspaces.isEmpty) {
            return const Center(child: Text('还没有工作区，等 provider 里有客户数据再看'));
          }
          return ListView.separated(
            itemCount: workspaces.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final workspace = workspaces[index];
              return ListTile(
                leading: const Icon(Icons.workspaces_outline),
                title: Text(workspace.name.isEmpty ? workspace.id : workspace.name),
                subtitle: Text(
                  workspace.projectIds.isEmpty
                      ? '暂无项目'
                      : '${workspace.projectIds.length} 个项目',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ProjectsScreen(
                      service: widget.service,
                      workspace: workspace,
                    ),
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

/// 一个工作区下的项目清单，只读。
class ProjectsScreen extends StatefulWidget {
  /// 构造项目页：列出该工作区下的项目。
  const ProjectsScreen({super.key, required this.service, required this.workspace});

  /// provider 读入口。
  final ProviderService service;

  /// 当前工作区。
  final Workspace workspace;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  late Future<List<Project>> _projects;

  @override
  void initState() {
    super.initState();
    _projects = widget.service.fetchProjects(widget.workspace.id);
  }

  void _reload() => setState(() => _projects = widget.service.fetchProjects(widget.workspace.id));

  @override
  Widget build(BuildContext context) {
    final name = widget.workspace.name.isEmpty ? widget.workspace.id : widget.workspace.name;
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: '刷新'),
        ],
      ),
      body: FutureBuilder<List<Project>>(
        future: _projects,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _Failure(message: '${snapshot.error}', onRetry: _reload);
          }
          final projects = snapshot.data!;
          if (projects.isEmpty) {
            return const Center(child: Text('这个工作区还没有项目'));
          }
          return ListView.separated(
            itemCount: projects.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final project = projects[index];
              return ListTile(
                leading: const Icon(Icons.dashboard_outlined),
                title: Text(project.title.isEmpty ? project.name : project.title),
                subtitle: Text('${project.taskCount} 张任务卡'),
              );
            },
          );
        },
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
