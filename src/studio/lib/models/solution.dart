/// 方案方向选项。
const solutionDirections = ['工程交付', '商务接单', '人才培养与雇佣', '需求与设计', '办公工作流'];

/// 方案状态：草稿 → 待评审 → 已上架，可下架、重新上架、废弃。
enum SolutionStatus {
  /// 草稿，可编辑内容。
  draft('草稿'),

  /// 已提交评审，等待通过或打回。
  review('待评审'),

  /// 已上架，内容不可直接改，只能发布新版本。
  listed('已上架'),

  /// 已下架，历史项目不受影响。
  offline('已下架'),

  /// 已废弃，终态。
  deprecated('已废弃');

  const SolutionStatus(this.label);

  /// 状态显示名。
  final String label;
}

/// 方案的一个版本：版本不可改，只能新增。
class SolutionVersion {
  /// 构造方案版本。
  SolutionVersion({
    required this.version,
    required this.note,
    required this.by,
    this.reviewer,
    this.publishedAt,
    List<String> steps = const [],
  }) : steps = [...steps];

  /// 版本号，如 v1.0。
  final String version;

  /// 变更说明。
  final String note;

  /// 提交人。
  final String by;

  /// 评审人；未通过评审时为 null。
  String? reviewer;

  /// 上架时间；未上架时为 null。
  DateTime? publishedAt;

  /// 步骤清单。
  final List<String> steps;
}

/// 方案本体：名称、方向、说明、来源档案位置、状态与版本列表。
class Solution {
  /// 构造方案。
  Solution({
    required this.name,
    required this.direction,
    required this.summary,
    required this.source,
    required this.status,
    required List<SolutionVersion> versions,
  }) : versions = [...versions];

  /// 方案名称。
  final String name;

  /// 方向。
  String direction;

  /// 一句话解决的问题。
  String summary;

  /// 来源档案位置；无来源不能提交评审。
  String source;

  /// 当前状态。
  SolutionStatus status;

  /// 版本列表，最后一个为当前版本。
  final List<SolutionVersion> versions;

  /// 当前版本。
  SolutionVersion get currentVersion => versions.last;

  /// 下一版本号：当前版本遇到最后一位加一。
  String get nextVersion {
    final match = RegExp(r'^v(\d+)\.(\d+)$').firstMatch(currentVersion.version);
    if (match == null) return '${currentVersion.version}.1';
    final major = match.group(1)!;
    final minor = int.parse(match.group(2)!);
    return 'v$major.${minor + 1}';
  }

  /// 是否登记了来源。
  bool get hasSource => source.trim().isNotEmpty;

  /// 按版本号取版本；找不到时回退当前版本。
  SolutionVersion versionOf(String version) {
    for (final item in versions) {
      if (item.version == version) return item;
    }
    return currentVersion;
  }
}
