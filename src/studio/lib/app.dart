import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'stores/workbench_store.dart';

/// 量潮咨询 Studio：按阶段推进的 Engagement 工作台与方案管理。
class StudioApp extends StatefulWidget {
  /// 构造 Studio 外壳；可注入台账用于测试。
  const StudioApp({super.key, this.store, this.actor = '林实施'});

  /// 工作台台账；不传时装载样例数据。
  final WorkbenchStore? store;

  /// 当前身份；原型阶段固定，接入身份云后替换。
  final String actor;

  @override
  State<StudioApp> createState() => _StudioAppState();
}

class _StudioAppState extends State<StudioApp> {
  late final WorkbenchStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? WorkbenchStore();
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮咨询 Studio',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF10356B),
        useMaterial3: true,
      ),
      home: HomeScreen(store: _store, actor: widget.actor),
    );
  }
}
