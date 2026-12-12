/// 实施反馈：provider `/feedbacks` 下发的形状。
/// 方案落地后企业方回填实际效果、成果文档链接与问题；提交人与提交时间由服务端盖章。
class Feedback {
  /// 构造一条实施反馈。
  const Feedback({
    required this.id,
    required this.solution,
    required this.enterprise,
    required this.effect,
    required this.artifacts,
    required this.issues,
    required this.submittedBy,
    required this.submittedByName,
    required this.submittedAt,
  });

  /// 反馈标识，服务端生成。
  final String id;

  /// 关联方案的 name（与认领里的 solution 同一标识）。
  final String solution;

  /// 企业名；同一方案被多家企业试用时各自回填。
  final String enterprise;

  /// 实际效果说明（正文）。
  final String effect;

  /// 成果文档链接，可多个。
  final List<String> artifacts;

  /// 问题反馈。
  final String issues;

  /// 提交人身份云 sub。
  final String submittedBy;

  /// 提交人显示名。
  final String submittedByName;

  /// 提交时间（RFC3339）。
  final String submittedAt;

  /// 从 provider 下发的 JSON 解析；缺字段按空值走，不炸。
  factory Feedback.fromJson(Map<String, dynamic> json) {
    final links = <String>[];
    final rawLinks = json['artifacts'];
    if (rawLinks is List) {
      for (final row in rawLinks) {
        links.add('$row');
      }
    }
    return Feedback(
      id: '${json['id'] ?? ''}',
      solution: '${json['solution'] ?? ''}',
      enterprise: '${json['enterprise'] ?? ''}',
      effect: '${json['effect'] ?? ''}',
      artifacts: links,
      issues: '${json['issues'] ?? ''}',
      submittedBy: '${json['submitted_by'] ?? ''}',
      submittedByName: '${json['submitted_by_name'] ?? ''}',
      submittedAt: '${json['submitted_at'] ?? ''}',
    );
  }

  /// 效果摘要：列表里只占一行，正文全文留给详情页。
  String get effectSummary {
    final flat = effect.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= 40) return flat;
    return '${flat.substring(0, 40)}…';
  }

  /// 提交人文案：显示名优先，只有 sub 时退回 sub。
  String get submitter => submittedByName.isEmpty ? submittedBy : submittedByName;
}
