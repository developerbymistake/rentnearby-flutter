import 'dart:convert';

import '../../../../../services/storage_service.dart';
import '../../../../outings/data/outing_cache.dart';

class RoomSnapshot {
  RoomSnapshot({required this.roomId, required this.messages, required this.lastSeq, required this.savedAt});

  final String roomId;
  final List<Map<String, dynamic>> messages;
  final int lastSeq;
  final DateTime savedAt;
}

/// Last messages of the most recently opened rooms, so a room opens instantly and offline. Tiny: 50 messages, 10 rooms, 24 h.
/// Every key starts with the user id; a store only ever sees the signed-in user's rooms.
class RoomCacheStore {
  RoomCacheStore({OutingBox? box, String? Function()? currentUser, DateTime Function()? clock})
      : _box = box ?? GetStorageOutingBox(boxName),
        _currentUser = currentUser ?? (() => StorageService.getUser()?.id),
        _clock = clock ?? DateTime.now;

  static const String boxName = 'chat_room_cache_v1';
  static const int maxMessages = 50;
  static const int maxRooms = 10;
  static const Duration maxAge = Duration(hours: 24);
  static RoomCacheStore instance = RoomCacheStore();

  final OutingBox _box;
  final String? Function() _currentUser;
  final DateTime Function() _clock;

  String? get _uid {
    final id = _currentUser();
    return id == null || id.isEmpty ? null : id;
  }

  List<String> _ownKeys(String u) => _box.keys().where((k) => k.startsWith('$u:')).toList();

  Future<void> save(String roomId, List<Map<String, dynamic>> messages, int lastSeq) async {
    final u = _uid;
    if (u == null) return;
    await _box.init();
    final tail = messages.length > maxMessages ? messages.sublist(messages.length - maxMessages) : messages;
    await _box.write(
      '$u:$roomId',
      jsonEncode({'at': _clock().toUtc().toIso8601String(), 'lastSeq': lastSeq, 'messages': tail}),
    );
    await _evict(u);
  }

  Future<RoomSnapshot?> load(String roomId) async {
    final u = _uid;
    if (u == null) return null;
    await _box.init();
    final s = _parse(roomId, _box.read('$u:$roomId'));
    if (s == null || _expired(s)) {
      await _box.remove('$u:$roomId');
      return null;
    }
    return s;
  }

  Future<void> remove(String roomId) async {
    final u = _uid;
    if (u == null) return;
    await _box.init();
    await _box.remove('$u:$roomId');
  }

  /// Clears the signed-in user's rooms only.
  Future<void> clear() async {
    final u = _uid;
    if (u == null) return;
    await wipeFor(u);
  }

  /// Logout or role change: every cached room of that user goes.
  Future<void> wipeFor(String userId) async {
    await _box.init();
    for (final k in _box.keys().where((k) => k.startsWith('$userId:')).toList()) {
      await _box.remove(k);
    }
  }

  int get roomCount {
    final u = _uid;
    return u == null ? 0 : _ownKeys(u).length;
  }

  bool _expired(RoomSnapshot s) => s.savedAt.isBefore(_clock().subtract(maxAge));

  RoomSnapshot? _parse(String id, Object? raw) {
    try {
      final j = raw is String ? jsonDecode(raw) : raw;
      if (j is! Map) return null;
      final at = DateTime.tryParse('${j['at']}');
      final list = j['messages'];
      if (at == null || list is! List) return null;
      return RoomSnapshot(
        roomId: id,
        messages: [for (final m in list) if (m is Map) Map<String, dynamic>.from(m)],
        lastSeq: (j['lastSeq'] as num?)?.toInt() ?? 0,
        savedAt: at,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _evict(String u) async {
    final snaps = <RoomSnapshot>[];
    final prefix = '$u:';
    for (final k in _ownKeys(u)) {
      final s = _parse(k.substring(prefix.length), _box.read(k));
      if (s == null || _expired(s)) {
        await _box.remove(k);
      } else {
        snaps.add(s);
      }
    }
    if (snaps.length <= maxRooms) return;
    snaps.sort((a, b) => a.savedAt.compareTo(b.savedAt));
    for (final s in snaps.take(snaps.length - maxRooms)) {
      await _box.remove('$prefix${s.roomId}');
    }
  }
}
