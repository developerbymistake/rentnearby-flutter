import 'package:get_storage/get_storage.dart';

import '../../../services/storage_service.dart';
import '../../buddy/shared/buddy_json.dart';

/// Small key-value seam over GetStorage so the cache and the draft store run in unit tests.
abstract class OutingBox {
  Future<void> init();
  Object? read(String key);
  Future<void> write(String key, Object? value);
  Future<void> remove(String key);
  Iterable<String> keys();
}

class GetStorageOutingBox implements OutingBox {
  GetStorageOutingBox(this.name);

  final String name;
  Future<void>? _init;

  GetStorage get _box => GetStorage(name);

  @override
  Future<void> init() => _init ??= GetStorage.init(name).then((_) {});

  @override
  Object? read(String key) => _box.read<Object?>(key);

  @override
  Future<void> write(String key, Object? value) => _box.write(key, value);

  @override
  Future<void> remove(String key) => _box.remove(key);

  @override
  Iterable<String> keys() => _box.getKeys<Iterable<dynamic>>().map((k) => '$k');
}

class MemoryOutingBox implements OutingBox {
  final Map<String, Object?> data = {};

  @override
  Future<void> init() async {}

  @override
  Object? read(String key) => data[key];

  @override
  Future<void> write(String key, Object? value) async => data[key] = value;

  @override
  Future<void> remove(String key) async => data.remove(key);

  @override
  Iterable<String> keys() => data.keys.toList();
}

class _Entry {
  _Entry(this.etag, this.body, this.at);

  final String? etag;
  final Map<String, dynamic> body;
  DateTime at;
}

/// Per-user read cache: memory entries with their ETag (30 s fresh) plus a disk snapshot of the first My Trips page
/// and the last 5 opened outings (`outing_cache_v1`). EVERY key starts with the user id (R-S21).
class OutingCache {
  OutingCache({OutingBox? box, String? Function()? currentUser, DateTime Function()? clock})
      : _box = box ?? GetStorageOutingBox(boxName),
        _currentUser = currentUser ?? (() => StorageService.getUser()?.id),
        _clock = clock ?? DateTime.now;

  static const String boxName = 'outing_cache_v1';
  static const Duration fresh = Duration(seconds: 30);
  static const int pagesKept = 5;
  static const String _pagePrefix = 'page:';
  static const String _orderKey = 'pages_order';

  static OutingCache instance = OutingCache();

  final OutingBox _box;
  final String? Function() _currentUser;
  final DateTime Function() _clock;
  final Map<String, _Entry> _memory = {};

  String? get userId {
    final id = _currentUser();
    return id == null || id.isEmpty ? null : id;
  }

  /// Memory key of a request for the signed-in user; null when nobody is signed in (nothing is cached then).
  String? keyFor(String path, [Map<String, Object?>? params]) {
    final u = userId;
    if (u == null) return null;
    final q = params == null || params.isEmpty ? '' : '?${(params.entries.where((e) => e.value != null).map((e) => '${e.key}=${e.value}').toList()..sort()).join('&')}';
    return '$u|$path$q';
  }

  String? etag(String key) => _memory[key]?.etag;

  Map<String, dynamic>? body(String key) => _memory[key]?.body;

  bool isFresh(String key) {
    final e = _memory[key];
    return e != null && _clock().difference(e.at) < fresh;
  }

  void put(String key, Map<String, dynamic> body, {String? etag}) => _memory[key] = _Entry(etag, body, _clock());

  /// A 304: the stored copy stays and counts as fresh again.
  void touch(String key) => _memory[key]?.at = _clock();

  void evict(String key) => _memory.remove(key);

  /// Drops every memory entry of one outing (after a write, a 404 or a hint).
  void evictTrip(String tripId) => _memory.removeWhere((k, _) => k.contains('/trips/$tripId'));

  void evictWhere(bool Function(String key) test) => _memory.removeWhere((k, _) => test(k));

  String _diskKey(String u, String name) => '$u:$name';

  Future<void> saveSnapshot(String name, Map<String, dynamic> json) async {
    final u = userId;
    if (u == null) return;
    await _box.init();
    await _box.write(_diskKey(u, name), json);
  }

  Future<Map<String, dynamic>?> readSnapshot(String name) async {
    final u = userId;
    if (u == null) return null;
    await _box.init();
    return BuddyJson.mapOrNull(_box.read(_diskKey(u, name)));
  }

  /// Last opened outings, least recently used dropped beyond [pagesKept].
  Future<void> savePage(String tripId, Map<String, dynamic> json) async {
    final u = userId;
    if (u == null) return;
    await _box.init();
    final orderKey = _diskKey(u, _orderKey);
    final order = [...BuddyJson.strings(_box.read(orderKey))]..remove(tripId);
    order.insert(0, tripId);
    while (order.length > pagesKept) {
      await _box.remove(_diskKey(u, '$_pagePrefix${order.removeLast()}'));
    }
    await _box.write(_diskKey(u, '$_pagePrefix$tripId'), json);
    await _box.write(orderKey, order);
  }

  Future<Map<String, dynamic>?> readPage(String tripId) => readSnapshot('$_pagePrefix$tripId');

  Future<void> removePage(String tripId) async {
    final u = userId;
    if (u == null) return;
    await _box.init();
    final orderKey = _diskKey(u, _orderKey);
    final order = [...BuddyJson.strings(_box.read(orderKey))]..remove(tripId);
    await _box.remove(_diskKey(u, '$_pagePrefix$tripId'));
    await _box.write(orderKey, order);
  }

  /// Logout, 401 or role change: everything of that user goes, memory and disk.
  Future<void> wipeFor(String userId) async {
    _memory.removeWhere((k, _) => k.startsWith('$userId|'));
    await _box.init();
    for (final k in _box.keys().where((k) => k.startsWith('$userId:')).toList()) {
      await _box.remove(k);
    }
  }

  Future<void> wipeAll() async {
    _memory.clear();
    await _box.init();
    for (final k in _box.keys().toList()) {
      await _box.remove(k);
    }
  }
}
