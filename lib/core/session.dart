import 'package:flutter/foundation.dart';

import 'api_client.dart';

class Firm {
  Firm({required this.id, required this.name, required this.role, required this.gstRegistered, required this.state});
  final String id;
  final String name;
  final String role;
  final bool gstRegistered;
  final String state;

  factory Firm.fromJson(Map<String, dynamic> j) => Firm(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        role: '${j['role'] ?? ''}',
        gstRegistered: j['gst_registered'] == true,
        state: '${j['state'] ?? ''}',
      );
}

/// Who is signed in, which firms they can use and what their role allows. Loaded from GET /api/me.
class Session extends ChangeNotifier {
  Session._();
  static final Session I = Session._();

  List<Firm> firms = [];
  Firm? current;
  List<String> permissions = [];

  bool can(String permission) => permissions.contains('*') || permissions.contains(permission);

  Future<void> load() async {
    final r = await ApiClient.I.get('/me');
    firms = [for (final j in (r['businesses'] as List? ?? const [])) Firm.fromJson(j as Map<String, dynamic>)];
    final b = r['business'];
    current = b is Map<String, dynamic> ? Firm.fromJson(b) : null;
    permissions = [for (final p in (r['permissions'] as List? ?? const [])) '$p'];
    ApiClient.I.businessId = current?.id;
    notifyListeners();
  }

  Future<void> switchFirm(String id) async {
    ApiClient.I.businessId = id;
    await load();
  }

  void clear() {
    firms = [];
    current = null;
    permissions = [];
    ApiClient.I.businessId = null;
    notifyListeners();
  }
}
