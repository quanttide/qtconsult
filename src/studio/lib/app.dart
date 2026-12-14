import 'package:flutter/material.dart';

import 'stores/engagement_store.dart';
import 'screens/engagement_list_screen.dart';

/// 量潮咨询 Studio：按阶段推进的 Engagement 工作台。
class StudioApp extends StatefulWidget {
  /// 构造 Studio 外壳；可注入台账用于测试。
  const StudioApp({super.key, this.store});

  /// Engagement 台账；不传时装载样例数据。
  final EngagementStore? store;

  @override
  State<StudioApp> createState() => _StudioAppState();
}

class _StudioAppState extends State<StudioApp> {
  late final EngagementStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? EngagementStore();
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
      home: EngagementListScreen(store: _store),
    );
  }
}
