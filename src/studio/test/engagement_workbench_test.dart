import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/models/solution.dart';
import 'package:qtconsult_studio/screens/engagement_detail_screen.dart';
import 'package:qtconsult_studio/screens/home_screen.dart';
import 'package:qtconsult_studio/screens/solution_detail_screen.dart';
import 'package:qtconsult_studio/screens/workspace_view.dart';
import 'package:qtconsult_studio/stores/workbench_store.dart';

Engagement _engagement({
  String id = 'E1',
  String solution = '方案甲',
  String solutionVersion = 'v1.0',
  String? owner = '林实施',
  EngagementStage stage = EngagementStage.delivery,
  List<EngagementStep> steps = const [],
  List<Deliverable> deliverables = const [],
  List<Acceptance> acceptances = const [],
  List<EngagementFeedback> feedbacks = const [],
}) {
  return Engagement(
    id: id,
    solution: solution,
    solutionVersion: solutionVersion,
    client: '客户甲',
    owner: owner,
    dueAt: DateTime.now().add(const Duration(days: 3)),
    stage: stage,
    steps: steps,
    deliverables: deliverables,
    acceptances: acceptances,
    feedbacks: feedbacks,
  );
}

Solution _solution({
  String name = '方案甲',
  SolutionStatus status = SolutionStatus.listed,
  String source = 'https://example.test/source',
  List<SolutionVersion>? versions,
}) {
  return Solution(
    name: name,
    direction: '工程交付',
    summary: '一句话说明',
    source: source,
    status: status,
    versions:
        versions ??
        [
          SolutionVersion(
            version: 'v1.0',
            note: '初始上架',
            by: '林实施',
            reviewer: '周顾问',
            publishedAt: DateTime.now(),
            steps: const ['第一步'],
          ),
        ],
  );
}

Future<void> _openDetail(
  WidgetTester tester,
  WorkbenchStore store,
  String id, {
  String actor = '林实施',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: EngagementDetailScreen(
        store: store,
        engagementId: id,
        actor: actor,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSolution(
  WidgetTester tester,
  WorkbenchStore store,
  String name,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: SolutionDetailScreen(store: store, solutionName: name),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('时间只显示还剩几天或已逾期几天', () {
    final now = DateTime(2026, 12, 14, 12);
    final engagement = Engagement(
      id: 'E1',
      solution: '方案',
      solutionVersion: 'v1.0',
      client: '客户',
      owner: null,
      dueAt: DateTime(2026, 12, 17, 12),
      stage: EngagementStage.matching,
    );
    expect(engagement.dueText(now), '还剩 3 天');
    final late = Engagement(
      id: 'E2',
      solution: '方案',
      solutionVersion: 'v1.0',
      client: '客户',
      owner: null,
      dueAt: DateTime(2026, 12, 11, 12),
      stage: EngagementStage.matching,
    );
    expect(late.dueText(now), '已逾期 3 天');
  });

  test('阶段硬门槛：报价单、交付物、验收通过、反馈', () {
    expect(
      _engagement(stage: EngagementStage.quoting).advanceBlock,
      '先挂载一份报价单交付物',
    );
    expect(
      _engagement(
        stage: EngagementStage.quoting,
        deliverables: const [
          Deliverable(id: 'd1', name: '报价单', type: '报价单', url: ''),
        ],
      ).advanceBlock,
      isNull,
    );
    expect(
      _engagement(stage: EngagementStage.delivery).advanceBlock,
      '先挂载交付物，再进入验收',
    );
    expect(
      _engagement(stage: EngagementStage.acceptance).advanceBlock,
      '验收通过后才能推进到反馈阶段',
    );
    expect(
      _engagement(stage: EngagementStage.feedback).advanceBlock,
      '先提交实施反馈，再推进到沉淀阶段',
    );
  });

  test('方案状态机：无来源不能提交评审，版本只增不改', () {
    final solution = _solution(
      name: 'AI 编程工作流',
      status: SolutionStatus.draft,
      source: '',
    );
    final store = WorkbenchStore(engagements: const [], solutions: [solution]);

    store.submitReview(solution.name);
    expect(solution.status, SolutionStatus.draft);

    store.editDraft(
      solution.name,
      source: 'https://example.test/source',
      summary: '说明',
      steps: const ['一', '二'],
    );
    store.submitReview(solution.name);
    expect(solution.status, SolutionStatus.review);

    store.rejectSolution(solution.name);
    expect(solution.status, SolutionStatus.draft);
    store.submitReview(solution.name);
    store.approveSolution(solution.name, reviewer: '周顾问');
    expect(solution.status, SolutionStatus.listed);
    expect(solution.currentVersion.reviewer, '周顾问');

    store.publishVersion(
      solution.name,
      note: '补步骤',
      steps: const ['一', '二', '三'],
    );
    expect(solution.versions.length, 2);
    expect(solution.currentVersion.version, 'v1.1');
    expect(solution.versionOf('v1.0').steps, ['一', '二']);

    store.offlineSolution(solution.name);
    expect(solution.status, SolutionStatus.offline);
    store.relistSolution(solution.name);
    expect(solution.status, SolutionStatus.listed);
    store.deprecateSolution(solution.name);
    expect(solution.status, SolutionStatus.deprecated);
    store.relistSolution(solution.name);
    expect(solution.status, SolutionStatus.deprecated);
  });

  testWidgets('工作空间默认只显示待我处理，点开进详情', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(id: 'E1', stage: EngagementStage.delivery),
        _engagement(id: 'E2', owner: null, stage: EngagementStage.matching),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceView(
            store: store,
            actor: '林实施',
            evaluatedAt: DateTime.now(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('待我处理'), findsOneWidget);
    expect(find.text('待认领'), findsNothing);
    expect(find.text('等待他人'), findsNothing);
    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    expect(find.text('确认方案并推进：客户甲'), findsNothing);

    await tester.tap(find.text('补充交付物：客户甲'));
    await tester.pumpAndSettle();
    expect(find.text('当前阶段：实施'), findsOneWidget);
  });

  testWidgets('工作项主操作可直接完成挂载交付物并重新投影', (tester) async {
    final store = WorkbenchStore(
      engagements: [_engagement(stage: EngagementStage.delivery)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceView(
            store: store,
            actor: '林实施',
            evaluatedAt: DateTime.now(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '挂载交付物'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '名称'), '交付文档');
    await tester.tap(find.widgetWithText(FilledButton, '挂载'));
    await tester.pumpAndSettle();

    expect(find.text('补充交付物：客户甲'), findsNothing);
    expect(find.text('推进到验收：客户甲'), findsOneWidget);
  });

  testWidgets('实施阶段主任务是挂载交付物，完成后推进到验收', (tester) async {
    final store = WorkbenchStore(engagements: [_engagement()]);
    await _openDetail(tester, store, 'E1');

    expect(find.text('当前工作'), findsOneWidget);
    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    expect(find.text('完成条件：至少挂载一份交付物'), findsOneWidget);
    expect(find.text('当前阶段：实施'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '推进到「验收」'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, '挂载交付物'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '名称'), '交付文档');
    await tester.tap(find.widgetWithText(FilledButton, '挂载'));
    await tester.pumpAndSettle();

    expect(find.text('交付文档'), findsOneWidget);
    expect(find.text('推进到验收：客户甲'), findsOneWidget);
    final advance = find.widgetWithText(FilledButton, '推进到「验收」');
    expect(tester.widget<FilledButton>(advance).onPressed, isNotNull);

    await tester.tap(advance);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '推进'));
    await tester.pumpAndSettle();
    expect(find.text('请填写本阶段产出或推进说明'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, '本阶段产出或推进说明'),
      '交付物已提交',
    );
    await tester.tap(find.widgetWithText(FilledButton, '推进'));
    await tester.pumpAndSettle();

    expect(find.text('当前阶段：验收'), findsOneWidget);
  });

  testWidgets('验收未通过不能进反馈，通过后反馈入口出现', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(
          stage: EngagementStage.acceptance,
          deliverables: const [
            Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
          ],
        ),
      ],
    );
    await _openDetail(tester, store, 'E1');

    expect(find.text('当前工作'), findsOneWidget);
    expect(find.text('填写验收结论：客户甲'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '填写验收结论'), findsOneWidget);
    expect(find.text('实施反馈'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '填写验收结论'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('未通过'));
    await tester.enterText(find.widgetWithText(TextField, '验收结论'), '文档缺少附录');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('未通过'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('未通过'), findsOneWidget);
    expect(find.text('文档缺少附录'), findsOneWidget);
    expect(find.text('实施反馈'), findsNothing);

    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, '填写验收结论'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilledButton, '填写验收结论'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '验收结论'), '附录已补齐，通过');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('通过'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('通过'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('实施反馈'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('实施反馈'), findsOneWidget);
  });

  testWidgets('反馈提交后能推进到沉淀，沉淀是终点', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(
          stage: EngagementStage.feedback,
          deliverables: const [
            Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
          ],
          acceptances: const [Acceptance(passed: true, conclusion: '通过')],
        ),
      ],
    );
    await _openDetail(tester, store, 'E1');

    expect(find.text('提交实施反馈：客户甲'), findsOneWidget);
    expect(find.text('完成条件：填写实际效果与问题反馈'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '提交实施反馈'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '实际效果'),
      '交付周期从 6 周降到 3 周',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('推进到沉淀：客户甲'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('交付周期从 6 周降到 3 周'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('交付周期从 6 周降到 3 周'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, '推进到「沉淀」'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilledButton, '推进到「沉淀」'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '本阶段产出或推进说明'),
      '反馈已交方案作者',
    );
    await tester.tap(find.widgetWithText(FilledButton, '推进'));
    await tester.pumpAndSettle();

    expect(find.text('当前阶段：沉淀'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('当前没有待推进的工作'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('当前没有待推进的工作'), findsOneWidget);
    expect(store.byId('E1')!.stage, EngagementStage.settlement);
  });

  testWidgets('阶段推进退为管理操作，反馈阶段主操作唯一', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(
          stage: EngagementStage.feedback,
          deliverables: const [
            Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
          ],
          acceptances: const [Acceptance(passed: true, conclusion: '通过')],
        ),
      ],
    );
    await _openDetail(tester, store, 'E1');

    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '推进到「沉淀」'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('阶段管理'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('阶段管理'));
    await tester.pumpAndSettle();
    final advance = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, '推进到「沉淀」'),
    );
    expect(advance.onPressed, isNull);
    expect(find.text('先提交实施反馈，再推进到沉淀阶段'), findsOneWidget);
  });

  testWidgets('同一实施按身份切换当前工作：FDE、方案作者与管理者', (tester) async {
    final solution = _solution(
      name: '方案甲',
      status: SolutionStatus.listed,
      versions: [
        SolutionVersion(
          version: 'v1.0',
          note: '初始上架',
          by: '周顾问',
          reviewer: '林实施',
          publishedAt: DateTime.now(),
          steps: const ['第一步'],
        ),
      ],
    );
    final pendingFeedback = _engagement(
      stage: EngagementStage.feedback,
      deliverables: const [
        Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
      ],
      acceptances: const [Acceptance(passed: true, conclusion: '通过')],
    );
    final withFeedback = _engagement(
      stage: EngagementStage.feedback,
      deliverables: const [
        Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
      ],
      acceptances: const [Acceptance(passed: true, conclusion: '通过')],
      feedbacks: const [EngagementFeedback(effect: '交付周期缩短', issues: '')],
    );

    await _openDetail(
      tester,
      WorkbenchStore(engagements: [pendingFeedback], solutions: [solution]),
      'E1',
    );
    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsOneWidget);

    await _openDetail(
      tester,
      WorkbenchStore(engagements: [withFeedback], solutions: [solution]),
      'E1',
      actor: '周顾问',
    );
    expect(find.text('评估实施反馈：客户甲'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '评估实施反馈'));
    await tester.pumpAndSettle();
    expect(find.text('版本历史'), findsOneWidget);

    await _openDetail(
      tester,
      WorkbenchStore(engagements: [withFeedback], solutions: [solution]),
      'E1',
      actor: '王管理',
    );
    expect(find.text('查看反馈进展：客户甲'), findsOneWidget);
    expect(find.textContaining('你在这里只读查看进展'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '评估实施反馈'), findsNothing);
    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsNothing);
  });

  testWidgets('首页侧边导航只列工作关系分区，方案动作融入工作项', (tester) async {
    final solution = _solution(
      name: 'AI 编程工作流',
      status: SolutionStatus.draft,
      source: '',
      versions: [
        SolutionVersion(
          version: 'v0.1',
          note: '初始草稿',
          by: '林实施',
          steps: const ['梳理流程'],
        ),
      ],
    );
    final store = WorkbenchStore(
      engagements: [_engagement()],
      solutions: [solution],
    );
    await tester.pumpWidget(MaterialApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, '待我处理'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '等待他人'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '待认领'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '工作空间'), findsNothing);
    expect(find.widgetWithText(ListTile, '暂无待办'), findsNothing);
    expect(find.text('我的工作'), findsOneWidget);
    expect(find.text('团队'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '登记新方案'), findsOneWidget);
    expect(find.text('当前身份 · 林实施'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nav-onMe-count')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    expect(find.text('完善方案来源：AI 编程工作流'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, '待认领'));
    await tester.pumpAndSettle();
    expect(find.text('补充交付物：客户甲'), findsNothing);
    expect(find.text('没有待认领的事'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, '待我处理'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完善方案来源：AI 编程工作流'));
    await tester.pumpAndSettle();

    expect(find.text('来源档案未登记'), findsOneWidget);
    expect(find.text('版本历史'), findsOneWidget);
  });

  testWidgets('侧边导航按工作关系分开计数，等待他人与团队待认领不混在一起', (tester) async {
    final waiting = _solution(
      name: '待周顾问评审',
      status: SolutionStatus.review,
      versions: [
        SolutionVersion(
          version: 'v1.0',
          note: '待评审',
          by: '林实施',
          reviewer: '周顾问',
          steps: const ['一步'],
        ),
      ],
    );
    final unassigned = _solution(
      name: '未指派评审',
      status: SolutionStatus.review,
      versions: [
        SolutionVersion(
          version: 'v1.0',
          note: '待评审',
          by: '周顾问',
          steps: const ['一步'],
        ),
      ],
    );
    final store = WorkbenchStore(
      engagements: [_engagement()],
      solutions: [waiting, unassigned],
    );
    await tester.pumpWidget(MaterialApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();

    for (final entry in [
      ('nav-onMe-count', '1'),
      ('nav-waitingOnOthers-count', '1'),
      ('nav-unassigned-count', '1'),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey(entry.$1)),
          matching: find.text(entry.$2),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    expect(find.text('评审方案：待周顾问评审'), findsNothing);
    expect(find.text('评审方案：未指派评审'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, '等待他人'));
    await tester.pumpAndSettle();
    expect(find.text('评审方案：待周顾问评审'), findsOneWidget);
    expect(find.text('补充交付物：客户甲'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, '待认领'));
    await tester.pumpAndSettle();
    expect(find.text('评审方案：未指派评审'), findsOneWidget);
    expect(find.text('评审方案：待周顾问评审'), findsNothing);
  });

  testWidgets('暂无待办不再占一级导航，在待我处理底部作为次要区出现', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(id: 'E-settle', stage: EngagementStage.settlement),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, '暂无待办'), findsNothing);
    expect(find.text('其他进行中（暂无待办）'), findsOneWidget);
    expect(find.text('方案甲 · 客户甲'), findsOneWidget);
  });

  testWidgets('草稿补来源后可提交评审、上架并发布新版本', (tester) async {
    final solution = _solution(
      name: 'AI 编程工作流',
      status: SolutionStatus.draft,
      source: '',
      versions: [
        SolutionVersion(
          version: 'v0.1',
          note: '初始草稿',
          by: '林实施',
          steps: const ['梳理流程'],
        ),
      ],
    );
    final store = WorkbenchStore(engagements: const [], solutions: [solution]);
    await _openSolution(tester, store, solution.name);

    expect(find.text('来源档案未登记'), findsOneWidget);
    var submit = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, '提交评审'),
    );
    expect(submit.onPressed, isNull);

    await tester.tap(find.widgetWithText(FilledButton, '编辑草稿'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '来源档案位置'),
      'https://example.test/source',
    );
    await tester.tap(find.widgetWithText(FilledButton, '保存草稿'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('来源：https://example.test/source'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(OutlinedButton, '提交评审'));
    await tester.pumpAndSettle();
    expect(find.text('待评审'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '评审通过并上架'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '评审人'), '周顾问');
    await tester.tap(find.widgetWithText(FilledButton, '通过并上架'));
    await tester.pumpAndSettle();
    expect(find.text('已上架'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '发布新版本'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '变更说明'), '试点后补边界说明');
    await tester.enterText(
      find.widgetWithText(TextField, '步骤清单（每行一条）'),
      '梳理流程\n补边界说明',
    );
    await tester.tap(find.widgetWithText(FilledButton, '发布'));
    await tester.pumpAndSettle();

    expect(store.solutionByName(solution.name)!.currentVersion.version, 'v0.2');
    expect(
      store.solutionByName(solution.name)!.currentVersion.note,
      '试点后补边界说明',
    );
    expect(find.textContaining('当前 v0.2'), findsOneWidget);
  });

  testWidgets('Engagement 详情显示锁定版本与方案新版，并可跳到方案', (tester) async {
    final solution = _solution(
      name: '工程生命周期交付',
      versions: [
        SolutionVersion(
          version: 'v1.0',
          note: '初始上架',
          by: '林实施',
          reviewer: '周顾问',
          publishedAt: DateTime.now(),
          steps: const ['第一步'],
        ),
        SolutionVersion(
          version: 'v1.1',
          note: '补回滚预案',
          by: '林实施',
          reviewer: '周顾问',
          publishedAt: DateTime.now(),
          steps: const ['第一步', '第二步'],
        ),
      ],
    );
    final store = WorkbenchStore(
      engagements: [_engagement(solution: '工程生命周期交付', solutionVersion: 'v1.0')],
      solutions: [solution],
    );
    await _openDetail(tester, store, 'E1');

    await tester.scrollUntilVisible(
      find.text('当前已发 v1.1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('方案版本 v1.0'), findsOneWidget);
    expect(find.text('当前已发 v1.1'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '查看方案'));
    await tester.pumpAndSettle();

    expect(find.text('版本历史'), findsOneWidget);
    expect(find.text('发布新版本'), findsOneWidget);
  });
}
