import 'package:flutter/material.dart';

import '../stores/engagement_store.dart';
import '../models/engagement.dart';
import 'engagement_detail_screen.dart';

/// Engagement 工作台首页：按当前阶段分组列出全部实施。
class EngagementListScreen extends StatelessWidget {
  /// 构造工作台首页。
  const EngagementListScreen({super.key, required this.store});

  /// Engagement 台账。
  final EngagementStore store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Engagement 工作台')),
      body: ListenableBuilder(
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
      ),
    );
  }
}
