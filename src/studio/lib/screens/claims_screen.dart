import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../services/provider_service.dart';
import 'feedback_screen.dart';
import 'team_screen.dart';

/// 我的认领：登录用户自己认领的方案、接入的产品、验收到哪一步。
/// 只读——判定归认领人自己，Studio 不代判、不复核。
class ClaimsScreen extends StatefulWidget {
  /// 认领页：把 provider 下发的本人认领与方案契约拼成一张清单。
  const ClaimsScreen({super.key, required this.service, this.onLogout});

  /// provider 读入口。
  final ProviderService service;

  /// 退出登录。
  final VoidCallback? onLogout;

  @override
  State<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends State<ClaimsScreen> {
  late Future<_Ledger> _ledger;

  @override
  void initState() {
    super.initState();
    _ledger = _load();
  }

  Future<_Ledger> _load() async {
    final claims = await widget.service.fetchClaims();
    final solutions = await widget.service.fetchSolutions();
    final byProduct = {for (final s in solutions) s.name: s};
    return _Ledger(claims: claims, solutions: byProduct);
  }

  void _reload() => setState(() => _ledger = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的认领'),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TeamScreen(service: widget.service),
              ),
            ),
            icon: const Icon(Icons.groups_outlined),
            tooltip: '咨询团队',
          ),
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => FeedbackScreen(service: widget.service),
              ),
            ),
            icon: const Icon(Icons.feedback_outlined),
            tooltip: '实施反馈',
          ),
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: '刷新'),
          if (widget.onLogout != null)
            IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout), tooltip: '退出登录'),
        ],
      ),
      body: FutureBuilder<_Ledger>(
        future: _ledger,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${snapshot.error}'),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _reload, child: const Text('重试')),
                ],
              ),
            );
          }
          final ledger = snapshot.data!;
          if (ledger.claims.isEmpty) {
            return const Center(child: Text('你还没有认领方案'));
          }
          return ListView.separated(
            itemCount: ledger.claims.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final claim = ledger.claims[index];
              final solution = ledger.solutions[claim.solution];
              final criteria = solution?.criteria ?? const <String>[];
              return ListTile(
                title: Text(solution?.title ?? claim.solution),
                subtitle: Text(
                  '${claim.org.isEmpty ? '未填企业' : claim.org} · '
                  '${claim.storage} / ${claim.compute} / ${claim.connector}\n'
                  '认领人 ${claim.username} · ${claim.createdAt}',
                ),
                isThreeLine: true,
                trailing: Text(
                  claim.verdict(criteria),
                  style: TextStyle(
                    color: claim.passedFor(criteria) ? Colors.green[700] : Colors.orange[800],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Ledger {
  const _Ledger({required this.claims, required this.solutions});

  final List<Claim> claims;
  final Map<String, Solution> solutions;
}
