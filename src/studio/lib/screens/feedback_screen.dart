// Flutter 自带同名 Feedback，隐藏它以免与本仓的模型撞名。
import 'package:flutter/material.dart' hide Feedback;

import '../models/claim.dart';
import '../models/feedback.dart';
import '../services/provider_service.dart';

/// 实施反馈：方案落地后企业方回填的实际效果、成果链接与问题。
/// 数据一律来自 provider，页面不留样例；提交入口在本页右下角。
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

  void _reload() => setState(() {
        _feedbacks = widget.service.fetchFeedbacks();
      });

  /// 开提交表单；提交成功才刷新，取消返回不动列表。
  Future<void> _openForm() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => FeedbackFormScreen(service: widget.service),
      ),
    );
    if (created == true) _reload();
  }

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
            padding: const EdgeInsets.only(bottom: 88),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('提交反馈'),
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

/// 提交一条实施反馈：方案、企业、实际效果、成果链接与问题。
///
/// 方案从 provider 的 `/solutions` 拉下拉，取不到时降级为手填；
/// 提交人与提交时间由服务端按身份云盖章，表单不填。
class FeedbackFormScreen extends StatefulWidget {
  /// 构造提交表单。
  const FeedbackFormScreen({super.key, required this.service});

  /// provider 读写入口。
  final ProviderService service;

  @override
  State<FeedbackFormScreen> createState() => _FeedbackFormScreenState();
}

class _FeedbackFormScreenState extends State<FeedbackFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _enterprise = TextEditingController();
  final _effect = TextEditingController();
  final _artifacts = TextEditingController();
  final _issues = TextEditingController();
  final _typedSolution = TextEditingController();

  late Future<List<Solution>> _solutions;
  String? _picked;
  bool _submitting = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _solutions = widget.service.fetchSolutions();
  }

  @override
  void dispose() {
    _enterprise.dispose();
    _effect.dispose();
    _artifacts.dispose();
    _issues.dispose();
    _typedSolution.dispose();
    super.dispose();
  }

  /// 成果链接一行一个，空行不带走。
  List<String> get _links => [
        for (final line in _artifacts.text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ];

  Future<void> _submit() async {
    setState(() => _error = '');
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await widget.service.submitFeedback(
        solution: _picked ?? _typedSolution.text.trim(),
        enterprise: _enterprise.text.trim(),
        effect: _effect.text.trim(),
        artifacts: _links,
        issues: _issues.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('提交实施反馈')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<List<Solution>>(
              future: _solutions,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const _Hint(text: '正在取方案清单…');
                }
                final solutions = snapshot.data ?? const <Solution>[];
                if (snapshot.hasError || solutions.isEmpty) {
                  return TextFormField(
                    controller: _typedSolution,
                    decoration: const InputDecoration(
                      labelText: '方案',
                      helperText: '方案清单没取到，请手填方案名（如 vibe-working）',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? '请填方案名' : null,
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: _picked,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '方案',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final solution in solutions)
                      DropdownMenuItem(
                        value: solution.name,
                        child: Text(
                          solution.title.isEmpty ? solution.name : solution.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _picked = value),
                  validator: (value) =>
                      (value ?? '').isEmpty ? '请选择一个方案' : null,
                );
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _enterprise,
              decoration: const InputDecoration(
                labelText: '企业（选填）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _effect,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: '实际效果',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? '请填实际效果' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _artifacts,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: '成果文档链接（选填）',
                helperText: '一行一个链接，空行会自动丢掉',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _issues,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: '问题反馈（选填）',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error.isNotEmpty) ...[
                Text(
                  _error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? '提交中…' : '提交'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text),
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
