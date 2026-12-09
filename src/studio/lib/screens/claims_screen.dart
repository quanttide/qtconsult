import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../services/provider_service.dart';
import 'claim_review_screen.dart';

/// 认领台账：谁认领了哪个方案、接入什么产品、验收到哪一步。
/// 数据是 Lite 产生的现场事实，这里只读与复核，不代企业认领。
class ClaimsScreen extends StatefulWidget {
  /// 台账页：把 provider 的认领记录与方案契约拼成一张清单。
  const ClaimsScreen({super.key, required this.service});

  /// provider 读写入口。
  final ProviderService service;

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
    final byProduct = {for (final s in solutions) s.slug: s};
    return _Ledger(claims: claims, solutions: byProduct);
  }

  void _reload() => setState(() => _ledger = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('认领台账'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: '刷新'),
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
            return const Center(child: Text('还没有企业认领方案'));
          }
          return ListView.separated(
            itemCount: ledger.claims.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final claim = ledger.claims[index];
              final solution = ledger.solutions[claim.solution];
              final total = solution?.acceptance.length ?? 0;
              return ListTile(
                title: Text(solution?.name ?? claim.solution),
                subtitle: Text(
                  '${claim.org.isEmpty ? '未填企业' : claim.org} · '
                  '${claim.storage} / ${claim.compute} / ${claim.connector}\n'
                  '认领人 ${claim.username} · ${claim.createdAt}',
                ),
                isThreeLine: true,
                trailing: Text(
                  claim.verdict(total),
                  style: TextStyle(
                    color: claim.passedFor(total) ? Colors.green[700] : Colors.orange[800],
                  ),
                ),
                onTap: () async {
                  if (solution == null) return;
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ClaimReviewScreen(
                        service: widget.service,
                        claim: claim,
                        solution: solution,
                      ),
                    ),
                  );
                  if (changed == true) _reload();
                },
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
