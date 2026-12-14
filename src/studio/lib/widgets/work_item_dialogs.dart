import 'package:flutter/material.dart';

/// 可挂载的交付物类型。
const deliverableTypes = ['文档', '仓库', '配置', '录屏', '报价单'];

/// 打开推进阶段说明弹窗，返回填写的说明。
Future<String?> showAdvanceDialog(
  BuildContext context, {
  required String nextStageLabel,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(
      title: '推进到「$nextStageLabel」',
      label: '本阶段产出或推进说明',
      actionText: '推进',
    ),
  );
}

/// 打开挂载交付物弹窗。
Future<({String name, String type, String url})?> showDeliverableDialog(
  BuildContext context, {
  String initialType = '文档',
}) {
  return showDialog<({String name, String type, String url})>(
    context: context,
    builder: (_) => _DeliverableDialog(initialType: initialType),
  );
}

/// 打开填写验收结论弹窗。
Future<({bool passed, String conclusion})?> showAcceptanceDialog(
  BuildContext context,
) {
  return showDialog<({bool passed, String conclusion})>(
    context: context,
    builder: (_) => const _AcceptanceDialog(),
  );
}

/// 打开提交实施反馈弹窗。
Future<({String effect, String issues})?> showFeedbackDialog(
  BuildContext context,
) {
  return showDialog<({String effect, String issues})>(
    context: context,
    builder: (_) => const _FeedbackDialog(),
  );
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
  const _DeliverableDialog({required this.initialType});

  final String initialType;

  @override
  State<_DeliverableDialog> createState() => _DeliverableDialogState();
}

class _DeliverableDialogState extends State<_DeliverableDialog> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  late String _type = deliverableTypes.contains(widget.initialType)
      ? widget.initialType
      : deliverableTypes.first;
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
                for (final type in deliverableTypes)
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
