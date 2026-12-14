import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quanttide_consult/quanttide_consult.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/screens/engagement_detail_screen.dart';
import 'package:qtconsult_studio/screens/home_screen.dart';
import 'package:qtconsult_studio/screens/solution_detail_screen.dart';
import 'package:qtconsult_studio/screens/workspace_view.dart';
import 'package:qtconsult_studio/stores/workbench_store.dart';

Engagement _engagement({
  String id = 'E1',
  String solution = '方案甲',
  String client = '客户甲',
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
    client: client,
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
  String title = '方案甲',
  String description = '一句话说明',
  String content = '## 反馈\n\n- [ ] 第一步\n',
}) {
  return Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e01',
    name: name,
    title: title,
    description: description,
    content: content,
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
      client: '客户',
      owner: null,
      dueAt: DateTime(2026, 12, 17, 12),
      stage: EngagementStage.matching,
    );
    expect(engagement.dueText(now), '还剩 3 天');
    final late = Engagement(
      id: 'E2',
      solution: '方案',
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

  test('方案模型走标准库契约：校验、生成 id 与同名保护', () {
    final store = WorkbenchStore(engagements: const [], solutions: const []);
    expect(
      () => store.registerSolution(
        const Solution(
          id: '',
          name: 'vibe-coding-workflow',
          title: '',
          description: '',
          content: '正文',
        ),
      ),
      throwsA(isA<ValidationError>()),
    );

    const input = Solution(
      id: '',
      name: 'vibe-coding-workflow',
      title: 'AI 编程工作流',
      description: '把 AI 编程工作流落到团队日常开发里。',
      content: '## 反馈\n\n- [ ] 换人能只照手册跑通。\n',
    );
    store.registerSolution(input);
    final stored = store.solutionByName('vibe-coding-workflow')!;
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(stored.id),
      isTrue,
    );
    expect(stored.title, 'AI 编程工作流');
    expect(stored.criteria, ['换人能只照手册跑通。']);
    expect(store.solutionAuthorOf('vibe-coding-workflow'), '林实施');

    store.registerSolution(
      const Solution(
        id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e99',
        name: 'vibe-coding-workflow',
        title: '重复登记',
        description: '',
        content: '正文',
      ),
    );
    expect(store.solutions.length, 1);
    expect(store.solutionByName('vibe-coding-workflow')!.title, 'AI 编程工作流');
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
    final solution = _solution(name: '方案甲', title: '方案甲');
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
      WorkbenchStore(
        engagements: [pendingFeedback],
        solutions: [solution],
        solutionAuthors: const {'方案甲': '周顾问'},
      ),
      'E1',
    );
    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsOneWidget);

    await _openDetail(
      tester,
      WorkbenchStore(
        engagements: [withFeedback],
        solutions: [solution],
        solutionAuthors: const {'方案甲': '周顾问'},
      ),
      'E1',
      actor: '周顾问',
    );
    expect(find.text('评估实施反馈：客户甲'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '评估实施反馈'));
    await tester.pumpAndSettle();
    expect(find.text('方案正文'), findsOneWidget);

    await _openDetail(
      tester,
      WorkbenchStore(
        engagements: [withFeedback],
        solutions: [solution],
        solutionAuthors: const {'方案甲': '周顾问'},
      ),
      'E1',
      actor: '王管理',
    );
    expect(find.text('查看反馈进展：客户甲'), findsOneWidget);
    expect(find.textContaining('你在这里只读查看进展'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '评估实施反馈'), findsNothing);
    expect(find.widgetWithText(FilledButton, '提交实施反馈'), findsNothing);
  });

  testWidgets('首页侧边导航只列工作关系分区，登记挂底部', (tester) async {
    final store = WorkbenchStore(
      engagements: [_engagement()],
      solutions: [_solution()],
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
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(find.text('补充交付物：客户甲'), findsOneWidget);
    expect(find.textContaining('方案来源'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, '待认领'));
    await tester.pumpAndSettle();
    expect(find.text('补充交付物：客户甲'), findsNothing);
    expect(find.text('没有待认领的事'), findsOneWidget);
  });

  testWidgets('侧边导航按工作关系分开计数，等待他人与团队待认领不混在一起', (tester) async {
    final store = WorkbenchStore(
      engagements: [
        _engagement(id: 'E-onme', stage: EngagementStage.delivery),
        _engagement(
          id: 'E-wait',
          client: '林实施',
          owner: '周顾问',
          stage: EngagementStage.acceptance,
          deliverables: const [
            Deliverable(id: 'd1', name: '交付文档', type: '文档', url: ''),
          ],
        ),
        _engagement(
          id: 'E-unassigned',
          owner: null,
          stage: EngagementStage.matching,
        ),
      ],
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
    expect(find.text('填写验收结论：林实施'), findsNothing);
    expect(find.text('确认方案并推进：客户甲'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, '等待他人'));
    await tester.pumpAndSettle();
    expect(find.text('填写验收结论：林实施'), findsOneWidget);
    expect(find.text('补充交付物：客户甲'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, '待认领'));
    await tester.pumpAndSettle();
    expect(find.text('确认方案并推进：客户甲'), findsOneWidget);
    expect(find.text('填写验收结论：林实施'), findsNothing);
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

  testWidgets('登记新方案走标准库契约，校验与详情展示一致', (tester) async {
    final store = WorkbenchStore(engagements: const []);
    await tester.pumpWidget(MaterialApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '登记新方案'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '登记'));
    await tester.pumpAndSettle();
    expect(find.text('请填写方案标识'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, '方案标识（name）'),
      'vibe-coding-trial',
    );
    await tester.enterText(find.widgetWithText(TextField, '标题'), 'AI 编程试点');
    await tester.enterText(
      find.widgetWithText(TextField, '一句话说明'),
      '把 AI 编程工作流落到试点团队。',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '正文（Markdown）'),
      '## 处方\n\n1. 选工具\n\n## 反馈\n\n- [ ] 换人能只照手册跑通。\n',
    );
    await tester.tap(find.widgetWithText(FilledButton, '登记'));
    await tester.pumpAndSettle();

    final stored = store.solutionByName('vibe-coding-trial');
    expect(stored, isNotNull);
    expect(stored!.id, isNotEmpty);
    expect(stored.criteria, ['换人能只照手册跑通。']);

    await _openSolution(tester, store, 'vibe-coding-trial');
    expect(find.text('AI 编程试点'), findsOneWidget);
    expect(find.text('vibe-coding-trial'), findsOneWidget);
    expect(find.text('方案正文'), findsOneWidget);
    expect(find.text('验收标准'), findsOneWidget);
    expect(find.text('· 换人能只照手册跑通。'), findsOneWidget);
  });

  testWidgets('Engagement 详情显示方案依据与验收标准，并可跳到方案', (tester) async {
    final solution = _solution(
      name: 'devops-engineering-delivery',
      title: '工程生命周期交付',
      description: '把一个工程从规划到监控按阶段逐项交付。',
      content: '## 处方\n\n1. 第一步\n\n## 反馈\n\n- [ ] 部署与运维有监控告警。\n',
    );
    final store = WorkbenchStore(
      engagements: [_engagement(solution: 'devops-engineering-delivery')],
      solutions: [solution],
      solutionAuthors: const {'devops-engineering-delivery': '林实施'},
    );
    await _openDetail(tester, store, 'E1');

    await tester.scrollUntilVisible(
      find.text('验收标准'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('方案依据'), findsOneWidget);
    expect(find.text('工程生命周期交付'), findsOneWidget);
    expect(find.text('把一个工程从规划到监控按阶段逐项交付。'), findsOneWidget);
    expect(find.text('· 部署与运维有监控告警。'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '查看方案'));
    await tester.pumpAndSettle();

    expect(find.text('方案正文'), findsOneWidget);
    expect(find.text('验收标准'), findsOneWidget);
  });
}
