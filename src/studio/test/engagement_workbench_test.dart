import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtconsult_studio/stores/engagement_store.dart';
import 'package:qtconsult_studio/models/engagement.dart';
import 'package:qtconsult_studio/screens/engagement_detail_screen.dart';
import 'package:qtconsult_studio/screens/engagement_list_screen.dart';

Engagement _engagement({
  String id = 'E1',
  EngagementStage stage = EngagementStage.delivery,
  List<EngagementStep> steps = const [],
  List<Deliverable> deliverables = const [],
  List<Acceptance> acceptances = const [],
  List<EngagementFeedback> feedbacks = const [],
}) {
  return Engagement(
    id: id,
    solution: '方案甲',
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

Future<void> _openDetail(
  WidgetTester tester,
  EngagementStore store,
  String id,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: EngagementDetailScreen(store: store, engagementId: id),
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

  testWidgets('列表按阶段分组，点开进详情', (tester) async {
    final store = EngagementStore(
      engagements: [
        _engagement(id: 'E1', stage: EngagementStage.delivery),
        _engagement(id: 'E2', stage: EngagementStage.acceptance),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: EngagementListScreen(store: store)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Engagement 工作台'), findsOneWidget);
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
    final store = EngagementStore(engagements: [_engagement()]);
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
    final store = EngagementStore(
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
    expect(find.text('实施反馈'), findsOneWidget);
    expect(find.text('验收通过后才能推进到反馈阶段'), findsNothing);
  });

  testWidgets('反馈提交后能推进到沉淀，沉淀是终点', (tester) async {
    final store = EngagementStore(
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
}
