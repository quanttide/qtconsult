import 'package:flutter_test/flutter_test.dart';
import 'package:qtconsult_studio/interaction/engagement_work_context.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/models/solution.dart';

Engagement _engagement({
  EngagementStage stage = EngagementStage.matching,
  List<Deliverable> deliverables = const [],
  List<Acceptance> acceptances = const [],
  List<EngagementFeedback> feedbacks = const [],
}) {
  return Engagement(
    id: 'E1',
    solution: '方案甲',
    solutionVersion: 'v1.0',
    client: '客户甲',
    owner: '林实施',
    dueAt: DateTime(2026, 12, 20),
    stage: stage,
    deliverables: deliverables,
    acceptances: acceptances,
    feedbacks: feedbacks,
  );
}

Solution _solution({String by = '林实施'}) {
  return Solution(
    name: '方案甲',
    direction: '工程交付',
    summary: '一句话说明',
    source: 'https://example.test/source',
    status: SolutionStatus.listed,
    versions: [
      SolutionVersion(
        version: 'v1.0',
        note: '初始上架',
        by: by,
        reviewer: '林实施',
        publishedAt: DateTime(2026, 12, 1),
        steps: const ['第一步'],
      ),
    ],
  );
}

void main() {
  final now = DateTime(2026, 12, 14, 12);

  test('四个阶段的主任务都来自投影工作项，完成条件明确', () {
    final solution = _solution();
    final matching = buildEngagementWorkContext(
      engagement: _engagement(stage: EngagementStage.matching),
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(matching.title, '确认方案并推进：客户甲');
    expect(matching.actionLabel, '推进到「报价签约」');
    expect(matching.completion, '写入本阶段产出或推进说明，进入「报价签约」');
    expect(matching.actionKind, EngagementContextAction.workItem);
    expect(matching.canAct, isTrue);

    final delivery = buildEngagementWorkContext(
      engagement: _engagement(stage: EngagementStage.delivery),
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(delivery.title, '补充交付物：客户甲');
    expect(delivery.actionLabel, '挂载交付物');
    expect(delivery.completion, '至少挂载一份交付物');

    final acceptance = buildEngagementWorkContext(
      engagement: _engagement(
        stage: EngagementStage.acceptance,
        deliverables: const [
          Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
        ],
      ),
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(acceptance.title, '填写验收结论：客户甲');
    expect(acceptance.actionLabel, '填写验收结论');
    expect(acceptance.completion, '追加一条验收结论');

    final feedback = buildEngagementWorkContext(
      engagement: _engagement(
        stage: EngagementStage.feedback,
        deliverables: const [
          Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
        ],
        acceptances: const [Acceptance(passed: true, conclusion: '通过')],
      ),
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(feedback.title, '提交实施反馈：客户甲');
    expect(feedback.actionLabel, '提交实施反馈');
    expect(feedback.completion, '填写实际效果与问题反馈');
  });

  test('同一反馈阶段按身份分成 FDE、方案作者与只读视角', () {
    final solution = _solution(by: '周顾问');
    final pending = _engagement(
      stage: EngagementStage.feedback,
      deliverables: const [
        Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
      ],
      acceptances: const [Acceptance(passed: true, conclusion: '通过')],
    );
    final fde = buildEngagementWorkContext(
      engagement: pending,
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(fde.role, EngagementViewerRole.fde);
    expect(fde.actionLabel, '提交实施反馈');
    expect(fde.actionKind, EngagementContextAction.workItem);
    expect(fde.canAct, isTrue);

    final waitingAuthor = buildEngagementWorkContext(
      engagement: pending,
      solution: solution,
      actor: '周顾问',
      evaluatedAt: now,
    );
    expect(waitingAuthor.role, EngagementViewerRole.author);
    expect(waitingAuthor.title, '等待实施反馈：客户甲');
    expect(waitingAuthor.actionLabel, isNull);
    expect(waitingAuthor.actionKind, EngagementContextAction.none);
    expect(waitingAuthor.canAct, isFalse);

    final submitted = _engagement(
      stage: EngagementStage.feedback,
      deliverables: const [
        Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
      ],
      acceptances: const [Acceptance(passed: true, conclusion: '通过')],
      feedbacks: const [EngagementFeedback(effect: '交付周期缩短', issues: '')],
    );
    final author = buildEngagementWorkContext(
      engagement: submitted,
      solution: solution,
      actor: '周顾问',
      evaluatedAt: now,
    );
    expect(author.role, EngagementViewerRole.author);
    expect(author.title, '评估实施反馈：客户甲');
    expect(author.actionLabel, '评估实施反馈');
    expect(author.actionKind, EngagementContextAction.openSolution);
    expect(author.canAct, isTrue);

    final observer = buildEngagementWorkContext(
      engagement: submitted,
      solution: solution,
      actor: '王管理',
      evaluatedAt: now,
    );
    expect(observer.role, EngagementViewerRole.observer);
    expect(observer.title, '查看反馈进展：客户甲');
    expect(observer.actionLabel, isNull);
    expect(observer.actionKind, EngagementContextAction.none);
    expect(observer.canAct, isFalse);
  });

  test('沉淀阶段没有实施者待办，作者仍可评估已提交的反馈', () {
    final solution = _solution(by: '周顾问');
    final settled = _engagement(
      stage: EngagementStage.settlement,
      deliverables: const [
        Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
      ],
      acceptances: const [Acceptance(passed: true, conclusion: '通过')],
      feedbacks: const [EngagementFeedback(effect: '交付周期缩短', issues: '')],
    );
    final fde = buildEngagementWorkContext(
      engagement: settled,
      solution: solution,
      actor: '林实施',
      evaluatedAt: now,
    );
    expect(fde.title, '当前没有待推进的工作');
    expect(fde.actionLabel, isNull);

    final author = buildEngagementWorkContext(
      engagement: settled,
      solution: solution,
      actor: '周顾问',
      evaluatedAt: now,
    );
    expect(author.role, EngagementViewerRole.author);
    expect(author.actionLabel, '评估实施反馈');

    final observer = buildEngagementWorkContext(
      engagement: settled,
      solution: solution,
      actor: '王管理',
      evaluatedAt: now,
    );
    expect(observer.role, EngagementViewerRole.observer);
    expect(observer.title, '查看项目沉淀：客户甲');
  });
}
