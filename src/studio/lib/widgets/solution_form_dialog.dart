import 'package:flutter/material.dart';
import 'package:quanttide_consult/quanttide_consult.dart';

/// 登记新方案的表单弹窗：字段按标准库 `Solution` 契约。
class SolutionFormDialog extends StatefulWidget {
  /// 构造表单弹窗。
  const SolutionFormDialog({super.key});

  @override
  State<SolutionFormDialog> createState() => _SolutionFormDialogState();
}

class _SolutionFormDialogState extends State<SolutionFormDialog> {
  final _name = TextEditingController();
  final _parent = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _content = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _parent.dispose();
    _title.dispose();
    _description.dispose();
    _content.dispose();
    super.dispose();
  }

  void _submit() {
    final parent = _parent.text.trim();
    final solution = Solution(
      id: '',
      name: _name.text.trim(),
      parent: parent.isEmpty ? null : parent,
      title: _title.text.trim(),
      description: _description.text.trim(),
      content: _content.text,
    );
    try {
      solution.validateForCreate();
    } on ValidationError catch (error) {
      setState(() => _error = _messageOf(error));
      return;
    }
    Navigator.of(context).pop(solution);
  }

  String _messageOf(ValidationError error) {
    return switch (error.message) {
      'name is required' => '请填写方案标识',
      'title is required' => '请填写标题',
      'content is required' => '请填写正文',
      'name must start with parent + "-"' => '子方案标识要以「父方案-」开头',
      'id must be a UUID' => 'id 必须是 UUID',
      _ => '$error',
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('登记新方案'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '方案标识（name）',
                hintText: '顶层用目录名，子方案用 {parent}-{child}',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _parent,
              decoration: const InputDecoration(
                labelText: '父方案（可选）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: '标题',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: '一句话说明',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _content,
              minLines: 4,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: '正文（Markdown）',
                hintText: '按困境、原因、处方、反馈四段组织',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('登记')),
      ],
    );
  }
}
