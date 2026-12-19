import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// An error whose message can be shown to the user as it is (the server sends readable messages).
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.isNetwork = false});
  final String message;
  final int status;
  final bool isNetwork;

  /// 428: signed in, but this account has no business yet.
  bool get businessSetupRequired => status == 428;

  @override
  String toString() => message;
}

/// Talks to the Aviraxo backend (the same server the Aviraxo billing app uses).
/// Every call carries the Firebase ID token of the signed-in user, so both apps share one login and one set of data.
///
/// The server address can be changed on the sign-in screen (Server address), or at build time:
///   flutter run --dart-define=API_BASE_URL=https://your-service.onrender.com
class ApiClient {
  ApiClient._();
  static final ApiClient I = ApiClient._();

  static const String _defaultUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'https://galla-pro-api.onrender.com');
  static const String _prefKey = 'api_base_url';
  // Render's free plan can take up to a minute to wake up, so be patient.
  static const Duration _timeout = Duration(seconds: 60);

  String baseUrl = _defaultUrl;

  /// Firm the user is working in (sent as X-Business-Id). Null = the oldest firm.
  String? businessId;

  final http.Client _http = http.Client();

  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final saved = sp.getString(_prefKey);
      if (saved != null && saved.isNotEmpty) baseUrl = saved;
    } catch (_) {}
  }

  Future<void> setBaseUrl(String input) async {
    var u = input.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (u.isNotEmpty && !u.startsWith('http://') && !u.startsWith('https://')) u = 'https://$u';
    baseUrl = u.isEmpty ? _defaultUrl : u;
    try {
      final sp = await SharedPreferences.getInstance();
      if (u.isEmpty) {
        await sp.remove(_prefKey);
      } else {
        await sp.setString(_prefKey, u);
      }
    } catch (_) {}
  }

  Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ApiException('Please sign in again.', status: 401);
    final token = await user.getIdToken();
    return {
      'X-Business-Id': ?businessId,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null) q[k] = '$v';
    });
    return Uri.parse('$baseUrl/api$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  Future<Map<String, dynamic>> post(String path, [Object? body]) => _send('POST', path, body: body ?? {});
  Future<Map<String, dynamic>> put(String path, Object body) => _send('PUT', path, body: body);
  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    final headers = await _headers();
    final req = http.Request(method, _uri(path, query))..headers.addAll(headers);
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(_timeout));
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Check your internet and try again.', isNetwork: true);
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your internet connection and the server address.', isNetwork: true);
    }

    Map<String, dynamic> data = {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {
        // not JSON; the status code below decides
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    var msg = (data['error'] as String?) ?? 'Something went wrong (${res.statusCode}).';
    if (res.statusCode == 401) {
      String project = '?';
      try {
        project = Firebase.app().options.projectId;
      } catch (_) {}
      msg = '$msg\n\nThis app is signed in to Firebase project "$project". The server only accepts logins from the project '
          'set as FIREBASE_PROJECT_ID on Render; the two must be the same.';
    }
    throw ApiException(msg, status: res.statusCode);
  }
}
