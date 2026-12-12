/// 一个工作区：provider `/workspaces` 下发的形状。
/// 一个客户一个工作区，工作区内若干项目；Studio 只读。
class Workspace {
  /// 构造一个工作区。
  const Workspace({
    required this.id,
    required this.name,
    required this.projectIds,
  });

  /// 工作区标识。
  final String id;

  /// 工作区显示名（provider 取目录名作名）。
  final String name;

  /// 工作区内的项目 id 列表。
  final List<String> projectIds;

  /// 从 provider 下发的 JSON 解析。
  factory Workspace.fromJson(Map<String, dynamic> json) {
    final ids = <String>[];
    final rawIds = json['project_ids'];
    if (rawIds is List) {
      for (final row in rawIds) {
        ids.add('$row');
      }
    }
    return Workspace(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      projectIds: ids,
    );
  }
}

/// 一个咨询项目：provider `/workspaces/{workspace_id}/projects` 下发的形状。
/// 一块看板，看板上若干任务卡。
class Project {
  /// 构造一个项目。
  const Project({
    required this.id,
    required this.name,
    required this.title,
    required this.taskCount,
  });

  /// 项目标识。
  final String id;

  /// 项目名（工作区内唯一，作存储键）。
  final String name;

  /// 项目标题。
  final String title;

  /// 看板上的任务卡条数。
  final int taskCount;

  /// 从 provider 下发的 JSON 解析。
  factory Project.fromJson(Map<String, dynamic> json) {
    final tasks = json['tasks'];
    return Project(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      title: '${json['title'] ?? ''}',
      taskCount: tasks is List ? tasks.length : 0,
    );
  }
}
