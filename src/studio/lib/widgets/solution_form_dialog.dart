import 'package:flutter/material.dart';

import '../models/solution.dart';

/// 登记或编辑方案草稿的表单弹窗。
class SolutionFormDialog extends StatefulWidget {
  /// 构造表单弹窗；传 existing 时为编辑草稿。
  const SolutionFormDialog({super.key, this.existing});

  /// 正在编辑的方案；新建时为 null。
  final Solution? existing;

  @override
  State<SolutionFormDialog> createState() => _SolutionFormDialogState();
}

class _SolutionFormDialogState extends State<SolutionFormDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _source = TextEditingController(
    text: widget.existing?.source ?? '',
  );
  late final _summary = TextEditingController(
    text: widget.existing?.summary ?? '',
  );
  late final _steps = TextEditingController(
    text: widget.existing?.currentVersion.steps.join('\n') ?? '',
  );
  late String _direction =
      widget.existing?.direction ?? solutionDirections.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _source.dispose();
    _summary.dispose();
    _steps.dispose();
    super.dispose();
  }

  List<String> get _parsedSteps => [
    for (final line in _steps.text.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];

  void _submit() {
    final name = widget.existing?.name ?? _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请填写方案名称');
      return;
    }
    Navigator.of(context).pop((
      name: name,
      direction: _direction,
      summary: _summary.text.trim(),
      source: _source.text.trim(),
      steps: _parsedSteps,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? '编辑草稿' : '登记新方案'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!editing) ...[
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '方案名称',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _direction,
                decoration: const InputDecoration(
                  labelText: '方向',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final direction in solutionDirections)
                    DropdownMenuItem(value: direction, child: Text(direction)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _direction = value);
                },
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _source,
              decoration: const InputDecoration(
                labelText: '来源档案位置',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _summary,
              decoration: const InputDecoration(
                labelText: '一句话解决的问题',
                border: OutlineInputBorder(),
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
        FilledButton(
          onPressed: _submit,
          child: Text(editing ? '保存草稿' : '登记为草稿'),
        ),
      ],
    );
  }
}
