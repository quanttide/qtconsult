import 'package:flutter/material.dart';

import '../models/engagement.dart';
import '../models/solution.dart';
import '../stores/workbench_store.dart';
import '../widgets/solution_form_dialog.dart';
import 'engagement_detail_screen.dart';

/// 方案详情：内容、版本历史、管理动作、在用项目与实施反馈。
class SolutionDetailScreen extends StatelessWidget {
  /// 构造方案详情页。
  const SolutionDetailScreen({
    super.key,
    required this.store,
    required this.solutionName,
  });

  /// 工作台台账。
  final WorkbenchStore store;

  /// 方案名称。
  final String solutionName;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final solution = store.solutionByName(solutionName);
        if (solution == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('这个方案不存在了')),
          );
        }
        final using = store.engagementsForSolution(solution.name);
        final feedbacks = store.feedbacksForSolution(solution.name);
        return Scaffold(
          appBar: AppBar(title: Text(solution.name)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(solution.status.label)),
                  Chip(label: Text(solution.direction)),
                  Chip(label: Text('当前 ${solution.currentVersion.version}')),
                  Chip(label: Text('在用 ${using.length} 个')),
                ],
              ),
              const SizedBox(height: 12),
              if (solution.hasSource)
                Text(
                  '来源：${solution.source}',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                Text(
                  '来源档案未登记',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 16),
              _actions(context, solution),
              const SizedBox(height: 24),
              _contentSection(context, solution),
              const SizedBox(height: 24),
              _versionsSection(context, solution),
              const SizedBox(height: 24),
              _usingSection(context, solution, using),
              const SizedBox(height: 24),
              _feedbackSection(context, solution, feedbacks),
            ],
          ),
        );
      },
    );
  }

  Widget _actions(BuildContext context, Solution solution) {
    final buttons = <Widget>[];
    if (solution.status == SolutionStatus.draft) {
      buttons.add(
        FilledButton(
          onPressed: () => _editDraft(context, solution),
          child: const Text('编辑草稿'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: solution.hasSource
              ? () => store.submitReview(solution.name)
              : null,
          child: const Text('提交评审'),
        ),
      );
    } else if (solution.status == SolutionStatus.review) {
      buttons.add(
        FilledButton(
          onPressed: () => _approve(context, solution),
          child: const Text('评审通过并上架'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: () => store.rejectSolution(solution.name),
          child: const Text('打回草稿'),
        ),
      );
    } else if (solution.status == SolutionStatus.listed) {
      buttons.add(
        FilledButton(
          onPressed: () => _publishVersion(context, solution),
          child: const Text('发布新版本'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: () => store.offlineSolution(solution.name),
          child: const Text('下架'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: () => store.deprecateSolution(solution.name),
          child: const Text('废弃'),
        ),
      );
    } else if (solution.status == SolutionStatus.offline) {
      buttons.add(
        FilledButton(
          onPressed: () => store.relistSolution(solution.name),
          child: const Text('重新上架'),
        ),
      );
      buttons.add(
        OutlinedButton(
          onPressed: () => store.deprecateSolution(solution.name),
          child: const Text('废弃'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (buttons.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: buttons),
        if (solution.status == SolutionStatus.draft && !solution.hasSource)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '无来源的方案不能提交评审，先在「编辑草稿」补来源档案位置',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (solution.status == SolutionStatus.deprecated)
          const Text('已废弃是终态，不能再上架或改内容'),
      ],
    );
  }

  Widget _contentSection(BuildContext context, Solution solution) {
    final steps = solution.currentVersion.steps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('方案内容', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(solution.summary.isEmpty ? '还没有一句话说明' : solution.summary),
        const SizedBox(height: 8),
        if (steps.isEmpty)
          const Text('当前版本还没有步骤')
        else
          for (var i = 0; i < steps.length; i++) Text('${i + 1}. ${steps[i]}'),
      ],
    );
  }

  Widget _versionsSection(BuildContext context, Solution solution) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('版本历史', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final version in solution.versions.reversed)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        version.version,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (version.version ==
                          solution.currentVersion.version) ...[
                        const SizedBox(width: 8),
                        const Text('当前'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(version.note),
                  const SizedBox(height: 4),
                  Text(
                    '${version.by} · '
                    '${version.reviewer == null ? '未评审' : '评审 ${version.reviewer}'} · '
                    '${version.publishedAt == null ? '未上架' : '已上架'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (version.steps.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      title: Text(
                        '步骤 ${version.steps.length} 条',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      children: [
                        for (var i = 0; i < version.steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('${i + 1}. ${version.steps[i]}'),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _usingSection(
    BuildContext context,
    Solution solution,
    List<Engagement> using,
  ) {
    final currentVersion = solution.currentVersion.version;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('在用项目', style: TextStyle(fontWeight: FontWeight.w600)),
        if (using.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有实施项目引用这个方案'),
          ),
        for (final engagement in using)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${engagement.client} · ${engagement.id}'),
            subtitle: Text(
              '锁定 ${engagement.solutionVersion}'
              '${engagement.solutionVersion == currentVersion ? '' : '（当前 $currentVersion）'} · '
              '${engagement.stage.label} · ${engagement.dueText(DateTime.now())}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EngagementDetailScreen(
                  store: store,
                  engagementId: engagement.id,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _feedbackSection(
    BuildContext context,
    Solution solution,
    List<({Engagement engagement, EngagementFeedback feedback})> feedbacks,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('实施反馈', style: TextStyle(fontWeight: FontWeight.w600)),
        if (feedbacks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有实施反馈'),
          ),
        for (final row in feedbacks)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${row.engagement.id} · ${row.engagement.client}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(row.feedback.effect),
                  if (row.feedback.issues.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '问题：${row.feedback.issues}',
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

  Future<void> _editDraft(BuildContext context, Solution solution) async {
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
    store.editDraft(
      solution.name,
      source: result.source,
      summary: result.summary,
      steps: result.steps,
    );
  }

  Future<void> _approve(BuildContext context, Solution solution) async {
    final reviewer = await showDialog<String>(
      context: context,
      builder: (_) => const _ReviewDialog(),
    );
    if (reviewer == null) return;
    store.approveSolution(solution.name, reviewer: reviewer);
  }

  Future<void> _publishVersion(BuildContext context, Solution solution) async {
    final result = await showDialog<({String note, List<String> steps})>(
      context: context,
      builder: (_) => _PublishVersionDialog(
        nextVersion: solution.nextVersion,
        initialSteps: solution.currentVersion.steps,
      ),
    );
    if (result == null) return;
    store.publishVersion(solution.name, note: result.note, steps: result.steps);
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog();

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _reviewer = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reviewer.dispose();
    super.dispose();
  }

  void _submit() {
    final reviewer = _reviewer.text.trim();
    if (reviewer.isEmpty) {
      setState(() => _error = '请填写评审人');
      return;
    }
    Navigator.of(context).pop(reviewer);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('评审通过并上架'),
      content: TextField(
        controller: _reviewer,
        autofocus: true,
        decoration: InputDecoration(
          labelText: '评审人',
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('通过并上架')),
      ],
    );
  }
}

class _PublishVersionDialog extends StatefulWidget {
  const _PublishVersionDialog({
    required this.nextVersion,
    required this.initialSteps,
  });

  final String nextVersion;
  final List<String> initialSteps;

  @override
  State<_PublishVersionDialog> createState() => _PublishVersionDialogState();
}

class _PublishVersionDialogState extends State<_PublishVersionDialog> {
  final _note = TextEditingController();
  late final _steps = TextEditingController(
    text: widget.initialSteps.join('\n'),
  );
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    _steps.dispose();
    super.dispose();
  }

  void _submit() {
    final note = _note.text.trim();
    if (note.isEmpty) {
      setState(() => _error = '请填写变更说明');
      return;
    }
    final steps = [
      for (final line in _steps.text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    Navigator.of(context).pop((note: note, steps: steps));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('发布新版本 ${widget.nextVersion}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _note,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: '变更说明',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _steps,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: '步骤清单（每行一条）',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('发布')),
      ],
    );
  }
}
