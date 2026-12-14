import '../models/engagement.dart';
import '../models/solution.dart';
import 'action_rules.dart';
import 'work_item.dart';

/// 责任指派：把某个角色指派给具体的人。
class ResponsibilityAssignment {
  /// 构造责任指派。
  const ResponsibilityAssignment({
    required this.resourceType,
    required this.resourceId,
    required this.role,
    required this.actor,
  });

  /// 资源类型。
  final ResourceType resourceType;

  /// 资源标识。
  final String resourceId;

  /// 角色名，如 fde、author、reviewer。
  final String role;

  /// 承担该角色的人。
  final String actor;
}

/// 工作项对某个人的工作关系。
enum WorkRelationship {
  /// 当前行动责任在我。
  onMe,

  /// 当前行动责任在他人或外部方。
  waitingOnOthers,

  /// 尚未指派负责人，进入团队待认领池。
  unassigned,
}

/// 带个人工作关系的工作项。
class ActorWorkItem {
  /// 构造个人工作项。
  const ActorWorkItem({required this.item, required this.relationship});

  /// 工作项。
  final WorkItem item;

  /// 对当前人的工作关系。
  final WorkRelationship relationship;
}

/// 从领域事实投影工作项；不计算风险和 actor 过滤。
List<WorkItem> projectWorkItems({
  required List<Engagement> engagements,
  required List<Solution> solutions,
  List<ResponsibilityAssignment> assignments = const [],
}) {
  return [
    for (final engagement in engagements)
      ..._projectEngagement(engagement, assignments),
    for (final solution in solutions)
      ..._projectSolution(solution, assignments),
  ];
}

/// 按当前时间与截止窗口计算工作项风险。
List<WorkItem> evaluateWorkItemRisks(
  List<WorkItem> items,
  DateTime evaluatedAt, {
  Duration dueSoonWindow = const Duration(days: 3),
}) {
  return [
    for (final item in items)
      item.withRisks(_risksFor(item, evaluatedAt, dueSoonWindow)),
  ];
}

/// 判断工作项对某个人的工作关系。
WorkRelationship relationshipFor(WorkItem item, String actor) {
  final responsibility = item.responsibility;
  if (responsibility.waitingOn == actor) return WorkRelationship.onMe;
  if (responsibility.assignee == actor) {
    if (responsibility.waitingOn != null && responsibility.waitingOn != actor) {
      return WorkRelationship.waitingOnOthers;
    }
    return WorkRelationship.onMe;
  }
  if (responsibility.assignee == null) return WorkRelationship.unassigned;
  return WorkRelationship.waitingOnOthers;
}

/// 过滤出与某个人相关的工作项，并标注工作关系。
List<ActorWorkItem> workspaceForActor(List<WorkItem> items, String actor) {
  final result = <ActorWorkItem>[];
  for (final item in items) {
    final responsibility = item.responsibility;
    final relevant =
        responsibility.assignee == actor ||
        responsibility.waitingOn == actor ||
        responsibility.participants.contains(actor) ||
        responsibility.assignee == null;
    if (!relevant) continue;
    result.add(
      ActorWorkItem(item: item, relationship: relationshipFor(item, actor)),
    );
  }
  return result;
}

/// 完整投影链：领域事实 → 工作项 → actor 过滤 → 风险评估 → 工作空间视图。
List<ActorWorkItem> buildWorkspace({
  required List<Engagement> engagements,
  required List<Solution> solutions,
  required String actor,
  required DateTime evaluatedAt,
  List<ResponsibilityAssignment> assignments = const [],
  Duration dueSoonWindow = const Duration(days: 3),
}) {
  final items = projectWorkItems(
    engagements: engagements,
    solutions: solutions,
    assignments: assignments,
  );
  final risked = evaluateWorkItemRisks(
    items,
    evaluatedAt,
    dueSoonWindow: dueSoonWindow,
  );
  return workspaceForActor(risked, actor);
}

List<RiskFlag> _risksFor(
  WorkItem item,
  DateTime evaluatedAt,
  Duration dueSoonWindow,
) {
  final flags = <RiskFlag>[];
  if (item.action.blockedBy.isNotEmpty) flags.add(RiskFlag.blocked);
  final deadline = item.deadline;
  if (deadline != null) {
    if (deadline.isBefore(evaluatedAt)) {
      flags.add(RiskFlag.overdue);
    } else if (deadline.difference(evaluatedAt) <= dueSoonWindow) {
      flags.add(RiskFlag.dueSoon);
    }
  }
  return flags;
}

String? _assigned(
  List<ResponsibilityAssignment> assignments, {
  required ResourceType resourceType,
  required String resourceId,
  required String role,
}) {
  for (final assignment in assignments) {
    if (assignment.resourceType == resourceType &&
        assignment.resourceId == resourceId &&
        assignment.role == role) {
      return assignment.actor;
    }
  }
  return null;
}

Iterable<WorkItem> _projectEngagement(
  Engagement engagement,
  List<ResponsibilityAssignment> assignments,
) sync* {
  final fde =
      _assigned(
        assignments,
        resourceType: ResourceType.engagement,
        resourceId: engagement.id,
        role: 'fde',
      ) ??
      engagement.owner;
  final sources = [
    ResourceRef(
      resourceType: ResourceType.engagement,
      resourceId: engagement.id,
    ),
  ];

  switch (engagement.stage) {
    case EngagementStage.matching:
      yield _build(
        ruleId: 'engagement.advance_stage',
        resourceId: engagement.id,
        title: '确认方案并推进：${engagement.client}',
        description: '方案匹配完成后进入报价签约',
        sources: sources,
        assignment: WorkItemResponsibility(assignee: fde),
        deadline: engagement.dueAt,
        engagement: engagement,
      );
      return;
    case EngagementStage.quoting:
      if (!engagement.deliverables.any((item) => item.type == '报价单')) {
        yield _build(
          ruleId: 'engagement.add_quote_deliverable',
          resourceId: engagement.id,
          title: '补充报价单：${engagement.client}',
          description: '报价签约需要报价单交付物',
          sources: sources,
          assignment: WorkItemResponsibility(assignee: fde),
          deadline: engagement.dueAt,
          engagement: engagement,
        );
        return;
      }
      yield _build(
        ruleId: 'engagement.advance_stage',
        resourceId: engagement.id,
        title: '推进到实施：${engagement.client}',
        description: '报价已确认，进入实施阶段',
        sources: sources,
        assignment: WorkItemResponsibility(assignee: fde),
        deadline: engagement.dueAt,
        engagement: engagement,
      );
      return;
    case EngagementStage.delivery:
      if (engagement.deliverables.isEmpty) {
        yield _build(
          ruleId: 'engagement.add_deliverable',
          resourceId: engagement.id,
          title: '补充交付物：${engagement.client}',
          description: '实施交付后需挂载交付物，才能进入验收',
          sources: sources,
          assignment: WorkItemResponsibility(assignee: fde),
          deadline: engagement.dueAt,
          engagement: engagement,
        );
        return;
      }
      yield _build(
        ruleId: 'engagement.advance_stage',
        resourceId: engagement.id,
        title: '推进到验收：${engagement.client}',
        description: '交付物已提交，进入验收阶段',
        sources: sources,
        assignment: WorkItemResponsibility(assignee: fde),
        deadline: engagement.dueAt,
        engagement: engagement,
      );
      return;
    case EngagementStage.acceptance:
      if (engagement.deliverables.isEmpty) {
        yield _build(
          ruleId: 'engagement.add_deliverable',
          resourceId: engagement.id,
          title: '补充交付物：${engagement.client}',
          description: '验收前需要先挂载交付物',
          sources: sources,
          assignment: WorkItemResponsibility(
            assignee: fde,
            participants: [engagement.client],
          ),
          deadline: engagement.dueAt,
          engagement: engagement,
        );
        return;
      }
      if (!engagement.accepted) {
        final latest = engagement.acceptances.isEmpty
            ? null
            : engagement.acceptances.last;
        yield _build(
          ruleId: 'engagement.fill_acceptance',
          resourceId: engagement.id,
          title: '填写验收结论：${engagement.client}',
          description: latest == null
              ? '对照交付物逐项确认并记录验收结论'
              : '上次验收未通过：${latest.conclusion}',
          sources: sources,
          assignment: WorkItemResponsibility(
            assignee: fde,
            participants: [engagement.client],
          ),
          deadline: engagement.dueAt,
          engagement: engagement,
        );
        return;
      }
      yield _build(
        ruleId: 'engagement.advance_stage',
        resourceId: engagement.id,
        title: '推进到反馈：${engagement.client}',
        description: '验收已通过，进入反馈阶段',
        sources: sources,
        assignment: WorkItemResponsibility(
          assignee: fde,
          participants: [engagement.client],
        ),
        deadline: engagement.dueAt,
        engagement: engagement,
      );
      return;
    case EngagementStage.feedback:
      if (engagement.feedbacks.isEmpty) {
        yield _build(
          ruleId: 'engagement.submit_feedback',
          resourceId: engagement.id,
          title: '提交实施反馈：${engagement.client}',
          description: '验收通过后记录实际效果与问题',
          sources: sources,
          assignment: WorkItemResponsibility(assignee: fde),
          deadline: engagement.dueAt,
          engagement: engagement,
        );
        return;
      }
      yield _build(
        ruleId: 'engagement.advance_stage',
        resourceId: engagement.id,
        title: '推进到沉淀：${engagement.client}',
        description: '实施反馈已提交，进入沉淀阶段',
        sources: sources,
        assignment: WorkItemResponsibility(assignee: fde),
        deadline: engagement.dueAt,
        engagement: engagement,
      );
      return;
    case EngagementStage.settlement:
      return;
  }
}

Iterable<WorkItem> _projectSolution(
  Solution solution,
  List<ResponsibilityAssignment> assignments,
) sync* {
  final author =
      _assigned(
        assignments,
        resourceType: ResourceType.solution,
        resourceId: solution.name,
        role: 'author',
      ) ??
      solution.currentVersion.by;
  final reviewer =
      _assigned(
        assignments,
        resourceType: ResourceType.solution,
        resourceId: solution.name,
        role: 'reviewer',
      ) ??
      solution.currentVersion.reviewer;
  final sources = [
    ResourceRef(resourceType: ResourceType.solution, resourceId: solution.name),
  ];

  switch (solution.status) {
    case SolutionStatus.draft:
      if (!solution.hasSource) {
        yield _build(
          ruleId: 'solution.add_source',
          resourceId: solution.name,
          title: '完善方案来源：${solution.name}',
          description: '来源档案未登记，无来源不能提交评审',
          sources: sources,
          assignment: WorkItemResponsibility(assignee: author),
          deadline: null,
          solution: solution,
        );
        return;
      }
      yield _build(
        ruleId: 'solution.submit_review',
        resourceId: solution.name,
        title: '提交方案评审：${solution.name}',
        description: '${solution.currentVersion.version} 待提交评审',
        sources: sources,
        assignment: WorkItemResponsibility(assignee: author),
        deadline: null,
        solution: solution,
      );
      return;
    case SolutionStatus.review:
      yield _build(
        ruleId: 'solution.review',
        resourceId: solution.name,
        title: '评审方案：${solution.name}',
        description: '待评审 ${solution.currentVersion.version}',
        sources: [
          ...sources,
          ResourceRef(
            resourceType: ResourceType.solutionVersion,
            resourceId: '${solution.name}@${solution.currentVersion.version}',
          ),
        ],
        assignment: WorkItemResponsibility(
          assignee: reviewer,
          participants: [author],
        ),
        deadline: null,
        solution: solution,
      );
      return;
    case SolutionStatus.listed:
    case SolutionStatus.offline:
    case SolutionStatus.deprecated:
      return;
  }
}

WorkItem _build({
  required String ruleId,
  required String resourceId,
  required String title,
  required String description,
  required List<ResourceRef> sources,
  required WorkItemResponsibility assignment,
  required DateTime? deadline,
  Engagement? engagement,
  Solution? solution,
}) {
  final rule = actionRuleById(ruleId);
  final blockedBy = blockersForAction(
    ruleId: rule.id,
    engagement: engagement,
    solution: solution,
  );
  return WorkItem(
    id: '${rule.id}:$resourceId',
    title: title,
    description: description,
    sources: sources,
    action: WorkItemAction(
      type: rule.actionType,
      label: rule.label,
      available: blockedBy.isEmpty,
      blockedBy: blockedBy,
      command: rule.command,
    ),
    responsibility: assignment,
    deadline: deadline,
    risks: const [],
    origin: WorkItemOrigin.derived,
    state: WorkItemState.open,
  );
}
