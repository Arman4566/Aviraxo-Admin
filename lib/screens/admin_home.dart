import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/session.dart';
import '../data/admin_repo.dart';
import '../purchases/purchases_screen.dart';
import '../settings/settings_screen.dart';
import '../stock/items_screen.dart';
import 'orders_screen.dart';
import 'products_screen.dart';

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _i = 0;
  final repo = AdminRepo();

  Future<void> _signOut() async {
    Session.I.clear();
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _switch(String id) async {
    try {
      await Session.I.switchFirm(id);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final firm = Session.I.current;
    // The key makes every tab reload its data when the firm changes.
    final key = ValueKey(firm?.id ?? '');
    final pages = <Widget>[
      PurchasesScreen(key: key),
      ItemsScreen(key: key),
      ProductsScreen(key: key, repo: repo),
      OrdersScreen(key: key, repo: repo),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.asset('assets/logo.png', height: 28, width: 28)),
            const SizedBox(width: 8),
            Flexible(child: Text(firm?.name.isNotEmpty == true ? firm!.name : 'Aviraxo Admin', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'settings') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              } else if (v == 'out') {
                _signOut();
              } else if (v.startsWith('firm:')) {
                _switch(v.substring(5));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text('${FirebaseAuth.instance.currentUser?.email ?? ''}\nRole: ${firm?.role ?? ''}')),
              PopupMenuItem(enabled: false, child: Text('Server: ${ApiClient.I.baseUrl}', style: const TextStyle(fontSize: 12))),
              if (Session.I.firms.length > 1) ...[
                const PopupMenuDivider(),
                for (final f in Session.I.firms) PopupMenuItem(value: 'firm:${f.id}', child: Text('${f.id == firm?.id ? '✓ ' : ''}${f.name}')),
              ],
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'settings', child: Text('Settings (theme, security)')),
              const PopupMenuItem(value: 'out', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      body: pages[_i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), label: 'Purchases'),
          NavigationDestination(icon: Icon(Icons.warehouse_outlined), label: 'Stock'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Catalog'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
        ],
      ),
    );
  }
}
