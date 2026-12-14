import 'package:flutter/material.dart';

import 'screens/claims_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/provider_service.dart';

/// 量潮咨询 Studio：登录后看自己认领的方案。
/// 判定归认领人自己，Studio 只读，不提供复核，也没有共享写令牌。
class StudioApp extends StatefulWidget {
  /// 构造 Studio 外壳。
  const StudioApp({
    super.key,
    required this.auth,
    required this.providerUrl,
    required this.solutionsUrl,
  });

  /// 身份云登录入口。
  final AuthService auth;

  /// provider 基址（认领、反馈、看板）。
  final String providerUrl;

  /// qtcloud-consult 数据面基址（方案契约）。
  final String solutionsUrl;

  @override
  State<StudioApp> createState() => _StudioAppState();
}

class _StudioAppState extends State<StudioApp> {
  String? _token;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮咨询 Studio',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF10356B),
        useMaterial3: true,
      ),
      home: _home(),
    );
  }

  Widget _home() {
    if (widget.providerUrl.isEmpty || widget.solutionsUrl.isEmpty) {
      return const _NotConfigured();
    }
    final token = _token;
    if (token == null) {
      return LoginScreen(
        auth: widget.auth,
        onLoggedIn: (value) => setState(() => _token = value),
      );
    }
    return ClaimsScreen(
      service: ProviderService(
        baseUrl: widget.providerUrl,
        solutionsBaseUrl: widget.solutionsUrl,
        token: token,
      ),
      onLogout: () => setState(() => _token = null),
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
          'QTCLOUD_CONSULT_PROVIDER_URL=https://<data-plane> \\\n'
          'QTCONSULT_AUTH_BASE_URL=https://<identity>/qtcloud-auth \\\n'
          'dart run environment_config:generate',
        ),
      ),
    );
  }
}
