import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_service.dart';

abstract class PendingLogoutStore {
  Future<String?> read();
  Future<void> write(String value);
}

// Its own secure key: StorageService.clearAll leaves it alone.
class SecurePendingLogoutStore implements PendingLogoutStore {
  const SecurePendingLogoutStore();

  static const String key = 'pending_logouts';
  static const FlutterSecureStorage _storage = FlutterSecureStorage(aOptions: AndroidOptions());

  @override
  Future<String?> read() => _storage.read(key: key);

  @override
  Future<void> write(String value) => _storage.write(key: key, value: value);
}

/// An explicit logout is kept until the server answers, so an offline logout still removes the device token.
class PendingLogout with WidgetsBindingObserver {
  PendingLogout({
    PendingLogoutStore? store,
    Future<void> Function(String bearer)? send,
    Stream<List<ConnectivityResult>> Function()? connectivity,
    DateTime Function()? clock,
  })  : _store = store ?? const SecurePendingLogoutStore(),
        _send = send ?? _post,
        _connectivity = connectivity ?? (() => Connectivity().onConnectivityChanged),
        _clock = clock ?? DateTime.now;

  static PendingLogout instance = PendingLogout();

  static const String path = '/auth/logout';
  static const int maxEntries = 5;
  static const Duration maxAge = Duration(days: 30);

  static Future<void> _post(String bearer) => ApiService.sendAs('POST', path, bearer: bearer, data: const {});

  final PendingLogoutStore _store;
  final Future<void> Function(String bearer) _send;
  final Stream<List<ConnectivityResult>> Function() _connectivity;
  final DateTime Function() _clock;

  /// Runs after the server answered for at least one entry.
  void Function()? onSent;

  Future<void> _lock = Future<void>.value();
  Future<void>? _flushing;
  bool _again = false;
  bool _started = false;
  StreamSubscription<List<ConnectivityResult>>? _netSub;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    try {
      _netSub = _connectivity().listen((results) {
        if (results.any((r) => r != ConnectivityResult.none)) unawaited(flush());
      }, onError: (_) {});
    } catch (_) {}
    unawaited(flush());
  }

  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = false;
    _netSub?.cancel();
    _netSub = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(flush());
  }

  Future<List<Map<String, dynamic>>> entries() async {
    final raw = await _store.read();
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return [
        for (final e in list)
          if (e is Map && e['bearer'] is String) Map<String, dynamic>.from(e),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _update(void Function(List<Map<String, dynamic>> list) change) {
    final run = _lock.then((_) async {
      final list = await entries();
      change(list);
      await _store.write(jsonEncode(list));
    });
    _lock = run.catchError((_) {});
    return run;
  }

  /// Call before any network call of the logout.
  Future<void> add(String bearer, String? userId) async {
    try {
      await _update((list) {
        list
          ..removeWhere((e) => e['bearer'] == bearer)
          ..add({'bearer': bearer, 'userId': userId, 'at': _clock().toUtc().toIso8601String()});
        if (list.length > maxEntries) list.removeRange(0, list.length - maxEntries);
      });
    } catch (_) {
      // Nothing could be stored: still tell the server once.
      unawaited(_send(bearer).catchError((_) {}));
    }
  }

  Future<void> flush() {
    final running = _flushing;
    if (running != null) {
      _again = true;
      return running;
    }
    return _flushing = _drain();
  }

  Future<void> _drain() async {
    do {
      _again = false;
      var sent = false;
      try {
        for (final entry in await entries()) {
          final bearer = entry['bearer'] as String;
          final answered = await _deliver(bearer);
          if (!answered && !_tooOld(entry['at'])) continue;
          await _update((list) => list.removeWhere((e) => e['bearer'] == bearer));
          if (answered) sent = true;
        }
      } catch (_) {}
      if (sent) {
        try {
          onSent?.call();
        } catch (_) {}
      }
    } while (_again);
    // No await between the last check and this, so a late flush() is never lost.
    _flushing = null;
  }

  // True = never send it again: it worked, or the server refused it for good. A 401 means the server no longer knows the
  // session; another 4xx (blocked account, route gone) will not change either. 408, 429, 5xx and no answer are retried.
  Future<bool> _deliver(String bearer) async {
    try {
      await _send(bearer);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      return status != null && status >= 400 && status < 500 && status != 408 && status != 429;
    } catch (_) {
      return false;
    }
  }

  // Asked once more first (the caller sends before this): an entry that still fails after [maxAge] is given up.
  // An unreadable or future time (changed phone clock) never drops one.
  bool _tooOld(Object? at) {
    final added = at is String ? DateTime.tryParse(at) : null;
    return added != null && _clock().toUtc().difference(added) > maxAge;
  }
}
