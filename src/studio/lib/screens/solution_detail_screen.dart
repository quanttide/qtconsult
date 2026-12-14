import 'package:flutter/material.dart';
import 'package:quanttide_consult/quanttide_consult.dart';

import '../models/engagement.dart';
import '../stores/workbench_store.dart';
import 'engagement_detail_screen.dart';

/// 方案详情：标准库契约字段、正文、验收标准、在用项目与实施反馈。
class SolutionDetailScreen extends StatelessWidget {
  /// 构造方案详情页。
  const SolutionDetailScreen({
    super.key,
    required this.store,
    required this.solutionName,
    this.actor = '林实施',
  });

  /// 工作台台账。
  final WorkbenchStore store;

  /// 方案标识（`Solution.name`）。
  final String solutionName;

  /// 当前身份。
  final String actor;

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
        final criteria = solution.criteria;
        return Scaffold(
          appBar: AppBar(title: Text(solution.title)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(solution.name)),
                  if (solution.isChild)
                    Chip(label: Text('子方案 · ${solution.parent}')),
                  Chip(label: Text('在用 ${using.length} 个')),
                ],
              ),
              if (solution.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(solution.description),
              ],
              const SizedBox(height: 24),
              _contentSection(context, solution),
              if (criteria.isNotEmpty) ...[
                const SizedBox(height: 24),
                _criteriaSection(criteria),
              ],
              const SizedBox(height: 24),
              _usingSection(context, using),
              const SizedBox(height: 24),
              _feedbackSection(context, feedbacks),
            ],
          ),
        );
      },
    );
  }

  Widget _contentSection(BuildContext context, Solution solution) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('方案正文', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SelectableText(
          solution.content.isEmpty ? '正文为空' : solution.content,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.7),
        ),
      ],
    );
  }

  Widget _criteriaSection(List<String> criteria) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('验收标准', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final item in criteria)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('· $item'),
          ),
      ],
    );
  }

  Widget _usingSection(BuildContext context, List<Engagement> using) {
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
              '${engagement.stage.label} · ${engagement.dueText(DateTime.now())}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EngagementDetailScreen(
                  store: store,
                  engagementId: engagement.id,
                  actor: actor,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _feedbackSection(
    BuildContext context,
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
}
