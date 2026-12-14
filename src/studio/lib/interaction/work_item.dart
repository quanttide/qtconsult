/// WorkItem 引用的领域资源类型。
enum ResourceType {
  /// Engagement 实例。
  engagement,

  /// Solution 方案本体。
  solution,

  /// Solution 的一个版本。
  solutionVersion,
}

/// 一个领域资源引用。
class ResourceRef {
  /// 构造资源引用。
  const ResourceRef({required this.resourceType, required this.resourceId});

  /// 资源类型。
  final ResourceType resourceType;

  /// 资源标识。
  final String resourceId;
}

/// 工作项来源：投影生成还是人工创建。
enum WorkItemOrigin {
  /// 由领域事实投影生成，不单独存储。
  derived,

  /// 用户手工创建，持久化生命周期。
  manual,
}

/// 工作项状态。
enum WorkItemState {
  /// 待处理。
  open,

  /// 已完成。
  completed,

  /// 已取消。
  cancelled,
}

/// 风险标记；同一工作项可同时存在多个。
enum RiskFlag {
  /// 动作被工作流条件阻塞。
  blocked,

  /// 已过截止时间。
  overdue,

  /// 接近截止时间。
  dueSoon,
}

/// 工作项的主操作。
class WorkItemAction {
  /// 构造主操作。
  const WorkItemAction({
    required this.type,
    required this.label,
    required this.available,
    required this.blockedBy,
    required this.command,
  });

  /// 动作类型标识。
  final String type;

  /// 动作的界面名称。
  final String label;

  /// 当前主操作是否可执行。
  final bool available;

  /// 当前主操作的阻断原因。
  final List<String> blockedBy;

  /// 对应的领域命令名称。
  final String command;
}

/// 工作项的责任关系。
class WorkItemResponsibility {
  /// 构造责任关系。
  const WorkItemResponsibility({
    this.assignee,
    this.waitingOn,
    this.participants = const [],
  });

  /// 对完成工作项负主要责任的人；未指派时为 null。
  final String? assignee;

  /// 当前工作推进依赖的对象。
  final String? waitingOn;

  /// 需要参与协作、但不承担主要完成责任的人。
  final List<String> participants;
}

/// 交互层工作项：不是业务事实源，是从领域事实投影出来的一件事。
class WorkItem {
  /// 构造工作项。
  const WorkItem({
    required this.id,
    required this.title,
    required this.description,
    required this.sources,
    required this.action,
    required this.responsibility,
    required this.deadline,
    required this.risks,
    required this.origin,
    required this.state,
  });

  /// 工作项标识；派生工作项的 id 可重现。
  final String id;

  /// 工作项标题。
  final String title;

  /// 工作项说明。
  final String description;

  /// 关联的领域对象，第一项为主来源。
  final List<ResourceRef> sources;

  /// 主操作。
  final WorkItemAction action;

  /// 责任关系。
  final WorkItemResponsibility responsibility;

  /// 截止时间；可空。
  final DateTime? deadline;

  /// 风险标记；可为空。
  final List<RiskFlag> risks;

  /// 来源：投影生成或人工创建。
  final WorkItemOrigin origin;

  /// 状态。
  final WorkItemState state;

  /// 最紧急的风险标记；按阻塞 > 逾期 > 即将到期取。
  RiskFlag? get primaryRisk {
    if (risks.contains(RiskFlag.blocked)) return RiskFlag.blocked;
    if (risks.contains(RiskFlag.overdue)) return RiskFlag.overdue;
    if (risks.contains(RiskFlag.dueSoon)) return RiskFlag.dueSoon;
    return null;
  }

  /// 复制工作项并替换风险标记。
  WorkItem withRisks(List<RiskFlag> nextRisks) => WorkItem(
    id: id,
    title: title,
    description: description,
    sources: sources,
    action: action,
    responsibility: responsibility,
    deadline: deadline,
    risks: nextRisks,
    origin: origin,
    state: state,
  );
}
