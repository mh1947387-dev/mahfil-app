import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../services/auth_controller.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';
import '../widgets/common.dart';
import 'mahfil_detail_screen.dart';
import 'mahfil_form_screen.dart';

/// Admin: everything in one place. Two tabs: Mahfils and Users.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.adminTitle),
          backgroundColor: brandGreen,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [Tab(text: S.tabMahfils), Tab(text: S.tabUsers)],
          ),
        ),
        body: const TabBarView(children: [_AdminMahfils(), _AdminUsers()]),
      ),
    );
  }
}

// ------------------------------------------------------------------ Mahfils

class _AdminMahfils extends StatefulWidget {
  const _AdminMahfils();

  @override
  State<_AdminMahfils> createState() => _AdminMahfilsState();
}

class _AdminMahfilsState extends State<_AdminMahfils> {
  final _repo = MahfilRepository.instance;
  final _text = TextEditingController();
  List<District> _districts = const [];
  int? _districtId;
  String _query = '';
  late Future<({int total, int today, int expired})> _stats;

  @override
  void initState() {
    super.initState();
    _stats = _repo.stats();
    _repo.changes.addListener(_reloadStats);
    _repo.districts().then((d) {
      if (mounted) setState(() => _districts = d);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _repo.changes.removeListener(_reloadStats);
    _text.dispose();
    super.dispose();
  }

  void _reloadStats() {
    if (mounted) setState(() => _stats = _repo.stats());
  }

  Future<void> _delete(Mahfil m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.confirmDelete),
        content: Text('${m.title}\n\n${S.confirmDeleteBody}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(S.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: expiredRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(S.delete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.delete(m);
      if (mounted) showSnack(context, S.deleted);
    } on PostgrestException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, S.genericError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = Column(
      children: [
        FutureBuilder(
          future: _stats,
          builder: (context, snap) {
            String v(int Function(({int total, int today, int expired})) f) =>
                snap.hasData ? bnDigits('${f(snap.data!)}') : '…';
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Row(
                children: [
                  _stat(S.statTotal, v((s) => s.total), brandGreen),
                  _stat(S.statToday, v((s) => s.today), Colors.blue.shade700),
                  _stat(S.statExpired, v((s) => s.expired), expiredRed),
                ],
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _text,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: S.searchHint,
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (v) => setState(() => _query = v.trim()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: DistrictDropdown(
                    districts: _districts,
                    value: _districtId,
                    onChanged: (v) => setState(() => _districtId = v),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return MahfilListView(
      header: header,
      filterKey: '$_districtId|$_query',
      load: () => _repo.list(districtId: _districtId, query: _query),
      onTap: (m) => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => MahfilDetailScreen(mahfilId: m.id, initial: m))),
      trailingBuilder: (m) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: S.edit,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MahfilFormScreen(existing: m))),
          ),
          IconButton(
            tooltip: S.delete,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 20, color: expiredRed),
            onPressed: () => _delete(m),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Expanded(
      child: Card(
        color: color.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 4),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- Users

class _AdminUsers extends StatefulWidget {
  const _AdminUsers();

  @override
  State<_AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<_AdminUsers> {
  final _repo = MahfilRepository.instance;
  late Future<List<AppUser>> _users = _repo.users();

  void _reload() => setState(() => _users = _repo.users());

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, S.genericError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = AuthScope.of(context).userId;
    return FutureBuilder<List<AppUser>>(
      future: _users,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: OutlinedButton(
                onPressed: _reload, child: const Text(S.retry)),
          );
        }
        final users = snap.data!;
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: users.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final u = users[i];
              final isMe = u.id == me;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: u.blocked
                      ? Colors.grey
                      : (u.role == 'admin' ? brandGreen : Colors.blueGrey),
                  child: Icon(
                    u.role == 'admin'
                        ? Icons.admin_panel_settings
                        : Icons.person,
                    color: Colors.white,
                  ),
                ),
                title: Text('${u.displayName} ${isMe ? S.you : ''}'),
                subtitle: Wrap(
                  spacing: 6,
                  children: [
                    Text(u.email),
                    if (u.role == 'admin')
                      const Text(S.roleAdmin,
                          style: TextStyle(
                              color: brandGreen, fontWeight: FontWeight.bold)),
                    if (u.blocked)
                      const Text(S.blockedLabel,
                          style: TextStyle(
                              color: expiredRed, fontWeight: FontWeight.bold)),
                    if (!u.emailVerified)
                      const Text(S.unverifiedLabel,
                          style: TextStyle(color: Colors.orange)),
                  ],
                ),
                trailing: isMe
                    ? null
                    : PopupMenuButton<String>(
                        onSelected: (v) {
                          switch (v) {
                            case 'admin':
                              _run(() => _repo.setRole(u.id, 'admin'));
                            case 'user':
                              _run(() => _repo.setRole(u.id, 'user'));
                            case 'block':
                              _run(() => _repo.setBlocked(u.id, true));
                            case 'unblock':
                              _run(() => _repo.setBlocked(u.id, false));
                          }
                        },
                        itemBuilder: (_) => [
                          if (u.role == 'admin')
                            const PopupMenuItem(
                                value: 'user', child: Text(S.removeAdmin))
                          else
                            const PopupMenuItem(
                                value: 'admin', child: Text(S.makeAdmin)),
                          if (u.blocked)
                            const PopupMenuItem(
                                value: 'unblock', child: Text(S.unblock))
                          else
                            const PopupMenuItem(
                                value: 'block', child: Text(S.block)),
                        ],
                      ),
              );
            },
          ),
        );
      },
    );
  }
}
