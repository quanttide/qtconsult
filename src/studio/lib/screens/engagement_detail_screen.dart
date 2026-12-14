import 'package:flutter/material.dart';

import '../models/engagement.dart';
import '../stores/workbench_store.dart';
import 'solution_detail_screen.dart';

const _deliverableTypes = ['文档', '仓库', '配置', '录屏', '报价单'];

/// 一条 Engagement 的主线详情：阶段推进、步骤、交付物、验收、反馈。
class EngagementDetailScreen extends StatelessWidget {
  /// 构造详情页。
  const EngagementDetailScreen({
    super.key,
    required this.store,
    required this.engagementId,
  });

  /// 工作台台账。
  final WorkbenchStore store;

  /// 当前 Engagement 标识。
  final String engagementId;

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
        return Scaffold(
          appBar: AppBar(
            title: Text('${engagement.solution} · ${engagement.client}'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StageBar(current: engagement.stage),
              const SizedBox(height: 8),
              _solutionMeta(context, engagement),
              const SizedBox(height: 20),
              _stageActions(context, engagement),
              const SizedBox(height: 24),
              _stepsSection(engagement),
              const SizedBox(height: 24),
              _deliverablesSection(context, engagement),
              if (engagement.stage.index >=
                  EngagementStage.acceptance.index) ...[
                const SizedBox(height: 24),
                _acceptanceSection(context, engagement),
              ],
              if (engagement.accepted) ...[
                const SizedBox(height: 24),
                _feedbackSection(context, engagement),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _solutionMeta(BuildContext context, Engagement engagement) {
    final solution = store.solutionByName(engagement.solution);
    final current = solution?.currentVersion.version;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Chip(label: Text('方案版本 ${engagement.solutionVersion}')),
        if (current != null && current != engagement.solutionVersion)
          Chip(label: Text('当前已发 $current')),
        TextButton(
          onPressed: solution == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SolutionDetailScreen(
                      store: store,
                      solutionName: engagement.solution,
                    ),
                  ),
                ),
          child: const Text('查看方案'),
        ),
      ],
    );
  }

  Widget _stageActions(BuildContext context, Engagement engagement) {
    final next = engagement.stage.next;
    final block = engagement.advanceBlock;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '当前阶段：${engagement.stage.label}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: engagement.canAdvance
              ? () => _advance(context, engagement)
              : null,
          child: Text(next == null ? '已到最终阶段' : '推进到「${next.label}」'),
        ),
        if (block != null) ...[
          const SizedBox(height: 8),
          Text(
            block,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _stepsSection(Engagement engagement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '步骤 ${engagement.doneSteps}/${engagement.steps.length}',
          style: const TextStyle(fontWeight: FontWeight.w600),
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

  Widget _deliverablesSection(BuildContext context, Engagement engagement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('交付物', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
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

  Widget _acceptanceSection(BuildContext context, Engagement engagement) {
    final latest = engagement.acceptances.isEmpty
        ? null
        : engagement.acceptances.last;
    final hasDeliverables = engagement.deliverables.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('验收', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton.icon(
              onPressed: hasDeliverables
                  ? () => _addAcceptance(context, engagement)
                  : null,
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
        if (latest != null)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latest.passed ? '通过' : '未通过',
                    style: TextStyle(
                      color: latest.passed
                          ? Colors.green[700]
                          : Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(latest.conclusion),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _feedbackSection(BuildContext context, Engagement engagement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('实施反馈', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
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

  Future<void> _advance(BuildContext context, Engagement engagement) async {
    final next = engagement.stage.next;
    if (next == null) return;
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(
        title: '推进到「${next.label}」',
        label: '本阶段产出或推进说明',
        actionText: '推进',
      ),
    );
    if (note == null) return;
    store.advance(engagement.id, note: note);
  }

  Future<void> _addDeliverable(
    BuildContext context,
    Engagement engagement,
  ) async {
    final result = await showDialog<({String name, String type, String url})>(
      context: context,
      builder: (_) => const _DeliverableDialog(),
    );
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
    final result = await showDialog<({bool passed, String conclusion})>(
      context: context,
      builder: (_) => const _AcceptanceDialog(),
    );
    if (result == null) return;
    store.submitAcceptance(
      engagement.id,
      passed: result.passed,
      conclusion: result.conclusion,
    );
  }

  Future<void> _addFeedback(BuildContext context, Engagement engagement) async {
    final result = await showDialog<({String effect, String issues})>(
      context: context,
      builder: (_) => const _FeedbackDialog(),
    );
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

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.actionText,
  });

  final String title;
  final String label;
  final String actionText;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = '请填写${widget.label}');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.actionText)),
      ],
    );
  }
}

class _DeliverableDialog extends StatefulWidget {
  const _DeliverableDialog();

  @override
  State<_DeliverableDialog> createState() => _DeliverableDialogState();
}

class _DeliverableDialogState extends State<_DeliverableDialog> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  String _type = _deliverableTypes.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请填写交付物名称');
      return;
    }
    Navigator.of(context).pop((name: name, type: _type, url: _url.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('挂载交付物'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: '名称',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: '类型',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final type in _deliverableTypes)
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _type = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _url,
              decoration: const InputDecoration(
                labelText: '链接',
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
        FilledButton(onPressed: _submit, child: const Text('挂载')),
      ],
    );
  }
}

class _AcceptanceDialog extends StatefulWidget {
  const _AcceptanceDialog();

  @override
  State<_AcceptanceDialog> createState() => _AcceptanceDialogState();
}

class _AcceptanceDialogState extends State<_AcceptanceDialog> {
  final _conclusion = TextEditingController();
  bool _passed = true;
  String? _error;

  @override
  void dispose() {
    _conclusion.dispose();
    super.dispose();
  }

  void _submit() {
    final conclusion = _conclusion.text.trim();
    if (conclusion.isEmpty) {
      setState(() => _error = '请填写验收结论');
      return;
    }
    Navigator.of(context).pop((passed: _passed, conclusion: conclusion));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('填写验收'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('通过')),
                ButtonSegment(value: false, label: Text('未通过')),
              ],
              selected: {_passed},
              onSelectionChanged: (selection) =>
                  setState(() => _passed = selection.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _conclusion,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: '验收结论',
                errorText: _error,
                border: const OutlineInputBorder(),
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
        FilledButton(onPressed: _submit, child: const Text('提交')),
      ],
    );
  }
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _effect = TextEditingController();
  final _issues = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _effect.dispose();
    _issues.dispose();
    super.dispose();
  }

  void _submit() {
    final effect = _effect.text.trim();
    if (effect.isEmpty) {
      setState(() => _error = '请填写实际效果');
      return;
    }
    Navigator.of(context).pop((effect: effect, issues: _issues.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('提交实施反馈'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _effect,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: '实际效果',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _issues,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '问题反馈（选填）',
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
        FilledButton(onPressed: _submit, child: const Text('提交')),
      ],
    );
  }
}
