import 'dart:convert';

// Flutter 自带同名 Feedback，隐藏它以免与本仓的模型撞名。
import 'package:flutter/material.dart' hide Feedback;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtconsult_studio/models/feedback.dart';
import 'package:qtconsult_studio/screens/feedback_screen.dart';
import 'package:qtconsult_studio/services/provider_service.dart';

const _feedbacks = {
  'feedbacks': [
    {
      'id': '20261210-aaaa',
      'solution': 'vibe-working',
      'enterprise': '量潮科技',
      'effect': '三个单元装好之后，文档读得到、写回刷新还在，换人也能跑通。',
      'artifacts': ['https://example.test/artifacts/1'],
      'issues': '飞书连接器偶尔掉权限。',
      'submitted_by': 'sub-1',
      'submitted_by_name': '顾问甲',
      'submitted_at': '2026-12-10T08:00:00Z',
    },
    {
      'id': '20261210-bbbb',
      'solution': 'vibe-working',
      'enterprise': '',
      'effect': '',
      'artifacts': [],
      'issues': '',
      'submitted_by': '',
      'submitted_by_name': '',
      'submitted_at': '',
    },
  ],
};

ProviderService _service({Object body = _feedbacks, int status = 200}) {
  final client = MockClient((request) async {
    return http.Response(
      jsonEncode(status == 200 ? body : {'error': 'boom'}),
      status,
      headers: {'content-type': 'application/json'},
    );
  });
  return ProviderService(baseUrl: 'http://provider.test', token: 't', client: client);
}

void main() {
  testWidgets('列出方案、企业与效果摘要', (tester) async {
    await tester.pumpWidget(MaterialApp(home: FeedbackScreen(service: _service())));
    await tester.pumpAndSettle();

    expect(find.text('实施反馈'), findsOneWidget);
    expect(find.textContaining('vibe-working · 量潮科技'), findsOneWidget);
    expect(find.textContaining('三个单元装好之后'), findsOneWidget);
    expect(find.textContaining('2026-12-10T08:00:00Z'), findsOneWidget);
  });

  testWidgets('反馈为空时给空态文案', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: FeedbackScreen(service: _service(body: const {'feedbacks': []}))),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有实施反馈'), findsOneWidget);
  });

  testWidgets('拉不到反馈时给重试，不静默留白', (tester) async {
    await tester.pumpWidget(MaterialApp(home: FeedbackScreen(service: _service(status: 503))));
    await tester.pumpAndSettle();

    expect(find.text('provider 正在唤醒，稍后再试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('点开一条看详情：效果全文、成果链接、问题反馈', (tester) async {
    await tester.pumpWidget(MaterialApp(home: FeedbackScreen(service: _service())));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('vibe-working · 量潮科技'));
    await tester.pumpAndSettle();

    expect(find.textContaining('换人也能跑通'), findsOneWidget);
    expect(find.text('https://example.test/artifacts/1'), findsOneWidget);
    expect(find.text('飞书连接器偶尔掉权限。'), findsOneWidget);
    expect(find.text('顾问甲 · 2026-12-10T08:00:00Z'), findsOneWidget);
  });

  testWidgets('详情缺字段时给占位文案', (tester) async {
    await tester.pumpWidget(MaterialApp(home: FeedbackScreen(service: _service())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('vibe-working'));
    await tester.pumpAndSettle();

    expect(find.text('未填企业'), findsOneWidget);
    expect(find.text('未填效果说明'), findsOneWidget);
    expect(find.text('未附成果链接'), findsOneWidget);
    expect(find.text('暂无问题反馈'), findsOneWidget);
  });

  test('解析反馈，缺字段不炸', () {
    final feedback = Feedback.fromJson(const {'id': 'f1', 'solution': 'vibe-working'});
    expect(feedback.id, 'f1');
    expect(feedback.artifacts, isEmpty);
    expect(feedback.effect, '');
    expect(feedback.submitter, '');
  });
}
