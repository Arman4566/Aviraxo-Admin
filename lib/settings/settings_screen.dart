import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../core/session.dart';
import '../security/app_lock.dart';

/// Appearance (light / dark and accent colour), Security (passcode, fingerprint) and the server address.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    AppLock.I.biometricsAvailable().then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Asks for a 4-digit passcode; null if cancelled.
  Future<String?> _askPin(String title) async {
    final c = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(hintText: '4 digits', counterText: ''),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 500), c.dispose); // after the dialog has finished closing
    return pin;
  }

  /// New passcode typed twice. True when it was saved.
  Future<bool> _setNewPin() async {
    final a = await _askPin('Set passcode');
    if (a == null) return false;
    if (a.length != 4) {
      _toast('The passcode must be 4 digits');
      return false;
    }
    final b = await _askPin('Confirm passcode');
    if (b == null) return false;
    if (a != b) {
      _toast('The two passcodes do not match');
      return false;
    }
    await AppLock.I.setPin(a);
    return true;
  }

  Future<bool> _verifyCurrent() async {
    final p = await _askPin('Enter current passcode');
    if (p == null) return false;
    if (AppLock.I.check(p)) return true;
    final w = AppLock.I.blockedSeconds;
    _toast(w > 0 ? 'Too many wrong tries. Wait $w s.' : 'Wrong passcode');
    return false;
  }

  Future<void> _togglePasscode(bool on) async {
    if (on) {
      await _setNewPin();
    } else if (await _verifyCurrent()) {
      await AppLock.I.disable();
    }
    if (mounted) setState(() {});
  }

  Future<void> _server() async {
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
      if (mounted) {
        setState(() {});
        _toast('Saved. Sign out and in again to use the new server.');
      }
    }
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.I;
    final lock = AppLock.I;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([theme, lock]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _title('APPEARANCE'),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.phone_android), label: Text('System')),
              ],
              selected: {theme.mode},
              onSelectionChanged: (s) => theme.setMode(s.first),
            ),
            const SizedBox(height: 16),
            const Text('Accent colour', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 14, runSpacing: 10, children: [
              for (final a in accentOptions)
                GestureDetector(
                  onTap: () => theme.setAccent(a.id),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: a.light,
                        shape: BoxShape.circle,
                        border: Border.all(color: theme.accentId == a.id ? context.muted : Colors.transparent, width: 3),
                      ),
                      child: theme.accentId == a.id ? const Icon(Icons.check, color: Colors.white) : null,
                    ),
                    const SizedBox(height: 4),
                    Text(a.label.replaceFirst('Aviraxo ', ''), style: const TextStyle(fontSize: 11)),
                  ]),
                ),
            ]),
            _title('SECURITY'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: lock.enabled,
              onChanged: _togglePasscode,
              title: const Text('Passcode / Fingerprint'),
              subtitle: const Text('Ask for a 4-digit passcode (or your fingerprint) every time the app opens'),
            ),
            if (lock.enabled) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.password_rounded, color: Theme.of(context).colorScheme.primary),
                title: const Text('Change passcode'),
                onTap: () async {
                  if (await _verifyCurrent()) await _setNewPin();
                },
              ),
              if (_bioAvailable)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: lock.biometric,
                  onChanged: (v) => lock.setBiometric(v),
                  title: const Text('Unlock with fingerprint'),
                  subtitle: const Text('The passcode still works if the fingerprint fails'),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lock app after'),
                trailing: DropdownButton<int>(
                  value: const [0, 60, 300].contains(lock.lockAfterSec) ? lock.lockAfterSec : 0,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Immediately')),
                    DropdownMenuItem(value: 60, child: Text('1 minute')),
                    DropdownMenuItem(value: 300, child: Text('5 minutes')),
                  ],
                  onChanged: (v) {
                    if (v != null) lock.setLockAfter(v);
                  },
                ),
              ),
              Text('Forgot the passcode? Use "Forgot passcode?" on the lock screen: it signs you out, and your data stays safe on the server.',
                  style: TextStyle(color: context.muted, fontSize: 12)),
            ],
            _title('ACCOUNT & SERVER'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: Text(FirebaseAuth.instance.currentUser?.email ?? ''),
              subtitle: Text('Role: ${Session.I.current?.role ?? ''}'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dns_outlined),
              title: const Text('Server address'),
              subtitle: Text(ApiClient.I.baseUrl),
              onTap: _server,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Sign out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                final nav = Navigator.of(context);
                Session.I.clear();
                await FirebaseAuth.instance.signOut();
                nav.popUntil((r) => r.isFirst);
              },
            ),
          ],
        ),
      ),
    );
  }
}
