import 'dart:async';
import 'dart:convert';

// Flutter 自带同名 Feedback，隐藏它以免与本仓的模型撞名。
import 'package:flutter/material.dart' hide Feedback;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtconsult_studio/screens/feedback_screen.dart';
import 'package:qtconsult_studio/services/provider_service.dart';

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// 假 provider：`GET /solutions` 给一份方案清单，`POST /feedbacks` 收下并回一条，
/// `GET /feedbacks` 返回当前清单（提交成功后清单会变长）。
class _FakeProvider {
  _FakeProvider({this.submitStatus = 201, this.solutionsStatus = 200});

  /// POST /feedbacks 的响应状态码。
  final int submitStatus;

  /// GET /solutions 的响应状态码。
  final int solutionsStatus;

  /// 当前反馈清单（GET 读的就是它）。
  final List<Map<String, dynamic>> rows = [];

  /// 实际收到的请求体，按提交顺序。
  final List<Map<String, dynamic>> submitted = [];

  /// 非空时卡住提交，用来观察提交中的界面状态。
  Completer<void>? hold;

  late final http.Client client = MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'GET' && path == '/solutions') {
      if (solutionsStatus != 200) {
        return _json({'error': 'boom'}, solutionsStatus);
      }
      return _json([
        {
          'name': 'vibe-working',
          'title': '共鸣工作法',
          'description': '',
          'content': '',
        },
      ], 200);
    }
    if (request.method == 'POST' && path == '/feedbacks') {
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      submitted.add(body);
      if (hold != null) await hold!.future;
      if (submitStatus != 201) return _json({'error': 'boom'}, submitStatus);
      final row = <String, dynamic>{
        'id': 'new-1',
        'solution': body['solution'],
        'enterprise': body['enterprise'],
        'effect': body['effect'],
        'artifacts': body['artifacts'],
        'issues': body['issues'],
        'submitted_by': 'sub-1',
        'submitted_by_name': '顾问甲',
        'submitted_at': '2026-12-11T08:00:00Z',
      };
      rows.insert(0, row);
      return _json({'feedback': row}, 201);
    }
    if (request.method == 'GET' && path == '/feedbacks') {
      return _json({'feedbacks': rows}, 200);
    }
    return _json({'error': 'not found'}, 404);
  });

  ProviderService get service => ProviderService(
    baseUrl: 'http://provider.test',
    token: 't',
    client: client,
  );
}

/// 起列表页。
Future<void> _openList(WidgetTester tester, _FakeProvider fake) async {
  await tester.pumpWidget(
    MaterialApp(home: FeedbackScreen(service: fake.service)),
  );
  await tester.pumpAndSettle();
}

/// 起列表页，点浮动按钮进表单。
Future<void> _openForm(WidgetTester tester, _FakeProvider fake) async {
  await _openList(tester, fake);
  await tester.tap(find.widgetWithText(FloatingActionButton, '提交反馈'));
  await tester.pumpAndSettle();
}

/// 下拉里选方案（清单拉得到时走这条）。
Future<void> _pickSolution(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('共鸣工作法').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('方案与实际效果必填：前端先挡，不发请求', (tester) async {
    final fake = _FakeProvider();
    await _openForm(tester, fake);

    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('请选择一个方案'), findsOneWidget);
    expect(find.text('请填实际效果'), findsOneWidget);
    expect(fake.submitted, isEmpty);
    expect(find.text('提交实施反馈'), findsOneWidget);
  });

  testWidgets('提交成功后回到列表并刷新出刚提交那条', (tester) async {
    final fake = _FakeProvider();
    await _openList(tester, fake);
    expect(find.textContaining('还没有实施反馈'), findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, '提交反馈'));
    await tester.pumpAndSettle();

    await _pickSolution(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, '企业（选填）'),
      '量潮科技',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '实际效果'),
      '文档读得到、写回刷新还在，换人也能跑通。',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '成果文档链接（选填）'),
      'https://example.test/1\n\n  https://example.test/2  \n',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    final body = fake.submitted.single;
    expect(body['solution'], 'vibe-working');
    expect(body['enterprise'], '量潮科技');
    expect(body['effect'], '文档读得到、写回刷新还在，换人也能跑通。');
    expect(body['artifacts'], [
      'https://example.test/1',
      'https://example.test/2',
    ]);
    expect(body.containsKey('submitted_by'), isFalse);

    expect(find.text('实施反馈'), findsOneWidget);
    expect(find.textContaining('vibe-working · 量潮科技'), findsOneWidget);
    expect(find.textContaining('换人也能跑通'), findsOneWidget);
  });

  testWidgets('提交失败给错误提示，表单内容不丢', (tester) async {
    final fake = _FakeProvider(submitStatus: 503);
    await _openForm(tester, fake);

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '实际效果'), '效果原文');
    await tester.enterText(
      find.widgetWithText(TextFormField, '成果文档链接（选填）'),
      'https://example.test/1',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('provider 正在唤醒，稍后再试'), findsOneWidget);
    expect(find.text('提交实施反馈'), findsOneWidget);
    expect(find.text('效果原文'), findsOneWidget);
    expect(find.text('https://example.test/1'), findsOneWidget);
    expect(find.text('共鸣工作法'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '提交'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('提交中按钮禁用，不重复发请求', (tester) async {
    final fake = _FakeProvider()..hold = Completer<void>();
    await _openForm(tester, fake);

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '实际效果'), '效果原文');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pump();

    expect(find.text('提交中…'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.tap(find.text('提交中…'), warnIfMissed: false);
    await tester.pump();
    expect(fake.submitted.length, 1);

    fake.hold!.complete();
    await tester.pumpAndSettle();
    expect(fake.submitted.length, 1);
    expect(find.textContaining('vibe-working'), findsOneWidget);
  });

  testWidgets('方案清单取不到时降级为手填并提示', (tester) async {
    final fake = _FakeProvider(solutionsStatus: 503);
    await _openForm(tester, fake);

    expect(find.textContaining('方案清单没取到'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();
    expect(find.text('请填方案名'), findsOneWidget);
    expect(fake.submitted, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, '方案'),
      'vibe-working',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '实际效果'),
      '手填也能提交',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(fake.submitted.single['solution'], 'vibe-working');
    expect(fake.submitted.single['artifacts'], isEmpty);
    expect(find.textContaining('手填也能提交'), findsOneWidget);
  });
}
