import 'package:quanttide_consult/quanttide_consult.dart';

import '../models/engagement.dart';
import 'work_item.dart';
import 'work_item_projection.dart';

/// 打开 Engagement 详情时的查看者角色。
enum EngagementViewerRole {
  /// 实施负责人：负责推进当前工作项。
  fde('实施负责人'),

  /// 方案作者：关注实施反馈并评估方案迭代。
  author('方案作者'),

  /// 未指派负责人：任务进入团队待认领。
  unassigned('待认领'),

  /// 管理者或其他人员：只读查看进展。
  observer('只读查看');

  const EngagementViewerRole(this.label);

  /// 角色显示名。
  final String label;
}

/// 详情页主操作要执行的交互类型。
enum EngagementContextAction {
  /// 执行当前工作项的领域命令。
  workItem,

  /// 打开方案，评估实施反馈并迭代方案。
  openSolution,

  /// 只读，没有主操作。
  none,
}

/// 面向某个查看者的 Engagement 工作上下文。
class EngagementWorkContext {
  /// 构造工作上下文。
  const EngagementWorkContext({
    required this.role,
    required this.item,
    required this.title,
    required this.description,
    required this.completion,
    required this.actionLabel,
    required this.actionKind,
    required this.canAct,
  });

  /// 当前查看者角色。
  final EngagementViewerRole role;

  /// 投影出的当前工作项；没有当前任务时为 null。
  final WorkItem? item;

  /// 当前工作标题。
  final String title;

  /// 当前工作说明。
  final String description;

  /// 完成条件；无可执行任务时为 null。
  final String? completion;

  /// 主操作按钮文字；没有主操作时为 null。
  final String? actionLabel;

  /// 主操作类型。
  final EngagementContextAction actionKind;

  /// 主操作是否可执行。
  final bool canAct;
}

/// 从领域事实、工作流规则与责任关系推导详情页的工作上下文。
EngagementWorkContext buildEngagementWorkContext({
  required Engagement engagement,
  required Solution? solution,
  required String actor,
  required DateTime evaluatedAt,
  String? solutionAuthor,
  Duration dueSoonWindow = const Duration(days: 3),
}) {
  final items = projectWorkItems(engagements: [engagement]);
  final risked = evaluateWorkItemRisks(
    items,
    evaluatedAt,
    dueSoonWindow: dueSoonWindow,
  );
  final item = risked.isEmpty ? null : risked.first;
  final assignee = item?.responsibility.assignee ?? engagement.owner;
  final author = solutionAuthor;
  final isFde = assignee != null && assignee == actor;
  final isAuthor = !isFde && author == actor;
  final role = isFde
      ? EngagementViewerRole.fde
      : isAuthor
      ? EngagementViewerRole.author
      : assignee == null
      ? EngagementViewerRole.unassigned
      : EngagementViewerRole.observer;

  if (role == EngagementViewerRole.author) {
    if (engagement.feedbacks.isNotEmpty) {
      return EngagementWorkContext(
        role: role,
        item: item,
        title: '评估实施反馈：${engagement.client}',
        description: '实施反馈已提交，评估效果与问题后决定是否迭代方案',
        completion: '查看实施反馈并决定是否发布方案新版本',
        actionLabel: '评估实施反馈',
        actionKind: EngagementContextAction.openSolution,
        canAct: solution != null,
      );
    }
    if (engagement.accepted) {
      return EngagementWorkContext(
        role: role,
        item: item,
        title: '等待实施反馈：${engagement.client}',
        description: '${assignee ?? '实施负责人'} 提交反馈后，由方案作者评估并迭代方案',
        completion: null,
        actionLabel: null,
        actionKind: EngagementContextAction.none,
        canAct: false,
      );
    }
    return EngagementWorkContext(
      role: role,
      item: item,
      title: '查看${engagement.stage.label}进展：${engagement.client}',
      description: '方案作者在实施验收通过后评估实施反馈',
      completion: null,
      actionLabel: null,
      actionKind: EngagementContextAction.none,
      canAct: false,
    );
  }

  if (role == EngagementViewerRole.observer) {
    final assigneeLabel = assignee ?? '待认领';
    return EngagementWorkContext(
      role: role,
      item: item,
      title: item == null
          ? '查看项目沉淀：${engagement.client}'
          : '查看${engagement.stage.label}进展：${engagement.client}',
      description: item == null
          ? '${engagement.client} 已进入沉淀，由方案作者迭代方案'
          : '当前由 $assigneeLabel 负责「${item.title}」；你在这里只读查看进展',
      completion: item == null
          ? null
          : _completionFor(item.action.type, engagement),
      actionLabel: null,
      actionKind: EngagementContextAction.none,
      canAct: false,
    );
  }

  if (item == null) {
    return EngagementWorkContext(
      role: role,
      item: null,
      title: '当前没有待推进的工作',
      description: '${engagement.client} 已进入沉淀，由方案作者迭代方案',
      completion: null,
      actionLabel: null,
      actionKind: EngagementContextAction.none,
      canAct: false,
    );
  }

  return EngagementWorkContext(
    role: role,
    item: item,
    title: item.title,
    description: item.description,
    completion: _completionFor(item.action.type, engagement),
    actionLabel: _actionLabel(item.action, engagement),
    actionKind: EngagementContextAction.workItem,
    canAct:
        item.action.available &&
        (role == EngagementViewerRole.fde ||
            role == EngagementViewerRole.unassigned),
  );
}

String? _actionLabel(WorkItemAction action, Engagement engagement) {
  if (action.type == 'advance_stage') {
    final next = engagement.stage.next;
    if (next != null) return '推进到「${next.label}」';
  }
  return action.label;
}

String? _completionFor(String actionType, Engagement engagement) {
  return switch (actionType) {
    'advance_stage' =>
      engagement.stage.next == null
          ? null
          : '写入本阶段产出或推进说明，进入「${engagement.stage.next!.label}」',
    'add_quote_deliverable' => '挂载一份类型为报价单的交付物',
    'add_deliverable' => '至少挂载一份交付物',
    'fill_acceptance' => '追加一条验收结论',
    'submit_feedback' => '填写实际效果与问题反馈',
    _ => null,
  };
}
