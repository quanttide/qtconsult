import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../services/provider_service.dart';
import 'feedback_screen.dart';
import 'team_screen.dart';

/// 我的认领：登录用户自己认领的方案、接入的产品、验收到哪一步。
/// 只读——判定归认领人自己，Studio 不代判、不复核；登记入口在本页右下角。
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

  void _reload() => setState(() {
        _ledger = _load();
      });

  /// 开登记表单：新建才刷新台账；之前登记过只给提示，不谎称新建。
  Future<void> _openRegister() async {
    final result = await Navigator.push<({Claim claim, bool created})>(
      context,
      MaterialPageRoute<({Claim claim, bool created})>(
        builder: (_) => ClaimFormScreen(service: widget.service),
      ),
    );
    if (!mounted || result == null) return;
    if (result.created) {
      _reload();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('该企业已登记此方案，本次未覆盖')),
    );
  }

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
            padding: const EdgeInsets.only(bottom: 88),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openRegister,
        icon: const Icon(Icons.app_registration_outlined),
        label: const Text('登记认领'),
      ),
    );
  }
}

/// 登记一条认领：方案、企业名与接入的三个产品。
///
/// 方案从 provider 的 `/solutions` 拉下拉，取不到时降级为手填；
/// 认领人与认领时间由服务端按身份云盖章，表单不填。
class ClaimFormScreen extends StatefulWidget {
  /// 构造登记表单。
  const ClaimFormScreen({super.key, required this.service});

  /// provider 读写入口。
  final ProviderService service;

  @override
  State<ClaimFormScreen> createState() => _ClaimFormScreenState();
}

class _ClaimFormScreenState extends State<ClaimFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _org = TextEditingController();
  final _storage = TextEditingController();
  final _compute = TextEditingController();
  final _connector = TextEditingController();
  final _typedSolution = TextEditingController();

  late Future<List<Solution>> _solutions;
  String? _picked;
  bool _submitting = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _solutions = widget.service.fetchSolutions();
  }

  @override
  void dispose() {
    _org.dispose();
    _storage.dispose();
    _compute.dispose();
    _connector.dispose();
    _typedSolution.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = '');
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      final result = await widget.service.submitClaim(
        solution: _picked ?? _typedSolution.text.trim(),
        org: _org.text.trim(),
        storage: _storage.text.trim(),
        compute: _compute.text.trim(),
        connector: _connector.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('登记认领')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<List<Solution>>(
              future: _solutions,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('正在取方案清单…'),
                  );
                }
                final solutions = snapshot.data ?? const <Solution>[];
                if (snapshot.hasError || solutions.isEmpty) {
                  return TextFormField(
                    controller: _typedSolution,
                    decoration: const InputDecoration(
                      labelText: '方案',
                      helperText: '方案清单没取到，请手填方案名（如 vibe-working）',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? '请填方案名' : null,
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: _picked,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '方案',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final solution in solutions)
                      DropdownMenuItem(
                        value: solution.name,
                        child: Text(
                          solution.title.isEmpty ? solution.name : solution.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _picked = value),
                  validator: (value) =>
                      (value ?? '').isEmpty ? '请选择一个方案' : null,
                );
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _org,
              decoration: const InputDecoration(
                labelText: '企业名',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? '请填企业名' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _storage,
              decoration: const InputDecoration(
                labelText: '存储产品（选填）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _compute,
              decoration: const InputDecoration(
                labelText: '算力产品（选填）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _connector,
              decoration: const InputDecoration(
                labelText: '连接器（选填）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error.isNotEmpty) ...[
                Text(
                  _error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? '提交中…' : '提交'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ledger {
  const _Ledger({required this.claims, required this.solutions});

  final List<Claim> claims;
  final Map<String, Solution> solutions;
}
