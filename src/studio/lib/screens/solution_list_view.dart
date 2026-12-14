import 'package:flutter/material.dart';

import '../stores/workbench_store.dart';
import '../widgets/solution_form_dialog.dart';
import 'solution_detail_screen.dart';

/// 方案管理页签：列出全部方案与当前状态。
class SolutionListView extends StatelessWidget {
  /// 构造方案列表。
  const SolutionListView({super.key, required this.store});

  /// 工作台台账。
  final WorkbenchStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final solutions = store.solutions;
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _register(context),
                  icon: const Icon(Icons.add),
                  label: const Text('登记新方案'),
                ),
              ),
            ),
            if (solutions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('还没有方案')),
              ),
            for (final solution in solutions) ...[
              ListTile(
                key: ValueKey(solution.name),
                title: Text(solution.name),
                subtitle: Text(
                  '${solution.direction} · 当前 ${solution.currentVersion.version} · '
                  '在用 ${store.engagementsForSolution(solution.name).length} 个',
                ),
                trailing: Text(
                  solution.status.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SolutionDetailScreen(
                      store: store,
                      solutionName: solution.name,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
          ],
        );
      },
    );
  }

  Future<void> _register(BuildContext context) async {
    final result =
        await showDialog<
          ({
            String name,
            String direction,
            String summary,
            String source,
            List<String> steps,
          })
        >(context: context, builder: (_) => const SolutionFormDialog());
    if (result == null) return;
    if (store.solutionByName(result.name) != null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('同名方案已存在')));
      return;
    }
    store.registerSolution(
      name: result.name,
      direction: result.direction,
      summary: result.summary,
      source: result.source,
      steps: result.steps,
    );
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SolutionDetailScreen(store: store, solutionName: result.name),
      ),
    );
  }
}
