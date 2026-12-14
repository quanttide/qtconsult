import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtconsult_studio/screens/claims_screen.dart';
import 'package:qtconsult_studio/services/provider_service.dart';

const _claims = {
  'claims': [
    {
      'solution': 'vibe-working',
      'org': '量潮科技',
      'storage': '飞书云文档',
      'compute': 'WorkBuddy',
      'connector': '飞书连接器',
      'owner': 'sub-1',
      'username': '顾问甲',
      'created_at': '2026-12-09T00:00:00Z',
      'marks': {
        '读得到自己的文档。': {
          'passed': true,
          'by': '顾问甲',
          'at': '2026-12-09T01:00:00Z',
        },
      },
    },
  ],
};

const _solutions = [
  {
    'id': '75439bbd-6949-40b3-955c-c9ded90be30c',
    'name': 'vibe-working',
    'title': 'AI 办公平台选择',
    'description': '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
    'content':
        '## 验收\n\n'
        '- [ ] 读得到自己的文档。\n'
        '- [ ] 写回刷新还在。\n'
        '- [ ] 换人能跑通。\n',
  },
];

ProviderService _service({
  required Map<String, dynamic> body,
  int status = 200,
}) {
  final client = MockClient((request) async {
    if (request.url.path.endsWith('/claims')) {
      return http.Response(
        jsonEncode(status == 200 ? body : {'error': 'boom'}),
        status,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response(
      jsonEncode(_solutions),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  return ProviderService(
    baseUrl: 'http://provider.test',
    token: 't',
    client: client,
  );
}

void main() {
  testWidgets('列出本人认领、企业与验收进度', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ClaimsScreen(service: _service(body: _claims)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的认领'), findsOneWidget);
    expect(find.text('AI 办公平台选择'), findsOneWidget);
    expect(find.textContaining('量潮科技'), findsOneWidget);
    expect(find.textContaining('飞书云文档 / WorkBuddy / 飞书连接器'), findsOneWidget);
    expect(find.text('待验 1/3'), findsOneWidget);
  });

  testWidgets('拉不到台账时给重试，不静默显示空清单', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ClaimsScreen(service: _service(body: _claims, status: 503)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('方案走独立数据面基址并读裸数组', (tester) async {
    final requested = <String>[];
    final client = MockClient((request) async {
      requested.add('${request.url.host}${request.url.path}');
      if (request.url.path.endsWith('/claims')) {
        return http.Response(
          jsonEncode(_claims),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/solutions')) {
        return http.Response(
          jsonEncode(_solutions),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"error":"not found"}', 404);
    });
    final service = ProviderService(
      baseUrl: 'http://provider.test',
      solutionsBaseUrl: 'http://dataplane.test',
      token: 't',
      client: client,
    );

    await tester.pumpWidget(MaterialApp(home: ClaimsScreen(service: service)));
    await tester.pumpAndSettle();

    expect(
      requested,
      containsAll(['provider.test/claims', 'dataplane.test/solutions']),
    );
    expect(find.text('AI 办公平台选择'), findsOneWidget);
  });
}
