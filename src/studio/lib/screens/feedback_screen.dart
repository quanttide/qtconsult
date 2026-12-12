// Flutter 自带同名 Feedback，隐藏它以免与本仓的模型撞名。
import 'package:flutter/material.dart' hide Feedback;

import '../models/feedback.dart';
import '../services/provider_service.dart';

/// 实施反馈：方案落地后企业方回填的实际效果、成果链接与问题，只读。
/// 数据一律来自 provider，页面不留样例。
class FeedbackScreen extends StatefulWidget {
  /// 构造反馈页：列出全部实施反馈。
  const FeedbackScreen({super.key, required this.service});

  /// provider 读入口。
  final ProviderService service;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  late Future<List<Feedback>> _feedbacks;

  @override
  void initState() {
    super.initState();
    _feedbacks = widget.service.fetchFeedbacks();
  }

  void _reload() => setState(() => _feedbacks = widget.service.fetchFeedbacks());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('实施反馈'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: '刷新'),
        ],
      ),
      body: FutureBuilder<List<Feedback>>(
        future: _feedbacks,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _Failure(message: '${snapshot.error}', onRetry: _reload);
          }
          final feedbacks = snapshot.data!;
          if (feedbacks.isEmpty) {
            return const Center(child: Text('还没有实施反馈，等企业方回填后再看'));
          }
          return ListView.separated(
            itemCount: feedbacks.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final feedback = feedbacks[index];
              return ListTile(
                leading: const Icon(Icons.feedback_outlined),
                title: Text(
                  feedback.enterprise.isEmpty
                      ? feedback.solution
                      : '${feedback.solution} · ${feedback.enterprise}',
                ),
                subtitle: Text(
                  '${feedback.effectSummary}\n${feedback.submittedAt}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => FeedbackDetailScreen(feedback: feedback),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// 一条实施反馈的详情：效果全文、成果链接、问题反馈，只读。
class FeedbackDetailScreen extends StatelessWidget {
  /// 构造详情页：直接展示列表里取到的那一条。
  const FeedbackDetailScreen({super.key, required this.feedback});

  /// 当前反馈。
  final Feedback feedback;

  @override
  Widget build(BuildContext context) {
    final enterprise = feedback.enterprise.isEmpty ? '未填企业' : feedback.enterprise;
    return Scaffold(
      appBar: AppBar(title: Text(feedback.solution)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Field(label: '企业', child: Text(enterprise)),
          _Field(label: '提交', child: Text('${feedback.submitter} · ${feedback.submittedAt}')),
          _Field(
            label: '效果',
            child: Text(feedback.effect.isEmpty ? '未填效果说明' : feedback.effect),
          ),
          _Field(
            label: '成果链接',
            child: feedback.artifacts.isEmpty
                ? const Text('未附成果链接')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final link in feedback.artifacts) Text(link),
                    ],
                  ),
          ),
          _Field(
            label: '问题反馈',
            child: Text(feedback.issues.isEmpty ? '暂无问题反馈' : feedback.issues),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
