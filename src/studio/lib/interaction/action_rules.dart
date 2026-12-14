import '../models/engagement.dart';
import '../models/solution.dart';
import 'work_item.dart';

/// 一条动作规则：动作类型、界面名称与对应领域命令。
class ActionRule {
  /// 构造动作规则。
  const ActionRule({
    required this.id,
    required this.resourceType,
    required this.actionType,
    required this.label,
    required this.command,
  });

  /// 规则标识。
  final String id;

  /// 规则作用的领域资源类型。
  final ResourceType resourceType;

  /// 动作类型。
  final String actionType;

  /// 动作的界面名称。
  final String label;

  /// 对应的领域命令名称。
  final String command;
}

/// Engagement 与 Solution 的动作规则目录。
const actionRules = <ActionRule>[
  ActionRule(
    id: 'engagement.advance_stage',
    resourceType: ResourceType.engagement,
    actionType: 'advance_stage',
    label: '推进阶段',
    command: 'AdvanceEngagement',
  ),
  ActionRule(
    id: 'engagement.add_quote_deliverable',
    resourceType: ResourceType.engagement,
    actionType: 'add_quote_deliverable',
    label: '挂载报价单',
    command: 'AddDeliverable',
  ),
  ActionRule(
    id: 'engagement.add_deliverable',
    resourceType: ResourceType.engagement,
    actionType: 'add_deliverable',
    label: '挂载交付物',
    command: 'AddDeliverable',
  ),
  ActionRule(
    id: 'engagement.fill_acceptance',
    resourceType: ResourceType.engagement,
    actionType: 'fill_acceptance',
    label: '填写验收结论',
    command: 'SubmitAcceptance',
  ),
  ActionRule(
    id: 'engagement.submit_feedback',
    resourceType: ResourceType.engagement,
    actionType: 'submit_feedback',
    label: '提交实施反馈',
    command: 'SubmitFeedback',
  ),
  ActionRule(
    id: 'solution.add_source',
    resourceType: ResourceType.solution,
    actionType: 'add_source',
    label: '补来源档案',
    command: 'EditSolutionDraft',
  ),
  ActionRule(
    id: 'solution.submit_review',
    resourceType: ResourceType.solution,
    actionType: 'submit_review',
    label: '提交评审',
    command: 'SubmitSolutionReview',
  ),
  ActionRule(
    id: 'solution.review',
    resourceType: ResourceType.solution,
    actionType: 'review_solution',
    label: '评审方案',
    command: 'ReviewSolution',
  ),
  ActionRule(
    id: 'solution.publish_version',
    resourceType: ResourceType.solution,
    actionType: 'publish_version',
    label: '发布新版本',
    command: 'PublishSolutionVersion',
  ),
];

/// 按规则标识查找动作规则。
ActionRule actionRuleById(String id) =>
    actionRules.firstWhere((rule) => rule.id == id);

/// 判断一条动作在当前领域事实下是否可执行，返回阻断原因。
List<String> blockersForAction({
  required String ruleId,
  Engagement? engagement,
  Solution? solution,
}) {
  switch (ruleId) {
    case 'engagement.advance_stage':
      if (engagement == null) return const ['实施不存在'];
      if (engagement.stage.next == null) return const ['已到最终阶段'];
      final block = engagement.advanceBlock;
      return block == null ? const [] : [block];
    case 'engagement.add_quote_deliverable':
    case 'engagement.add_deliverable':
    case 'solution.add_source':
      return const [];
    case 'engagement.fill_acceptance':
      if (engagement == null) return const ['实施不存在'];
      if (engagement.stage.index < EngagementStage.acceptance.index) {
        return const ['尚未进入验收'];
      }
      if (engagement.deliverables.isEmpty) return const ['缺少交付物'];
      return const [];
    case 'engagement.submit_feedback':
      if (engagement == null) return const ['实施不存在'];
      if (!engagement.accepted) return const ['验收尚未通过'];
      return const [];
    case 'solution.submit_review':
      if (solution == null) return const ['方案不存在'];
      if (solution.status != SolutionStatus.draft) return const ['当前状态不是草稿'];
      if (!solution.hasSource) return const ['来源未登记'];
      return const [];
    case 'solution.review':
      if (solution == null) return const ['方案不存在'];
      if (solution.status != SolutionStatus.review) {
        return const ['当前状态不是待评审'];
      }
      return const [];
    case 'solution.publish_version':
      if (solution == null) return const ['方案不存在'];
      if (solution.status != SolutionStatus.listed) {
        return const ['只有已上架方案可以发布新版本'];
      }
      return const [];
    default:
      return const [];
  }
}
