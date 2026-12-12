import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtconsult_studio/models/workspace.dart';
import 'package:qtconsult_studio/screens/team_screen.dart';
import 'package:qtconsult_studio/services/provider_service.dart';

const _workspaces = [
  {
    'id': 'quanttide',
    'name': '量潮科技',
    'project_ids': ['project0'],
  },
  {
    'id': 'merchant',
    'name': '商家客户',
    'project_ids': [],
  },
];

const _projects = [
  {
    'id': '6031f219-8451-4519-9455-a50beb0e8ac8',
    'name': 'project0',
    'title': '量潮科技自我诊断',
    'workspace_id': 'quanttide',
    'tasks': [
      {'id': 'a1', 'title': '团队产能利用率不足60%', 'type': 'research'},
      {'id': 'a2', 'title': '连续3个小项目利润率为负', 'type': 'research'},
    ],
  },
];

ProviderService _service({
  Object body = _workspaces,
  int status = 200,
  String? brokenProjects,
}) {
  final client = MockClient((request) async {
    final json = brokenProjects != null && request.url.path.endsWith('/projects')
        ? brokenProjects
        : jsonEncode(body);
    return http.Response(json, status, headers: {'content-type': 'application/json'});
  });
  return ProviderService(baseUrl: 'http://provider.test', token: 't', client: client);
}

void main() {
  testWidgets('列出工作区，带项目数', (tester) async {
    await tester.pumpWidget(MaterialApp(home: TeamScreen(service: _service())));
    await tester.pumpAndSettle();

    expect(find.text('咨询团队'), findsOneWidget);
    expect(find.text('量潮科技'), findsOneWidget);
    expect(find.text('1 个项目'), findsOneWidget);
    expect(find.text('商家客户'), findsOneWidget);
    expect(find.text('暂无项目'), findsOneWidget);
  });

  testWidgets('选中工作区后看其项目', (tester) async {
    final service = ProviderService(
      baseUrl: 'http://provider.test',
      token: 't',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/projects')) {
          return http.Response(jsonEncode(_projects), 200,
              headers: {'content-type': 'application/json'});
        }
        return http.Response(jsonEncode(_workspaces), 200,
            headers: {'content-type': 'application/json'});
      }),
    );

    await tester.pumpWidget(MaterialApp(home: TeamScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('量潮科技'));
    await tester.pumpAndSettle();

    expect(find.text('量潮科技自我诊断'), findsOneWidget);
    expect(find.text('2 张任务卡'), findsOneWidget);
  });

  testWidgets('工作区拿不到时给重试，不静默留白', (tester) async {
    await tester.pumpWidget(MaterialApp(home: TeamScreen(service: _service(status: 503))));
    await tester.pumpAndSettle();

    expect(find.text('provider 正在唤醒，稍后再试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('工作区为空时给空态文案', (tester) async {
    await tester.pumpWidget(MaterialApp(home: TeamScreen(service: _service(body: const []))));
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有工作区'), findsOneWidget);
  });

  testWidgets('项目拿不到时给重试，不静默留白', (tester) async {
    final service = ProviderService(
      baseUrl: 'http://provider.test',
      token: 't',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/projects')) {
          return http.Response('{"code":"unavailable"}', 503,
              headers: {'content-type': 'application/json'});
        }
        return http.Response(jsonEncode(_workspaces), 200,
            headers: {'content-type': 'application/json'});
      }),
    );

    await tester.pumpWidget(MaterialApp(home: TeamScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('量潮科技'));
    await tester.pumpAndSettle();

    expect(find.text('重试'), findsOneWidget);
  });

  test('解析工作区与项目，缺字段不炸', () {
    final workspace = Workspace.fromJson(const {'id': 'w1', 'name': '甲'});
    expect(workspace.id, 'w1');
    expect(workspace.projectIds, isEmpty);

    final project = Project.fromJson(const {'name': 'p1'});
    expect(project.title, '');
    expect(project.taskCount, 0);
  });
}
