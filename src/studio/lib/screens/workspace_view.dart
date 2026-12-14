import 'package:flutter/material.dart';

import '../interaction/work_item.dart';
import '../interaction/work_item_projection.dart';
import '../models/engagement.dart';
import '../stores/workbench_store.dart';
import '../widgets/engagement_action_runner.dart';
import '../widgets/risk_badge.dart';
import '../widgets/solution_form_dialog.dart';
import 'engagement_detail_screen.dart';
import 'solution_detail_screen.dart';

/// 工作空间的侧边导航分区。
enum WorkspaceSection {
  /// 待我处理：当前行动责任在我。
  onMe,

  /// 等待他人：当前行动责任在对方。
  waitingOnOthers,

  /// 待认领：尚未指派负责人，进入团队待认领池。
  unassigned,
}

/// 工作空间首页：从领域事实投影工作项，按工作关系组织。
class WorkspaceView extends StatefulWidget {
  /// 构造工作空间。
  const WorkspaceView({
    super.key,
    required this.store,
    required this.actor,
    this.section = WorkspaceSection.onMe,
    this.evaluatedAt,
    this.assignments = const [],
    this.dueSoonWindow = const Duration(days: 3),
  });

  /// 工作台台账。
  final WorkbenchStore store;

  /// 当前身份。
  final String actor;

  /// 当前侧边导航选中的分区。
  final WorkspaceSection section;

  /// 投影计算时间；不传时取当前时间。
  final DateTime? evaluatedAt;

  /// 显式责任指派。
  final List<ResponsibilityAssignment> assignments;

  /// 即将到期窗口。
  final Duration dueSoonWindow;

  @override
  State<WorkspaceView> createState() => _WorkspaceViewState();
}

class _WorkspaceViewState extends State<WorkspaceView> {
  RiskFlag? _riskFilter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final now = widget.evaluatedAt ?? DateTime.now();
        final allItems = projectWorkItems(
          engagements: widget.store.engagements,
          solutions: widget.store.solutions,
          assignments: widget.assignments,
        );
        final risked = evaluateWorkItemRisks(
          allItems,
          now,
          dueSoonWindow: widget.dueSoonWindow,
        );
        final workspace = workspaceForActor(risked, widget.actor);
        final riskFiltered = _riskFilter == null
            ? workspace
            : workspace
                  .where((entry) => entry.item.risks.contains(_riskFilter))
                  .toList();
        final relationship = switch (widget.section) {
          WorkspaceSection.onMe => WorkRelationship.onMe,
          WorkspaceSection.waitingOnOthers => WorkRelationship.waitingOnOthers,
          WorkspaceSection.unassigned => WorkRelationship.unassigned,
        };
        final filtered = riskFiltered
            .where((entry) => entry.relationship == relationship)
            .toList();
        final showNoPending =
            widget.section == WorkspaceSection.onMe && _riskFilter == null;
        final busyEngagementIds = {
          for (final item in allItems)
            if (item.sources.isNotEmpty &&
                item.sources.first.resourceType == ResourceType.engagement)
              item.sources.first.resourceId,
        };
        final noPending = widget.store.engagements
            .where(
              (engagement) =>
                  !busyEngagementIds.contains(engagement.id) &&
                  (engagement.owner == widget.actor ||
                      engagement.owner == null),
            )
            .toList();

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _sectionHeader(context, filtered.length),
            if (filtered.isNotEmpty) _riskFilters(context),
            if (filtered.isEmpty && !(showNoPending && noPending.isNotEmpty))
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: Text(_emptyText)),
              )
            else ...[
              for (final entry in _sorted(filtered))
                _workItemCard(context, entry.item, now),
              if (showNoPending && noPending.isNotEmpty)
                ..._noPendingSection(context, noPending),
            ],
          ],
        );
      },
    );
  }

  String get _title => switch (widget.section) {
    WorkspaceSection.onMe => '待我处理',
    WorkspaceSection.waitingOnOthers => '等待他人',
    WorkspaceSection.unassigned => '待认领',
  };

  String get _hint => switch (widget.section) {
    WorkspaceSection.onMe => '当前行动责任在你；已阻塞和已逾期的排在前面',
    WorkspaceSection.waitingOnOthers => '当前行动责任在对方，等他们推进',
    WorkspaceSection.unassigned => '尚未指派负责人，进入团队待认领池',
  };

  String get _emptyText => switch (widget.section) {
    WorkspaceSection.onMe => '当前没有待处理的工作',
    WorkspaceSection.waitingOnOthers => '没有在等他人推进的事',
    WorkspaceSection.unassigned => '没有待认领的事',
  };

  Widget _sectionHeader(BuildContext context, int count) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(_title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(width: 8),
              Text(
                '$count 件',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _hint,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _riskFilters(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            label: const Text('全部'),
            selected: _riskFilter == null,
            onSelected: (_) => setState(() => _riskFilter = null),
          ),
          ChoiceChip(
            label: const Text('已阻塞'),
            selected: _riskFilter == RiskFlag.blocked,
            onSelected: (_) => setState(() => _riskFilter = RiskFlag.blocked),
          ),
          ChoiceChip(
            label: const Text('已逾期'),
            selected: _riskFilter == RiskFlag.overdue,
            onSelected: (_) => setState(() => _riskFilter = RiskFlag.overdue),
          ),
          ChoiceChip(
            label: const Text('即将到期'),
            selected: _riskFilter == RiskFlag.dueSoon,
            onSelected: (_) => setState(() => _riskFilter = RiskFlag.dueSoon),
          ),
        ],
      ),
    );
  }

  List<ActorWorkItem> _sorted(List<ActorWorkItem> entries) {
    final sorted = [...entries];
    sorted.sort((a, b) {
      final order = _riskOrder(
        a.item.primaryRisk,
      ).compareTo(_riskOrder(b.item.primaryRisk));
      if (order != 0) return order;
      final deadlineA = a.item.deadline;
      final deadlineB = b.item.deadline;
      if (deadlineA == null && deadlineB == null) return 0;
      if (deadlineA == null) return 1;
      if (deadlineB == null) return -1;
      return deadlineA.compareTo(deadlineB);
    });
    return sorted;
  }

  Widget _workItemCard(BuildContext context, WorkItem item, DateTime now) {
    final primaryRisk = item.primaryRisk;
    final responsibility = item.responsibility;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openSource(context, item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (primaryRisk != null) RiskBadge(risk: primaryRisk),
                ],
              ),
              const SizedBox(height: 6),
              Text(item.description),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (responsibility.assignee != null)
                    Text('负责人：${responsibility.assignee}')
                  else
                    const Text('未指派'),
                  if (responsibility.waitingOn != null)
                    Text('等待：${responsibility.waitingOn}'),
                  if (item.deadline != null)
                    Text(_deadlineText(item.deadline!, now)),
                ],
              ),
              if (item.action.blockedBy.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '阻塞：${item.action.blockedBy.join('；')}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 10),
              FilledButton(
                onPressed: item.action.available
                    ? () => _runAction(context, item)
                    : null,
                child: Text(item.action.label),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _noPendingSection(
    BuildContext context,
    List<Engagement> engagements,
  ) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Row(
          children: [
            Text(
              '其他进行中（暂无待办）',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${engagements.length} 件',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      for (final engagement in engagements)
        ListTile(
          title: Text('${engagement.solution} · ${engagement.client}'),
          subtitle: Text(
            '${engagement.stage.label} · ${engagement.owner ?? '未指派'}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => EngagementDetailScreen(
                store: widget.store,
                engagementId: engagement.id,
                actor: widget.actor,
              ),
            ),
          ),
        ),
    ];
  }

  Future<void> _runAction(BuildContext context, WorkItem item) async {
    final action = item.action;
    if (!action.available || item.sources.isEmpty) return;
    final source = item.sources.first;
    final engagement = source.resourceType == ResourceType.engagement
        ? widget.store.byId(source.resourceId)
        : null;
    if (engagement != null &&
        (action.type == 'advance_stage' ||
            action.type == 'add_quote_deliverable' ||
            action.type == 'add_deliverable' ||
            action.type == 'fill_acceptance' ||
            action.type == 'submit_feedback')) {
      await runEngagementWorkAction(
        context,
        store: widget.store,
        engagement: engagement,
        item: item,
      );
      return;
    }
    final solution = source.resourceType == ResourceType.solution
        ? widget.store.solutionByName(source.resourceId)
        : null;
    if (action.type == 'add_source') {
      if (solution == null) return;
      final result =
          await showDialog<
            ({
              String name,
              String direction,
              String summary,
              String source,
              List<String> steps,
            })
          >(
            context: context,
            builder: (_) => SolutionFormDialog(existing: solution),
          );
      if (result == null) return;
      widget.store.editDraft(
        solution.name,
        source: result.source,
        summary: result.summary,
        steps: result.steps,
      );
      return;
    }
    if (action.type == 'submit_review') {
      if (solution != null) widget.store.submitReview(solution.name);
      return;
    }
    if (action.type == 'review_solution' || action.type == 'publish_version') {
      if (solution != null) await _openSolution(context, solution.name);
      return;
    }
    await _openSource(context, item);
  }

  Future<void> _openSolution(BuildContext context, String name) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SolutionDetailScreen(
          store: widget.store,
          solutionName: name,
          actor: widget.actor,
        ),
      ),
    );
  }

  Future<void> _openSource(BuildContext context, WorkItem item) async {
    if (item.sources.isEmpty) return;
    final source = item.sources.first;
    if (source.resourceType == ResourceType.engagement) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EngagementDetailScreen(
            store: widget.store,
            engagementId: source.resourceId,
            actor: widget.actor,
          ),
        ),
      );
      return;
    }
    final solutionName = source.resourceType == ResourceType.solutionVersion
        ? source.resourceId.split('@').first
        : source.resourceId;
    await _openSolution(context, solutionName);
  }

  int _riskOrder(RiskFlag? risk) {
    if (risk == RiskFlag.blocked) return 0;
    if (risk == RiskFlag.overdue) return 1;
    if (risk == RiskFlag.dueSoon) return 2;
    return 3;
  }
}

String _deadlineText(DateTime deadline, DateTime now) {
  final days = (deadline.difference(now).inHours / 24).ceil();
  if (days > 0) return '还剩 $days 天';
  if (days == 0) return '今天到期';
  return '已逾期 ${-days} 天';
}
