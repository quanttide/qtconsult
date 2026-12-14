import 'package:flutter/material.dart';

import '../interaction/engagement_work_context.dart';
import '../models/engagement.dart';
import '../models/solution.dart';
import '../stores/workbench_store.dart';
import '../widgets/engagement_action_runner.dart';
import '../widgets/risk_badge.dart';
import '../widgets/work_item_dialogs.dart';
import 'solution_detail_screen.dart';

/// Engagement 工作上下文：当前工作、工作记录与方案依据。
class EngagementDetailScreen extends StatelessWidget {
  /// 构造详情页。
  const EngagementDetailScreen({
    super.key,
    required this.store,
    required this.engagementId,
    this.actor = '林实施',
    this.evaluatedAt,
  });

  /// 工作台台账。
  final WorkbenchStore store;

  /// 当前 Engagement 标识。
  final String engagementId;

  /// 当前身份。
  final String actor;

  /// 投影计算时间；不传时取当前时间。
  final DateTime? evaluatedAt;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final engagement = store.byId(engagementId);
        if (engagement == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('这条实施不存在了')),
          );
        }
        final solution = store.solutionByName(engagement.solution);
        final now = evaluatedAt ?? DateTime.now();
        final work = buildEngagementWorkContext(
          engagement: engagement,
          solution: solution,
          actor: actor,
          evaluatedAt: now,
        );
        final currentActionType = work.item?.action.type;
        return Scaffold(
          appBar: AppBar(
            title: Text('${engagement.solution} · ${engagement.client}'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _currentWorkCard(context, engagement, work, now),
              const SizedBox(height: 16),
              _overview(context, engagement, work, now),
              const SizedBox(height: 28),
              _sectionTitle(context, '工作记录'),
              const SizedBox(height: 12),
              _stepsSection(engagement),
              const SizedBox(height: 20),
              _deliverablesSection(context, engagement, currentActionType),
              if (engagement.stage.index >=
                  EngagementStage.acceptance.index) ...[
                const SizedBox(height: 20),
                _acceptanceSection(context, engagement, currentActionType),
              ],
              if (engagement.accepted) ...[
                const SizedBox(height: 20),
                _feedbackSection(context, engagement, currentActionType),
              ],
              const SizedBox(height: 28),
              _sectionTitle(context, '方案依据'),
              const SizedBox(height: 12),
              _solutionBasis(context, engagement, solution),
              const SizedBox(height: 28),
              _managementSection(context, engagement, work),
            ],
          ),
        );
      },
    );
  }

  Widget _currentWorkCard(
    BuildContext context,
    Engagement engagement,
    EngagementWorkContext work,
    DateTime now,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final item = work.item;
    final responsibility = item?.responsibility;
    final primaryRisk = item?.primaryRisk;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '当前工作',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  '$actor · ${work.role.label}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    work.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (primaryRisk != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: RiskBadge(risk: primaryRisk),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(work.description),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (responsibility != null)
                  Text(
                    responsibility.assignee == null
                        ? '负责人：未指派'
                        : '负责人：${responsibility.assignee}',
                  ),
                if (responsibility?.waitingOn != null)
                  Text('等待：${responsibility!.waitingOn}'),
                if (responsibility != null &&
                    responsibility.participants.isNotEmpty)
                  Text('参与：${responsibility.participants.join('、')}'),
                if (item?.deadline != null)
                  Text('截止：${_deadlineText(item!.deadline!, now)}'),
              ],
            ),
            if (work.completion != null) ...[
              const SizedBox(height: 10),
              Text(
                '完成条件：${work.completion}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (item != null && item.action.blockedBy.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '阻塞：${item.action.blockedBy.join('；')}',
                style: TextStyle(color: scheme.error),
              ),
            ],
            if (work.actionLabel != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: work.canAct
                    ? () => _runPrimaryAction(context, engagement, work)
                    : null,
                child: Text(work.actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    Engagement engagement,
    EngagementWorkContext work,
    DateTime now,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('当前阶段：${engagement.stage.label}'),
            if (work.item == null) Text('负责人：${engagement.owner ?? '未指派'}'),
            if (work.item == null) Text('截止：${engagement.dueText(now)}'),
          ],
        ),
        const SizedBox(height: 10),
        _StageBar(current: engagement.stage),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }

  Widget _stepsSection(Engagement engagement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '实施步骤 ${engagement.doneSteps}/${engagement.steps.length}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (engagement.steps.isNotEmpty) ...[
              const SizedBox(width: 12),
              Expanded(
                child: LinearProgressIndicator(
                  value: engagement.doneSteps / engagement.steps.length,
                  minHeight: 6,
                ),
              ),
            ],
          ],
        ),
        if (engagement.steps.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有步骤'),
          ),
        for (final step in engagement.steps)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
            value: step.done,
            title: Text(step.text),
            onChanged: (_) => store.toggleStep(engagement.id, step.id),
          ),
      ],
    );
  }

  Widget _deliverablesSection(
    BuildContext context,
    Engagement engagement,
    String? currentActionType,
  ) {
    final canAdd =
        currentActionType != 'add_deliverable' &&
        currentActionType != 'add_quote_deliverable';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('交付物', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (canAdd)
              TextButton.icon(
                onPressed: () => _addDeliverable(context, engagement),
                icon: const Icon(Icons.add),
                label: const Text('挂载'),
              ),
          ],
        ),
        if (engagement.deliverables.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有交付物'),
          ),
        for (final deliverable in engagement.deliverables)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(deliverable.name),
            subtitle: deliverable.url.isEmpty ? null : Text(deliverable.url),
            trailing: Text(deliverable.type),
          ),
      ],
    );
  }

  Widget _acceptanceSection(
    BuildContext context,
    Engagement engagement,
    String? currentActionType,
  ) {
    final latest = engagement.acceptances.isEmpty
        ? null
        : engagement.acceptances.last;
    final hasDeliverables = engagement.deliverables.isNotEmpty;
    final canFill = hasDeliverables && currentActionType != 'fill_acceptance';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('验收', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (canFill)
              TextButton.icon(
                onPressed: () => _addAcceptance(context, engagement),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('填写验收'),
              ),
          ],
        ),
        if (!hasDeliverables)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('先挂载交付物，才能验收'),
          ),
        if (latest == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有验收记录'),
          )
        else
          for (final acceptance in engagement.acceptances.reversed)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      acceptance.passed ? '通过' : '未通过',
                      style: TextStyle(
                        color: acceptance.passed
                            ? Colors.green[700]
                            : Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(acceptance.conclusion),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _feedbackSection(
    BuildContext context,
    Engagement engagement,
    String? currentActionType,
  ) {
    final canSubmit = currentActionType != 'submit_feedback';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('实施反馈', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (canSubmit)
              TextButton.icon(
                onPressed: () => _addFeedback(context, engagement),
                icon: const Icon(Icons.add_comment_outlined),
                label: const Text('提交反馈'),
              ),
          ],
        ),
        if (engagement.feedbacks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('验收已通过，提交实施反馈后进入沉淀'),
          ),
        for (final feedback in engagement.feedbacks.reversed)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(feedback.effect),
                  if (feedback.issues.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '问题：${feedback.issues}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _solutionBasis(
    BuildContext context,
    Engagement engagement,
    Solution? solution,
  ) {
    if (solution == null) {
      return Text(
        '找不到方案「${engagement.solution}」',
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      );
    }
    final locked = solution.versionOf(engagement.solutionVersion);
    final current = solution.currentVersion.version;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Chip(label: Text(solution.name)),
            Chip(label: Text('方案版本 ${engagement.solutionVersion}')),
            if (current != engagement.solutionVersion)
              Chip(label: Text('当前已发 $current')),
            TextButton(
              onPressed: () => _openSolution(context, solution.name),
              child: const Text('查看方案'),
            ),
          ],
        ),
        if (locked.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '版本说明：${locked.note}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (solution.summary.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(solution.summary),
        ],
        if (locked.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('方案步骤', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          for (var i = 0; i < locked.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${i + 1}. ${locked.steps[i]}'),
            ),
        ],
      ],
    );
  }

  Widget _managementSection(
    BuildContext context,
    Engagement engagement,
    EngagementWorkContext work,
  ) {
    if (work.role != EngagementViewerRole.fde &&
        work.role != EngagementViewerRole.unassigned) {
      return const SizedBox.shrink();
    }
    final next = engagement.stage.next;
    final block = engagement.advanceBlock;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(top: 4, bottom: 8),
      title: const Text('阶段管理'),
      subtitle: Text(next == null ? '当前已是最终阶段' : '手动推进到「${next.label}」'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: engagement.canAdvance
                ? () => _advance(context, engagement)
                : null,
            child: Text(next == null ? '已到最终阶段' : '推进到「${next.label}」'),
          ),
        ),
        if (block != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              block,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }

  Future<void> _runPrimaryAction(
    BuildContext context,
    Engagement engagement,
    EngagementWorkContext work,
  ) async {
    if (!work.canAct) return;
    if (work.actionKind == EngagementContextAction.openSolution) {
      await _openSolution(context, engagement.solution);
      return;
    }
    final item = work.item;
    if (item == null) return;
    await runEngagementWorkAction(
      context,
      store: store,
      engagement: engagement,
      item: item,
    );
  }

  Future<void> _openSolution(BuildContext context, String name) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SolutionDetailScreen(
          store: store,
          solutionName: name,
          actor: actor,
        ),
      ),
    );
  }

  Future<void> _advance(BuildContext context, Engagement engagement) async {
    final next = engagement.stage.next;
    if (next == null) return;
    final note = await showAdvanceDialog(context, nextStageLabel: next.label);
    if (note == null) return;
    store.advance(engagement.id, note: note);
  }

  Future<void> _addDeliverable(
    BuildContext context,
    Engagement engagement,
  ) async {
    final result = await showDeliverableDialog(context);
    if (result == null) return;
    store.addDeliverable(
      engagement.id,
      name: result.name,
      type: result.type,
      url: result.url,
    );
  }

  Future<void> _addAcceptance(
    BuildContext context,
    Engagement engagement,
  ) async {
    final result = await showAcceptanceDialog(context);
    if (result == null) return;
    store.submitAcceptance(
      engagement.id,
      passed: result.passed,
      conclusion: result.conclusion,
    );
  }

  Future<void> _addFeedback(BuildContext context, Engagement engagement) async {
    final result = await showFeedbackDialog(context);
    if (result == null) return;
    store.submitFeedback(
      engagement.id,
      effect: result.effect,
      issues: result.issues,
    );
  }
}

class _StageBar extends StatelessWidget {
  const _StageBar({required this.current});

  final EngagementStage current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final stage in EngagementStage.values)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: stage == current
                  ? scheme.primary
                  : stage.index < current.index
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              stage.label,
              style: TextStyle(
                color: stage == current
                    ? scheme.onPrimary
                    : stage.index < current.index
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

String _deadlineText(DateTime deadline, DateTime now) {
  final days = (deadline.difference(now).inHours / 24).ceil();
  if (days > 0) return '还剩 $days 天';
  if (days == 0) return '今天到期';
  return '已逾期 ${-days} 天';
}
