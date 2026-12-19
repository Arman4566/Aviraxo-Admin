import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/session.dart';
import '../screens/admin_home.dart';
import 'sign_in_screen.dart';

/// Signed out -> sign-in page. Signed in -> load the account from the server, then open the app.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return const SignInScreen();
        return _Bootstrap(key: ValueKey(user.uid));
      },
    );
  }
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap({super.key});

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Session.I.load();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _signOut() async {
    Session.I.clear();
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Connecting to the server...\n(the first time can take up to a minute)', textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    if (_error != null) {
      return _Message(
        title: 'Could not connect',
        text: _error!,
        actions: [
          FilledButton(onPressed: _load, child: const Text('Try again')),
          TextButton(onPressed: _changeServer, child: const Text('Change server address')),
          TextButton(onPressed: _signOut, child: const Text('Sign out')),
        ],
      );
    }
    if (Session.I.current == null) {
      return _Message(
        title: 'No business found',
        text: 'This account has no business yet. Open the Aviraxo app with the same login, finish the business setup, '
            'then come back and tap Try again.',
        actions: [
          FilledButton(onPressed: _load, child: const Text('Try again')),
          TextButton(onPressed: _signOut, child: const Text('Sign out')),
        ],
      );
    }
    return const AdminHome();
  }

  Future<void> _changeServer() async {
    final c = TextEditingController(text: ApiClient.I.baseUrl);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server address'),
        content: TextField(controller: c, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://your-service.onrender.com')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
    if (v != null) {
      await ApiClient.I.setBaseUrl(v);
      await _load();
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.text, required this.actions});
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Text(text, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
