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
        'read': {'passed': true, 'by': '顾问甲', 'at': '2026-12-09T01:00:00Z'},
      },
    },
  ],
};

const _solutions = {
  'solutions': [
    {
      'slug': 'vibe-working',
      'name': 'AI 办公平台选择',
      'slots': {'storage': '存储单元', 'compute': '计算单元', 'connector': '连接器'},
      'acceptance': [
        {'id': 'read', 'standard': '读得到自己的文档。'},
        {'id': 'write', 'standard': '写回刷新还在。'},
        {'id': 'handover', 'standard': '换人能跑通。'},
      ],
    },
  ],
};

ProviderService _service({required Map<String, dynamic> body, int status = 200}) {
  final client = MockClient((request) async {
    if (request.url.path.endsWith('/claims/all')) {
      return http.Response(jsonEncode(status == 200 ? body : {'error': 'boom'}), status,
          headers: {'content-type': 'application/json'});
    }
    return http.Response(jsonEncode(_solutions), 200, headers: {'content-type': 'application/json'});
  });
  return ProviderService(baseUrl: 'http://provider.test', token: 't', client: client);
}

void main() {
  testWidgets('台账列出认领、企业与验收进度', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ClaimsScreen(service: _service(body: _claims))));
    await tester.pumpAndSettle();

    expect(find.text('认领台账'), findsOneWidget);
    expect(find.text('AI 办公平台选择'), findsOneWidget);
    expect(find.textContaining('量潮科技'), findsOneWidget);
    expect(find.textContaining('飞书云文档 / WorkBuddy / 飞书连接器'), findsOneWidget);
    expect(find.text('待验 1/3'), findsOneWidget);
  });

  testWidgets('拉不到台账时给重试，不静默显示空清单', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ClaimsScreen(service: _service(body: _claims, status: 503))),
    );
    await tester.pumpAndSettle();

    expect(find.text('重试'), findsOneWidget);
  });
}
