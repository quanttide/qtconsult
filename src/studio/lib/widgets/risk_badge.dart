import 'package:flutter/material.dart';

import '../interaction/work_item.dart';

/// 工作项风险标记。
class RiskBadge extends StatelessWidget {
  /// 构造风险标记。
  const RiskBadge({super.key, required this.risk});

  /// 风险类型。
  final RiskFlag risk;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = switch (risk) {
      RiskFlag.blocked => '已阻塞',
      RiskFlag.overdue => '已逾期',
      RiskFlag.dueSoon => '即将到期',
    };
    final color = risk == RiskFlag.dueSoon ? Colors.orange[800]! : scheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
