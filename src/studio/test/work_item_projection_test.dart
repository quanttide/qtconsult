import 'package:flutter_test/flutter_test.dart';
import 'package:qtconsult_studio/interaction/action_rules.dart';
import 'package:qtconsult_studio/interaction/work_item.dart';
import 'package:qtconsult_studio/interaction/work_item_projection.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/stores/workbench_store.dart';

void main() {
  test('动作阻塞针对具体动作：挂载交付物可执行，推进被门槛阻断', () {
    final delivery = Engagement(
      id: 'E1',
      solution: '方案甲',
      client: '客户甲',
      owner: '林实施',
      dueAt: DateTime(2026, 12, 20),
      stage: EngagementStage.delivery,
    );
    expect(
      blockersForAction(
        ruleId: 'engagement.add_deliverable',
        engagement: delivery,
      ),
      isEmpty,
    );
    expect(
      blockersForAction(
        ruleId: 'engagement.advance_stage',
        engagement: delivery,
      ),
      ['先挂载交付物，再进入验收'],
    );
  });

  test('从样例 Engagement 投影工作项，动作与责任来自规则', () {
    final now = DateTime(2026, 12, 14, 12);
    final items = projectWorkItems(engagements: seedEngagements(now));

    final eg01 = items.firstWhere(
      (item) => item.id == 'engagement.advance_stage:EG-01',
    );
    expect(eg01.title, '推进到验收：CEO 办公室');
    expect(eg01.action.type, 'advance_stage');
    expect(eg01.action.command, 'AdvanceEngagement');
    expect(eg01.action.available, isTrue);
    expect(eg01.responsibility.assignee, '林实施');
    expect(eg01.deadline, now.add(const Duration(days: 8)));

    final eg02 = items.firstWhere(
      (item) => item.id == 'engagement.advance_stage:EG-02',
    );
    expect(eg02.responsibility.assignee, isNull);
    expect(eg02.action.available, isTrue);

    final eg03 = items.firstWhere(
      (item) => item.id == 'engagement.fill_acceptance:EG-03',
    );
    expect(eg03.title, '填写验收结论：示例销售企业');
    expect(eg03.action.command, 'SubmitAcceptance');
    expect(eg03.responsibility.assignee, '周顾问');
    expect(eg03.responsibility.participants, ['示例销售企业']);

    final eg04 = items.firstWhere(
      (item) => item.id == 'engagement.submit_feedback:EG-04',
    );
    expect(eg04.title, '提交实施反馈：实训基地');
    expect(eg04.action.command, 'SubmitFeedback');

    expect(items.where((item) => item.id.contains('solution.')), isEmpty);
  });

  test('风险单独计算：阻塞与逾期可同时存在，按紧急度取主标记', () {
    final now = DateTime(2026, 12, 14, 12);
    final blockedOverdue = WorkItem(
      id: 'manual:1',
      title: '临时跟进',
      description: '说明',
      sources: const [],
      action: const WorkItemAction(
        type: 'follow_up',
        label: '跟进',
        available: false,
        blockedBy: ['客户未确认'],
        command: 'Noop',
      ),
      responsibility: const WorkItemResponsibility(assignee: '林实施'),
      deadline: now.subtract(const Duration(days: 1)),
      risks: const [],
      origin: WorkItemOrigin.manual,
      state: WorkItemState.open,
    );
    final evaluated = evaluateWorkItemRisks([blockedOverdue], now).single;
    expect(evaluated.risks, [RiskFlag.blocked, RiskFlag.overdue]);
    expect(evaluated.primaryRisk, RiskFlag.blocked);

    final dueSoon = WorkItem(
      id: 'manual:2',
      title: '跟进',
      description: '说明',
      sources: const [],
      action: const WorkItemAction(
        type: 'follow_up',
        label: '跟进',
        available: true,
        blockedBy: [],
        command: 'Noop',
      ),
      responsibility: const WorkItemResponsibility(assignee: '林实施'),
      deadline: now.add(const Duration(days: 3)),
      risks: const [],
      origin: WorkItemOrigin.manual,
      state: WorkItemState.open,
    );
    expect(
      evaluateWorkItemRisks([dueSoon], now).single.primaryRisk,
      RiskFlag.dueSoon,
    );
  });

  test('同一批工作项按身份过滤：负责人、参与方与待认领关系不同', () {
    final now = DateTime(2026, 12, 14, 12);
    final engagements = [
      ...seedEngagements(now),
      Engagement(
        id: 'EG-WAIT',
        solution: 'business-research',
        client: '林实施',
        owner: '周顾问',
        dueAt: now.add(const Duration(days: 10)),
        stage: EngagementStage.acceptance,
        deliverables: const [
          Deliverable(id: 'd-wait', name: '售前清单', type: '文档', url: ''),
        ],
      ),
    ];

    final lin = buildWorkspace(
      engagements: engagements,
      actor: '林实施',
      evaluatedAt: now,
    );
    final linEg01 = lin.firstWhere(
      (entry) => entry.item.id == 'engagement.advance_stage:EG-01',
    );
    expect(linEg01.relationship, WorkRelationship.onMe);

    final linEg02 = lin.firstWhere(
      (entry) => entry.item.id == 'engagement.advance_stage:EG-02',
    );
    expect(linEg02.relationship, WorkRelationship.unassigned);

    final linEg04 = lin.firstWhere(
      (entry) => entry.item.id == 'engagement.submit_feedback:EG-04',
    );
    expect(linEg04.item.primaryRisk, RiskFlag.dueSoon);

    final linWait = lin.firstWhere(
      (entry) => entry.item.id == 'engagement.fill_acceptance:EG-WAIT',
    );
    expect(linWait.relationship, WorkRelationship.waitingOnOthers);

    final zhou = buildWorkspace(
      engagements: engagements,
      actor: '周顾问',
      evaluatedAt: now,
    );
    final zhouEg03 = zhou.firstWhere(
      (entry) => entry.item.id == 'engagement.fill_acceptance:EG-03',
    );
    expect(zhouEg03.relationship, WorkRelationship.onMe);
    expect(zhouEg03.item.primaryRisk, RiskFlag.overdue);

    expect(
      zhou.where((entry) => entry.item.id == 'engagement.advance_stage:EG-01'),
      isEmpty,
    );
  });

  test('等待他人与等待对象的责任关系', () {
    final waiting = WorkItem(
      id: 'manual:3',
      title: '等客户确认验收口径',
      description: '说明',
      sources: const [],
      action: const WorkItemAction(
        type: 'follow_up',
        label: '记录跟进',
        available: true,
        blockedBy: [],
        command: 'Noop',
      ),
      responsibility: const WorkItemResponsibility(
        assignee: '林实施',
        waitingOn: '客户对接人',
        participants: ['周顾问'],
      ),
      deadline: null,
      risks: const [],
      origin: WorkItemOrigin.manual,
      state: WorkItemState.open,
    );

    expect(relationshipFor(waiting, '林实施'), WorkRelationship.waitingOnOthers);
    expect(relationshipFor(waiting, '客户对接人'), WorkRelationship.onMe);
    expect(relationshipFor(waiting, '周顾问'), WorkRelationship.waitingOnOthers);
    expect(relationshipFor(waiting, '无关的人'), WorkRelationship.waitingOnOthers);
    expect(workspaceForActor([waiting], '无关的人'), isEmpty);
  });
}
