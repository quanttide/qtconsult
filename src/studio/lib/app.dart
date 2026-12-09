import 'package:flutter/material.dart';

import 'screens/claims_screen.dart';
import 'services/provider_service.dart';

/// 量潮咨询 Studio：内部管理面。
/// 只管 Lite 产生的事实——认领台账与验收复核；方案契约与客户入口都不在这里。
class StudioApp extends StatelessWidget {
  /// 构造 Studio 外壳。
  const StudioApp({super.key, required this.service});

  /// provider 读写入口。
  final ProviderService service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮咨询 Studio',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF10356B), useMaterial3: true),
      home: service.configured
          ? ClaimsScreen(service: service)
          : const _NotConfigured(),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('量潮咨询 Studio')),
      body: const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          '未配置 provider 地址。\n\n'
          '构建前生成环境配置：\n'
          'QTCONSULT_PROVIDER_URL=https://<provider> \\\n'
          'QTCONSULT_API_TOKEN=<令牌> \\\n'
          'dart run environment_config:generate',
        ),
      ),
    );
  }
}
