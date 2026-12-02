import 'package:flutter/material.dart';

import '../services/auth_controller.dart';
import '../strings.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _editName(BuildContext context, AuthController auth) async {
    final ctrl = TextEditingController(text: auth.profile?.name ?? '');
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.editName),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: S.name),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(S.cancel)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text(S.save)),
        ],
      ),
    );
    ctrl.dispose();
    if (newName == null || newName.isEmpty) return;
    final err = await auth.updateName(newName);
    if (err != null && context.mounted) showSnack(context, err);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final p = auth.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.navAccount),
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
      ),
      body: !auth.isLoggedIn || p == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.account_circle,
                        size: 72, color: brandGreen),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LoginScreen())),
                      child: const Text(S.login),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const SignUpScreen())),
                      child: const Text(S.openAccount),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              children: [
                const SizedBox(height: 24),
                const Icon(Icons.account_circle, size: 72, color: brandGreen),
                const SizedBox(height: 8),
                Text(p.displayName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.person),
                  title: const Text(S.name),
                  subtitle: Text(p.name.isEmpty ? '-' : p.name),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editName(context, auth),
                ),
                ListTile(
                  leading: const Icon(Icons.email),
                  title: const Text(S.email),
                  subtitle: Text(p.email),
                ),
                ListTile(
                  leading: const Icon(Icons.badge),
                  title: const Text(S.role),
                  subtitle: Text(p.isAdmin ? S.roleAdmin : S.roleUser),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: expiredRed,
                        minimumSize: const Size.fromHeight(48)),
                    onPressed: auth.signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text(S.logout),
                  ),
                ),
              ],
            ),
    );
  }
}
