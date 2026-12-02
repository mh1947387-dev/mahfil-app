import 'package:flutter/material.dart';

import '../services/auth_controller.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../widgets/common.dart';
import 'mahfil_detail_screen.dart';
import 'mahfil_form_screen.dart';

/// "Amar mahfil": mahfils the logged-in user created.
class MyMahfilsScreen extends StatelessWidget {
  const MyMahfilsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.navMine),
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
      ),
      body: !auth.isLoggedIn
          ? const LoginNeeded()
          : MahfilListView(
              filterKey: auth.userId,
              load: () =>
                  MahfilRepository.instance.list(createdBy: auth.userId),
              onTap: (m) => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      MahfilDetailScreen(mahfilId: m.id, initial: m))),
              trailingBuilder: (m) => IconButton(
                tooltip: S.edit,
                icon: const Icon(Icons.edit, size: 20),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => MahfilFormScreen(existing: m))),
              ),
            ),
    );
  }
}
