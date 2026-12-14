/// 实施阶段：方案匹配到沉淀六段主线。
enum EngagementStage {
  /// 从方案库选定方案。
  matching('方案匹配'),

  /// 报价确认与线下签约。
  quoting('报价签约'),

  /// 按方案步骤实施并提交交付物。
  delivery('实施'),

  /// 客户与实施者逐项确认交付物。
  acceptance('验收'),

  /// 验收通过后记录实际效果。
  feedback('反馈'),

  /// 反馈交给方案作者迭代方案。
  settlement('沉淀');

  const EngagementStage(this.label);

  /// 阶段显示名。
  final String label;

  /// 下一阶段；已在最后一段时为 null。
  EngagementStage? get next {
    final nextIndex = index + 1;
    if (nextIndex >= EngagementStage.values.length) return null;
    return EngagementStage.values[nextIndex];
  }
}

/// 一条实施步骤。
class EngagementStep {
  /// 构造步骤。
  EngagementStep({required this.id, required this.text, this.done = false});

  /// 步骤标识。
  final String id;

  /// 步骤文字。
  final String text;

  /// 是否已完成。
  bool done;
}

/// 一份交付物。
class Deliverable {
  /// 构造交付物。
  const Deliverable({
    required this.id,
    required this.name,
    required this.type,
    required this.url,
  });

  /// 交付物标识。
  final String id;

  /// 交付物名称。
  final String name;

  /// 交付物类型（文档、仓库、配置、录屏、报价单）。
  final String type;

  /// 交付物链接；可为空。
  final String url;
}

/// 一条验收结论。
class Acceptance {
  /// 构造验收结论。
  const Acceptance({required this.passed, required this.conclusion});

  /// 是否通过。
  final bool passed;

  /// 验收结论说明。
  final String conclusion;
}

/// 一条实施反馈。
class EngagementFeedback {
  /// 构造实施反馈。
  const EngagementFeedback({required this.effect, required this.issues});

  /// 实际效果。
  final String effect;

  /// 问题反馈。
  final String issues;
}

/// 一个客户的一次实施。
class Engagement {
  /// 构造 Engagement。
  Engagement({
    required this.id,
    required this.solution,
    required this.solutionVersion,
    required this.client,
    required this.owner,
    required this.dueAt,
    required this.stage,
    List<EngagementStep> steps = const [],
    List<Deliverable> deliverables = const [],
    List<Acceptance> acceptances = const [],
    List<EngagementFeedback> feedbacks = const [],
  }) : steps = [...steps],
       deliverables = [...deliverables],
       acceptances = [...acceptances],
       feedbacks = [...feedbacks];

  /// 实施标识。
  final String id;

  /// 方案名。
  final String solution;

  /// 立项时锁定的方案版本。
  final String solutionVersion;

  /// 客户名。
  final String client;

  /// 负责人；未指派时为 null。
  final String? owner;

  /// 截止时间。
  final DateTime dueAt;

  /// 当前阶段。
  EngagementStage stage;

  /// 实施步骤清单。
  final List<EngagementStep> steps;

  /// 已挂载的交付物。
  final List<Deliverable> deliverables;

  /// 验收结论，追加不覆盖。
  final List<Acceptance> acceptances;

  /// 实施反馈，追加不覆盖。
  final List<EngagementFeedback> feedbacks;

  /// 已完成步骤数。
  int get doneSteps => steps.where((step) => step.done).length;

  /// 最近一次验收是否通过。
  bool get accepted => acceptances.isNotEmpty && acceptances.last.passed;

  /// 下一步能否推进；返回阻断原因，可推进时为 null。
  String? get advanceBlock => switch (stage) {
    EngagementStage.quoting when !deliverables.any((d) => d.type == '报价单') =>
      '先挂载一份报价单交付物',
    EngagementStage.delivery when deliverables.isEmpty => '先挂载交付物，再进入验收',
    EngagementStage.acceptance when !accepted => '验收通过后才能推进到反馈阶段',
    EngagementStage.feedback when feedbacks.isEmpty => '先提交实施反馈，再推进到沉淀阶段',
    _ => null,
  };

  /// 能否推进到下一阶段。
  bool get canAdvance => stage.next != null && advanceBlock == null;

  /// 剩余时间文案：只显示还剩几天或已逾期几天。
  String dueText(DateTime now) {
    final days = (dueAt.difference(now).inHours / 24).ceil();
    if (days > 0) return '还剩 $days 天';
    if (days == 0) return '今天到期';
    return '已逾期 ${-days} 天';
  }
}
