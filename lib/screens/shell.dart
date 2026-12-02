import 'package:flutter/material.dart';

import '../services/auth_controller.dart';
import '../strings.dart';
import '../widgets/common.dart';
import 'account_screen.dart';
import 'admin_screen.dart';
import 'auth_screens.dart';
import 'home_screen.dart';
import 'mahfil_form_screen.dart';
import 'my_mahfils_screen.dart';
import 'search_screen.dart';

/// Bottom bar: Home, Khujun, big Add button in the middle, Amar mahfil,
/// Account, and an Admin tab when an admin is logged in.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  Future<void> _openAdd() async {
    final auth = AuthScope.read(context);
    if (!auth.isLoggedIn) {
      final loggedIn = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const LoginScreen()));
      if (loggedIn != true || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MahfilFormScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final isAdmin = auth.isAdmin;
    if (!isAdmin && _tab == 4) _tab = 0;

    final pages = <Widget>[
      const HomeScreen(),
      const SearchScreen(),
      const MyMahfilsScreen(),
      const AccountScreen(),
      if (isAdmin) const AdminScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: SizedBox(
        width: 64,
        height: 64,
        child: FloatingActionButton(
          heroTag: 'add',
          tooltip: S.navAdd,
          shape: const CircleBorder(),
          backgroundColor: brandGreen,
          foregroundColor: Colors.white,
          onPressed: _openAdd,
          child: const Icon(Icons.add, size: 34),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 6,
        padding: EdgeInsets.zero,
        height: 64,
        child: Row(
          children: [
            _item(0, Icons.home_outlined, Icons.home, S.navHome),
            _item(1, Icons.search, Icons.search, S.navSearch),
            const SizedBox(width: 72), // space for the big Add button
            _item(2, Icons.event_note_outlined, Icons.event_note, S.navMine),
            _item(3, Icons.person_outline, Icons.person, S.navAccount),
            if (isAdmin)
              _item(4, Icons.admin_panel_settings_outlined,
                  Icons.admin_panel_settings, S.navAdmin),
          ],
        ),
      ),
    );
  }

  Widget _item(int index, IconData icon, IconData activeIcon, String label) {
    final selected = _tab == index;
    final color = selected ? brandGreen : Colors.black54;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
