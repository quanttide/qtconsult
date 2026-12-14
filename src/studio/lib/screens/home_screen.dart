import 'package:flutter/material.dart';

import '../stores/workbench_store.dart';
import 'engagement_list_view.dart';
import 'solution_list_view.dart';

/// Studio 首页：工作台与方案管理两个页签。
class HomeScreen extends StatelessWidget {
  /// 构造首页。
  const HomeScreen({super.key, required this.store});

  /// 工作台台账。
  final WorkbenchStore store;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('量潮咨询 Studio'),
          bottom: const TabBar(
            tabs: [
              Tab(text: '工作台'),
              Tab(text: '方案管理'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            EngagementListView(store: store),
            SolutionListView(store: store),
          ],
        ),
      ),
    );
  }
}
