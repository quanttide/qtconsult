import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/models/solution.dart';
import 'package:qtconsult_studio/screens/engagement_detail_screen.dart';
import 'package:qtconsult_studio/screens/engagement_list_view.dart';
import 'package:qtconsult_studio/screens/home_screen.dart';
import 'package:qtconsult_studio/screens/solution_detail_screen.dart';
import 'package:qtconsult_studio/stores/workbench_store.dart';

Engagement _engagement({
  String id = 'E1',
  String solution = '方案甲',
  String solutionVersion = 'v1.0',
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
    owner: '林实施',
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
  String id,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: EngagementDetailScreen(store: store, engagementId: id),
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

  testWidgets('工作台按阶段分组，点开进详情', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(id: 'E1', stage: EngagementStage.delivery),
        _engagement(id: 'E2', stage: EngagementStage.acceptance),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EngagementListView(store: store)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('实施'), findsOneWidget);
    expect(find.text('验收'), findsOneWidget);
    expect(find.text('方案匹配'), findsNothing);
    expect(find.text('方案甲 · 客户甲'), findsNWidgets(2));
    expect(find.textContaining('还剩 3 天'), findsNWidgets(2));

    await tester.tap(find.text('方案甲 · 客户甲').first);
    await tester.pumpAndSettle();
    expect(find.text('当前阶段：实施'), findsOneWidget);
  });

  testWidgets('实施阶段挂载交付物后才能推进，且推进必须写说明', (tester) async {
    final store = WorkbenchStore(engagements: [_engagement()]);
    await _openDetail(tester, store, 'E1');

    expect(find.text('先挂载交付物，再进入验收'), findsOneWidget);
    var advance = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '推进到「验收」'),
    );
    expect(advance.onPressed, isNull);

    await tester.tap(find.widgetWithText(TextButton, '挂载'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '名称'), '交付文档');
    await tester.tap(find.widgetWithText(FilledButton, '挂载'));
    await tester.pumpAndSettle();

    expect(find.text('交付文档'), findsOneWidget);
    advance = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '推进到「验收」'),
    );
    expect(advance.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, '推进到「验收」'));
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

    expect(find.text('实施反馈'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, '填写验收'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('未通过'));
    await tester.enterText(find.widgetWithText(TextField, '验收结论'), '文档缺少附录');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('未通过'), findsOneWidget);
    expect(find.text('文档缺少附录'), findsOneWidget);
    expect(find.text('实施反馈'), findsNothing);
    expect(find.text('验收通过后才能推进到反馈阶段'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '填写验收'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '验收结论'), '附录已补齐，通过');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('通过'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('实施反馈'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('实施反馈'), findsOneWidget);
    expect(find.text('验收通过后才能推进到反馈阶段'), findsNothing);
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

    expect(find.text('先提交实施反馈，再推进到沉淀阶段'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, '提交反馈'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(TextButton, '提交反馈'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '实际效果'),
      '交付周期从 6 周降到 3 周',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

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
    expect(find.widgetWithText(FilledButton, '已到最终阶段'), findsOneWidget);
  });

  testWidgets('首页两个页签，方案列表可进入详情', (tester) async {
    final store = WorkbenchStore(
      engagements: [_engagement()],
      solutions: [_solution()],
    );
    await tester.pumpWidget(MaterialApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.text('工作台'), findsOneWidget);
    expect(find.text('方案管理'), findsOneWidget);
    await tester.tap(find.text('方案管理'));
    await tester.pumpAndSettle();

    expect(find.text('方案甲'), findsOneWidget);
    expect(find.text('已上架'), findsOneWidget);
    await tester.tap(find.text('方案甲'));
    await tester.pumpAndSettle();

    expect(find.text('方案内容'), findsOneWidget);
    expect(find.text('版本历史'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('锁定 v1.0'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('在用项目'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('实施反馈'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('锁定 v1.0'), findsOneWidget);
    expect(find.text('实施反馈'), findsOneWidget);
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

    expect(find.text('方案版本 v1.0'), findsOneWidget);
    expect(find.text('当前已发 v1.1'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '查看方案'));
    await tester.pumpAndSettle();

    expect(find.text('版本历史'), findsOneWidget);
    expect(find.text('发布新版本'), findsOneWidget);
  });
}
