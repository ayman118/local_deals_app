import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'deal.dart';

class DealStore extends ChangeNotifier {
  static const api = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:3000/api',
  );
  String city = cities.first;
  Set<String> interests = {'Tech', 'Fashion'}, seen = {};
  int minimum = 30;
  List<Deal> saved = [], inbox = [], online = [];
  bool mongo = false, connected = false, failed = false, unread = false;
  bool _busy = false, _disposed = false;
  Timer? _timer;
  Future<void> _writes = Future.value();
  SharedPreferences? prefs;
  String notice = '';
  String? _token;
  String? email;
  bool admin = false;
  bool get signedIn => _token != null;
  static const guestKey = 'jumia-guest-v2';
  Timer? _expiry;
  bool _pending = false;
  int revision = 0;
  List<Deal> get deals => [...online];
  List<Deal> get alerts => inbox.where(matches).toList();
  bool matches(Deal d) => interests.contains(d.cat) && d.discount >= minimum;
  bool isSaved(Deal d) => saved.any((v) => v.id == d.id);
  String get status => !connected
      ? 'Server offline. Start the API and retry.'
      : failed && online.isEmpty
      ? 'Jumia unavailable. Try again later.'
      : online.isEmpty
      ? 'Checking Jumia…'
      : '${online.length} Jumia deals${failed ? " • cached" : ""}';
  Json _state({required bool ids}) => {
    'city': city,
    'min': minimum,
    'cats': interests.toList(),
    'seen': seen.toList(),
    'saved': ids ? saved.map((d) => d.id).toList() : saved,
    'inbox': ids ? inbox.map((d) => d.id).toList() : inbox,
    'unread': unread,
  };
  List<Deal> _decode(List list) => list
      .cast<Json>()
      .map(Deal.fromJson)
      .where(
        (d) =>
            d.store == 'Jumia' &&
            d.url?.startsWith('https://www.jumia.ma/') == true &&
            d.img.startsWith('https://ma.jumia.is/'),
      )
      .toList();
  void _reset(Json? data) {
    city = data?['city'] ?? cities.first;
    minimum = data?['min'] ?? 30;
    interests = Set<String>.from(data?['cats'] ?? ['Tech', 'Fashion']);
    seen = Set<String>.from(data?['seen'] ?? []);
    saved = _decode(data?['saved'] ?? []);
    inbox = _decode(data?['inbox'] ?? []);
    unread = data?['unread'] ?? false;
    notice = '';
    _pending = false;
    revision++;
  }

  void _guest() {
    try {
      final raw = prefs?.getString(guestKey);
      _reset(raw == null ? null : jsonDecode(raw));
    } catch (_) {
      _reset(null);
    }
  }

  Future<void> start() async {
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    if (_disposed) return;
    if (!signedIn) _guest();
    notifyListeners();
    await refresh();
    if (!_disposed) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    }
  }

  Map<String, String> _headers(String token) => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
  };
  Future<Json> _get(String path, {String? token}) async {
    final r = await http
        .get(
          Uri.parse('$api/$path'),
          headers: token == null ? null : _headers(token),
        )
        .timeout(const Duration(seconds: 8));
    if (r.statusCode == 401 && token != null && token == _token) {
      _end('Session ended. Please sign in again.');
    }
    if (r.statusCode == 403 && token == _token) {
      admin = false;
      if (!_disposed) notifyListeners();
    }
    if (r.statusCode != 200) throw Exception('Request failed');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<String?> authenticate(
    bool register,
    String address,
    String password,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$api/auth/${register ? "register" : "login"}'),
            headers: {'Content-Type': 'application/json'},
            body: utf8.encode(
              jsonEncode({'email': address.trim(), 'password': password}),
            ),
          )
          .timeout(const Duration(seconds: 15));
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) {
        return result['error'] ?? 'Sign-in failed.';
      }
      if (_disposed) return null;
      await _writes;
      if (_disposed) return null;
      _reset(result['state']);
      _token = result['token'];
      email = result['user']['email'];
      admin = result['user']['role'] == 'admin';
      _expiry?.cancel();
      _expiry = Timer(
        const Duration(hours: 1),
        () => _end('Session expired. Please sign in again.'),
      );
      if (_match() || result['state'] == null) _persist();
      notifyListeners();
      return null;
    } catch (_) {
      return 'Cannot reach accounts. Check the API and MongoDB.';
    }
  }

  void _end(String message) {
    _expiry?.cancel();
    _token = null;
    email = null;
    admin = false;
    _guest();
    notice = message;
    if (!_disposed) notifyListeners();
  }

  Future<void> logout() async {
    final token = _token;
    if (token == null) return;
    await _writes;
    if (token != _token || _disposed) return;
    final warning = _pending ? ' Some changes could not be saved.' : '';
    _end('Signed out.$warning');
    try {
      final res = await http
          .post(
            Uri.parse('$api/auth/logout'),
            headers: _headers(token),
            body: '{}',
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 204 && res.statusCode != 401) throw Exception();
    } catch (_) {
      if (!_disposed && !signedIn) {
        notice = 'Signed out locally. Server logout could not be confirmed.';
        notifyListeners();
      }
    }
  }

  Future<Json> diagnostics() async {
    final token = _token;
    if (!admin || token == null) throw Exception();
    final result = await _get(
      'admin/debug?city=${Uri.encodeQueryComponent(city)}',
      token: token,
    );
    if (token != _token || !admin) throw Exception();
    return result;
  }

  Future<void> refresh() async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final feed = await _get('deals');
      if (_disposed) return;
      online = _decode(feed['items']);
      failed = feed['failed'];
      connected = true;
      mongo = feed['mongo'];
      final token = _token;
      if (token != null) {
        try {
          final me = await _get('auth/me', token: token);
          if (token == _token) admin = me['role'] == 'admin';
        } catch (_) {
          if (token == _token) admin = false;
        }
      }
      if (!_disposed && (_match() || _pending)) _persist();
    } catch (_) {
      connected = false;
      mongo = false;
      admin = false;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _persist() {
    final token = _token;
    final body = jsonEncode(_state(ids: token != null));
    final version = ++revision;
    _writes = _writes.then((_) async {
      if (token == null) {
        try {
          await prefs?.setString(guestKey, body);
        } catch (_) {}
        return;
      }
      if (_token != token) return;
      try {
        final r = await http
            .put(
              Uri.parse('$api/profile'),
              headers: _headers(token),
              body: utf8.encode(body),
            )
            .timeout(const Duration(seconds: 8));
        if (_disposed || _token != token) return;
        if (r.statusCode == 401) {
          _end('Session ended. Please sign in again.');
          return;
        }
        if (r.statusCode != 204) throw Exception();
        if (version == revision) _pending = false;
      } catch (_) {
        if (!_disposed && token == _token && !_pending) {
          _pending = true;
          notice = 'Changes are pending. Retrying in 30 seconds.';
          notifyListeners();
        }
      }
    });
  }

  bool _match() {
    final fresh = deals
        .where((d) => matches(d) && !seen.contains(d.key))
        .toList();
    if (fresh.isEmpty) return false;
    if (seen.isNotEmpty) {
      notice = '${fresh.length} new matches • ${fresh.first.name}';
    }
    seen.addAll(fresh.map((d) => d.key));
    if (seen.length > 1000) seen = seen.skip(seen.length - 1000).toSet();
    inbox.removeWhere((d) => fresh.any((x) => x.id == d.id));
    inbox = [...fresh, ...inbox].take(120).toList();
    unread = true;
    return true;
  }

  void commit() {
    _match();
    _persist();
    notifyListeners();
  }

  void toggle(Deal d) {
    if (isSaved(d)) {
      saved.removeWhere((v) => v.id == d.id);
    } else {
      if (saved.length >= 150) {
        notice = 'Remove a saved item first.';
        notifyListeners();
        return;
      }
      saved.insert(0, d);
    }
    _persist();
    notifyListeners();
  }

  void markRead() {
    unread = false;
    _persist();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _expiry?.cancel();
    super.dispose();
  }
}
