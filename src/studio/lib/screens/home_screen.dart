import 'package:flutter/material.dart';

import '../interaction/work_item.dart';
import '../interaction/work_item_projection.dart';
import '../stores/workbench_store.dart';
import '../widgets/solution_form_dialog.dart';
import 'workspace_view.dart';

/// Studio 首页：侧边导航按工作关系切换分区，底部显示当前身份与登记入口。
class HomeScreen extends StatefulWidget {
  /// 构造首页。
  const HomeScreen({super.key, required this.store, this.actor = '林实施'});

  /// 工作台台账。
  final WorkbenchStore store;

  /// 当前身份。
  final String actor;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  WorkspaceSection _section = WorkspaceSection.onMe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final workspace = buildWorkspace(
            engagements: widget.store.engagements,
            solutions: widget.store.solutions,
            actor: widget.actor,
            evaluatedAt: DateTime.now(),
          );
          final onMe = _forRelationship(workspace, WorkRelationship.onMe);
          final waiting = _forRelationship(
            workspace,
            WorkRelationship.waitingOnOthers,
          );
          final unassigned = _forRelationship(
            workspace,
            WorkRelationship.unassigned,
          );
          return Row(
            children: [
              SizedBox(
                width: 220,
                child: Material(
                  color: scheme.surfaceContainerLow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _brand(context),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 8),
                          children: [
                            _groupLabel(context, '我的工作'),
                            _navItem(
                              context,
                              WorkspaceSection.onMe,
                              Icons.assignment_outlined,
                              '待我处理',
                              onMe,
                            ),
                            _navItem(
                              context,
                              WorkspaceSection.waitingOnOthers,
                              Icons.hourglass_empty,
                              '等待他人',
                              waiting,
                            ),
                            const SizedBox(height: 8),
                            _groupLabel(context, '团队'),
                            _navItem(
                              context,
                              WorkspaceSection.unassigned,
                              Icons.person_search_outlined,
                              '待认领',
                              unassigned,
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: OutlinedButton.icon(
                          onPressed: () => _register(context),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('登记新方案'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '当前身份 · ${widget.actor}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: WorkspaceView(
                  store: widget.store,
                  actor: widget.actor,
                  section: _section,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<ActorWorkItem> _forRelationship(
    List<ActorWorkItem> workspace,
    WorkRelationship relationship,
  ) {
    return [
      for (final entry in workspace)
        if (entry.relationship == relationship) entry,
    ];
  }

  Widget _brand(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Row(
        children: [
          Icon(Icons.layers_outlined, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '量潮咨询 Studio',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupLabel(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _navItem(
    BuildContext context,
    WorkspaceSection section,
    IconData icon,
    String label,
    List<ActorWorkItem> items,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final urgent = items.any((entry) {
      final risk = entry.item.primaryRisk;
      return risk == RiskFlag.blocked || risk == RiskFlag.overdue;
    });
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        selected: _section == section,
        selectedTileColor: scheme.secondaryContainer,
        selectedColor: scheme.onSecondaryContainer,
        leading: Icon(icon, size: 20),
        title: Text(label),
        trailing: items.isEmpty
            ? null
            : _countBadge(context, section, items.length, urgent: urgent),
        onTap: () => setState(() => _section = section),
      ),
    );
  }

  Widget _countBadge(
    BuildContext context,
    WorkspaceSection section,
    int count, {
    required bool urgent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('nav-${section.name}-count'),
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: urgent ? scheme.errorContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: urgent ? scheme.onErrorContainer : scheme.onSurfaceVariant,
        ),
      ),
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
    if (widget.store.solutionByName(result.name) != null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('同名方案已存在')));
      return;
    }
    widget.store.registerSolution(
      name: result.name,
      direction: result.direction,
      summary: result.summary,
      source: result.source,
      steps: result.steps,
    );
  }
}
