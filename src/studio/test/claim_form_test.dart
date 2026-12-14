import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtconsult_studio/screens/claims_screen.dart';
import 'package:qtconsult_studio/services/provider_service.dart';

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _row(Map<String, dynamic> body) => {
  'solution': body['solution'],
  'org': body['org'],
  'storage': body['storage'],
  'compute': body['compute'],
  'connector': body['connector'],
  'owner': 'sub-1',
  'username': '顾问甲',
  'created_at': '2026-12-12T00:00:00Z',
  'marks': <String, dynamic>{},
};

/// 假 provider：`GET /solutions` 给一份方案清单，`POST /claims` 收下并回一条，
/// `GET /claims` 返回当前台账（新建成功后台账会变长）。
class _FakeProvider {
  _FakeProvider({
    this.submitStatus = 201,
    this.solutionsStatus = 200,
    this.alreadyRegistered = false,
  }) {
    if (alreadyRegistered) {
      rows.add(
        _row(const {
          'solution': 'vibe-working',
          'org': '量潮科技',
          'storage': '飞书云文档',
          'compute': 'WorkBuddy',
          'connector': '飞书连接器',
        }),
      );
    }
  }

  /// POST /claims 的响应状态码。
  final int submitStatus;

  /// GET /solutions 的响应状态码；可中途改回 200，观察清单恢复后的行为。
  int solutionsStatus;

  /// 该方案此前已登记过：POST 回 created=false 与既有记录。
  final bool alreadyRegistered;

  /// 当前台账（GET /claims 读的就是它）。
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
    if (request.method == 'POST' && path == '/claims') {
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      submitted.add(body);
      if (hold != null) await hold!.future;
      if (submitStatus != 201) return _json({'error': 'boom'}, submitStatus);
      if (alreadyRegistered) {
        return _json({'claim': rows.first, 'created': false}, 200);
      }
      final row = _row(body);
      rows.insert(0, row);
      return _json({'claim': row, 'created': true}, 201);
    }
    if (request.method == 'GET' && path == '/claims') {
      return _json({'claims': rows}, 200);
    }
    return _json({'error': 'not found'}, 404);
  });

  ProviderService get service => ProviderService(
    baseUrl: 'http://provider.test',
    token: 't',
    client: client,
  );
}

/// 起台账页。
Future<void> _openLedger(WidgetTester tester, _FakeProvider fake) async {
  await tester.pumpWidget(
    MaterialApp(home: ClaimsScreen(service: fake.service)),
  );
  await tester.pumpAndSettle();
}

/// 起台账页，点浮动按钮进登记表单。
Future<void> _openForm(WidgetTester tester, _FakeProvider fake) async {
  await _openLedger(tester, fake);
  await tester.tap(find.widgetWithText(FloatingActionButton, '登记认领'));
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
  testWidgets('方案与企业名必填：前端先挡，不发请求', (tester) async {
    final fake = _FakeProvider();
    await _openForm(tester, fake);

    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('请选择一个方案'), findsOneWidget);
    expect(find.text('请填企业名'), findsOneWidget);
    expect(fake.submitted, isEmpty);
  });

  testWidgets('created=true 后关表单并刷新出台账项', (tester) async {
    final fake = _FakeProvider();
    await _openLedger(tester, fake);
    expect(find.text('你还没有认领方案'), findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, '登记认领'));
    await tester.pumpAndSettle();

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '企业名'), '量潮科技');
    await tester.enterText(
      find.widgetWithText(TextFormField, '存储产品（选填）'),
      '飞书云文档',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '算力产品（选填）'),
      'WorkBuddy',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '连接器（选填）'),
      '飞书连接器',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    final body = fake.submitted.single;
    expect(body['solution'], 'vibe-working');
    expect(body['org'], '量潮科技');
    expect(body['storage'], '飞书云文档');
    expect(body['compute'], 'WorkBuddy');
    expect(body['connector'], '飞书连接器');
    expect(body.containsKey('owner'), isFalse);

    expect(find.text('我的认领'), findsOneWidget);
    expect(find.text('你还没有认领方案'), findsNothing);
    expect(find.text('共鸣工作法'), findsOneWidget);
    expect(find.textContaining('量潮科技'), findsOneWidget);
    expect(find.textContaining('飞书云文档 / WorkBuddy / 飞书连接器'), findsOneWidget);
  });

  testWidgets('created=false 时明确提示本次未覆盖，台账不多一项', (tester) async {
    final fake = _FakeProvider(alreadyRegistered: true);
    await _openForm(tester, fake);

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '企业名'), '量潮科技');
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('该企业已登记此方案，本次未覆盖'), findsOneWidget);
    expect(fake.rows.length, 1);
    expect(find.text('共鸣工作法'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('提交失败给错误提示，表单内容不丢', (tester) async {
    final fake = _FakeProvider(submitStatus: 503);
    await _openForm(tester, fake);

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '企业名'), '量潮科技');
    await tester.enterText(
      find.widgetWithText(TextFormField, '存储产品（选填）'),
      '飞书云文档',
    );
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(find.text('provider 正在唤醒，稍后再试'), findsOneWidget);
    expect(find.text('量潮科技'), findsOneWidget);
    expect(find.text('飞书云文档'), findsOneWidget);
    expect(find.text('共鸣工作法'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '提交'))
          .onPressed,
      isNotNull,
    );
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
    await tester.enterText(find.widgetWithText(TextFormField, '企业名'), '量潮科技');
    fake.solutionsStatus = 200;
    await tester.tap(find.widgetWithText(FilledButton, '提交'));
    await tester.pumpAndSettle();

    expect(fake.submitted.single['solution'], 'vibe-working');
    expect(fake.submitted.single['org'], '量潮科技');
    expect(find.text('我的认领'), findsOneWidget);
    expect(find.textContaining('量潮科技'), findsOneWidget);
  });

  testWidgets('提交中按钮禁用，不重复发请求', (tester) async {
    final fake = _FakeProvider()..hold = Completer<void>();
    await _openForm(tester, fake);

    await _pickSolution(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '企业名'), '量潮科技');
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
    expect(find.text('共鸣工作法'), findsOneWidget);
  });
}
