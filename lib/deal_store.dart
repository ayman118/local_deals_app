import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'deal.dart';

class DealStore extends ChangeNotifier {
  static const _override = String.fromEnvironment('API_URL');
  static final api = _override.isNotEmpty
      ? _override
      : kIsWeb
      ? Uri.base.resolve('/api').toString()
      : 'http://10.0.2.2:3000/api';
  String city = cities.first;
  Set<String> interests = {'Tech', 'Mode'}, seen = {};
  int minimum = 30;
  List<Deal> saved = [], inbox = [], online = [];
  bool connected = false, failed = false, unread = false;
  bool _disposed = false, loading = true;
  int _request = 0;
  String? shop;
  List<Json> sources = [];
  Timer? _retry;
  String? loadedCity;
  Timer? _timer;
  Future<void> _writes = Future.value();
  SharedPreferences? prefs;
  String notice = '';
  String? _token;
  String? email;
  bool admin = false;
  bool get signedIn => _token != null;
  static const guestKey = 'guest-fr-v3';
  Timer? _expiry;
  bool _pending = false;
  int revision = 0;
  List<Deal> get deals =>
      online.where((d) => d.city == null || d.city == city).toList();
  List<Deal> get alerts => inbox.where(matches).toList();
  bool matches(Deal d) =>
      (d.city == null || d.city == city) &&
      interests.contains(d.cat) &&
      d.discount >= minimum;
  bool isSaved(Deal d) => saved.any((v) => v.id == d.id);
  String get status => loading
      ? 'Actualisation…'
      : !connected
      ? 'Serveur inaccessible. Vérifiez la connexion.'
      : '${deals.length} offres • ${failed ? "Certaines sources sont indisponibles" : "Serveur connecté"}';
  Future<Json> catalogues(String city) =>
      _get('catalogues?city=${Uri.encodeQueryComponent(city)}');
  Future<Json> stores(String name) =>
      _get('stores?city=${Uri.encodeQueryComponent(name)}');
  Future<void> visibility(Deal d, bool visible) async {
    final token = _token;
    if (!admin || token == null) throw Exception();
    final r = await http
        .post(
          Uri.parse('$api/admin/visibility'),
          headers: _headers(token),
          body: utf8.encode(
            jsonEncode({'city': city, 'id': d.id, 'visible': visible}),
          ),
        )
        .timeout(const Duration(seconds: 8));
    if (r.statusCode != 204) throw Exception();
    await refresh();
  }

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
            (d.id.startsWith('j') || d.id.startsWith('p')) &&
            d.url?.startsWith('https://') == true &&
            d.price > 0 &&
            d.old > d.price,
      )
      .toList();
  void _reset(Json? data) {
    shop = null;
    city = data?['city'] ?? cities.first;
    minimum = data?['min'] ?? 30;
    interests = Set<String>.from(data?['cats'] ?? ['Tech', 'Mode']);
    seen = Set<String>.from(data?['seen'] ?? []);
    saved = _decode(data?['saved'] ?? []);
    inbox = _decode(data?['inbox'] ?? []);
    unread = inbox.isNotEmpty && data?['unread'] == true;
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
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 401 && token != null && token == _token) {
      _end('Session terminée. Reconnectez-vous.');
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
        return result['error'] ?? 'Connexion impossible.';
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
        () => _end('Session expirée. Reconnectez-vous.'),
      );
      unawaited(refresh());
      if (_match() || result['state'] == null) _persist();
      notifyListeners();
      return null;
    } catch (_) {
      return 'Serveur inaccessible. Vérifiez la connexion.';
    }
  }

  void _end(String message) {
    unawaited(androidAlerts('clear'));
    _expiry?.cancel();
    _token = null;
    email = null;
    admin = false;
    _guest();
    unawaited(refresh());
    notice = message;
    if (!_disposed) notifyListeners();
  }

  Future<void> logout() async {
    final token = _token;
    if (token == null) return;
    await _writes;
    if (token != _token || _disposed) return;
    final warning = _pending ? ' Certaines modifications ont échoué.' : '';
    _end('Déconnexion effectuée.$warning');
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
        notice = 'Déconnexion locale uniquement.';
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

  void chooseShop(String? value) {
    shop = value;
    sources.removeWhere((s) => s['local'] == true);
    online.removeWhere((d) => d.city != null);
    unawaited(refresh());
  }

  Future<void> refresh() async {
    if (_disposed) return;
    final request = ++_request;
    if (loadedCity != city) {
      shop = null;
      loadedCity = city;
      sources = [];
      online.removeWhere((d) => d.city != null);
    }
    _retry?.cancel();
    loading = true;
    notifyListeners();
    try {
      final path = Uri(
        path: 'deals',
        queryParameters: {'city': city, if (shop != null) 'shop': shop},
      ).toString();
      final feed = await _get(path);
      if (_disposed || request != _request) return;
      online = _decode(feed['items']);
      final current = {for (final d in online) d.id: d};
      saved = [for (final d in saved) current[d.id] ?? d];
      sources = (feed['sources'] as List).cast<Json>();
      if (sources.any((s) => s['loading'] == true)) {
        _retry = Timer(const Duration(seconds: 3), refresh);
      }
      failed = feed['failed'];
      connected = true;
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
      if (request == _request) connected = false;
    } finally {
      if (!_disposed && request == _request) {
        loading = false;
        notifyListeners();
      }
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
          _end('Session terminée. Reconnectez-vous.');
          return;
        }
        if (r.statusCode != 204) throw Exception();
        if (version == revision) _pending = false;
      } catch (_) {
        if (!_disposed && token == _token && !_pending) {
          _pending = true;
          notice = 'Enregistrement en attente. Nouvel essai dans 30 secondes.';
          notifyListeners();
        }
      }
    });
  }

  Future<void> androidAlerts(String action, [String? text]) async {
    if (kIsWeb) return;
    try {
      await const MethodChannel('dealdrop/alerts')
          .invokeMethod<void>(action, text);
    } catch (_) {
      if (action == 'settings' && !_disposed) {
        notice = 'Réglages Android indisponibles.';
        notifyListeners();
      }
    }
  }

  bool _match() {
    final fresh = deals
        .where((d) => !d.archive && matches(d) && !seen.contains(d.key))
        .toList();
    if (fresh.isEmpty) return false;
    if (seen.isNotEmpty) {
      notice =
          '${fresh.length} offre(s) • ${fresh.first.store} • ${fresh.first.name}';
      unawaited(androidAlerts('notify', notice));
    }
    seen.addAll(fresh.map((d) => d.key));
    if (seen.length > 1000) seen = seen.skip(seen.length - 1000).toSet();
    inbox.removeWhere((d) => fresh.any((x) => x.id == d.id));
    inbox = [...fresh, ...inbox].take(120).toList();
    unread = true;
    return true;
  }

  void commit() {
    if (loadedCity != city) unawaited(refresh());
    _match();
    _persist();
    notifyListeners();
  }

  void toggle(Deal d) {
    if (isSaved(d)) {
      saved.removeWhere((v) => v.id == d.id);
    } else {
      if (saved.length >= 150) {
        notice = 'Retirez un favori pour continuer.';
        notifyListeners();
        return;
      }
      saved.insert(0, d);
    }
    _persist();
    notifyListeners();
  }

  void markRead() {
    unawaited(androidAlerts('clear'));
    unread = false;
    _persist();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _timer?.cancel();
    _expiry?.cancel();
    super.dispose();
  }
}
