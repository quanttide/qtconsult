import 'package:flutter/material.dart';

import '../models/engagement.dart';
import '../stores/workbench_store.dart';
import 'engagement_detail_screen.dart';

/// 工作台页签：按当前阶段分组列出全部 Engagement。
class EngagementListView extends StatelessWidget {
  /// 构造工作台列表。
  const EngagementListView({super.key, required this.store});

  /// 工作台台账。
  final WorkbenchStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final engagements = store.engagements;
        if (engagements.isEmpty) {
          return const Center(child: Text('还没有实施项目'));
        }
        final now = DateTime.now();
        final children = <Widget>[];
        for (final stage in EngagementStage.values) {
          final items = engagements
              .where((engagement) => engagement.stage == stage)
              .toList();
          if (items.isEmpty) continue;
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Row(
                children: [
                  Text(
                    stage.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${items.length} 个',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
          for (final engagement in items) {
            children.add(
              ListTile(
                key: ValueKey(engagement.id),
                title: Text('${engagement.solution} · ${engagement.client}'),
                subtitle: Text(
                  '${engagement.owner ?? '未指派'} · ${engagement.dueText(now)}',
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
            );
            children.add(const Divider(height: 1));
          }
        }
        return ListView(children: children);
      },
    );
  }
}
