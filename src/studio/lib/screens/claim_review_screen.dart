import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../services/provider_service.dart';

/// 复核页：逐条看企业自判，可以改判；改判追加留痕，不覆盖企业原来的判定。
class ClaimReviewScreen extends StatefulWidget {
  /// 复核页：逐条看企业自判，可以改判；改判追加留痕。
  const ClaimReviewScreen({
    super.key,
    required this.service,
    required this.claim,
    required this.solution,
  });

  /// provider 读写入口。
  final ProviderService service;

  /// 当前认领记录。
  final Claim claim;

  /// 对应方案契约。
  final Solution solution;

  @override
  State<ClaimReviewScreen> createState() => _ClaimReviewScreenState();
}

class _ClaimReviewScreenState extends State<ClaimReviewScreen> {
  late Claim _claim = widget.claim;
  final _reviewer = TextEditingController();
  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _reviewer.dispose();
    super.dispose();
  }

  Future<void> _review(Criterion criterion, bool passed) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final updated = await widget.service.review(
        owner: _claim.owner,
        solution: _claim.solution,
        criterion: criterion.id,
        passed: passed,
        by: _reviewer.text.trim().isEmpty ? '顾问复核' : _reviewer.text.trim(),
      );
      setState(() => _claim = updated);
    } catch (err) {
      setState(() => _notice = '$err');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.solution.acceptance.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.solution.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${_claim.org.isEmpty ? '未填企业' : _claim.org} · 认领人 ${_claim.username}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${_claim.storage} / ${_claim.compute} / ${_claim.connector}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(_claim.verdict(total), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          TextField(
            controller: _reviewer,
            decoration: const InputDecoration(
              labelText: '复核人',
              helperText: '写令牌形态下这一栏就是留痕里的判定人',
            ),
          ),
          const Divider(height: 32),
          for (final criterion in widget.solution.acceptance) _criterionTile(criterion),
          if (_notice != null) ...[
            const SizedBox(height: 12),
            Text(_notice!, style: const TextStyle(color: Colors.red)),
          ],
          const Divider(height: 32),
          Text('判定留痕', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          if (_claim.history.isEmpty)
            const Text('还没有判定')
          else
            for (final entry in _claim.history.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${entry.at} · ${entry.by} · ${entry.criterion} · '
                  '${entry.passed ? '通过' : '不通过'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
        ],
      ),
    );
  }

  Widget _criterionTile(Criterion criterion) {
    final mark = _claim.marks[criterion.id];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(criterion.standard),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                mark == null ? '未判定' : '${mark.passed ? '通过' : '不通过'} · ${mark.by} · ${mark.at}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              TextButton(
                onPressed: _busy ? null : () => _review(criterion, true),
                child: const Text('判通过'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _review(criterion, false),
                child: const Text('判不通过'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
