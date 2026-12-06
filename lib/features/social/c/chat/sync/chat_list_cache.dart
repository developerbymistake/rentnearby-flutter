import 'dart:convert';

import 'package:get/get.dart';

import '../../../../../controllers/auth_controller.dart';
import '../../../../outings/data/outing_cache.dart';
import '../../../shared/social_models.dart';

class CachedRooms {
  const CachedRooms({required this.items, required this.nextCursor, required this.unread, required this.savedAt});

  final List<Map<String, dynamic>> items;
  final String? nextCursor;
  final ChatUnread unread;
  final DateTime savedAt;
}

/// First page of every chat list, so Chats opens at once and refreshes behind it.
/// Every key starts with the user id; a store only ever sees the signed-in user's lists.
class ChatListCache {
  ChatListCache({OutingBox? box, String? Function()? currentUser, DateTime Function()? clock})
      : _box = box ?? GetStorageOutingBox(boxName),
        _currentUser = currentUser ?? _authId,
        _clock = clock ?? DateTime.now;

  static const String boxName = 'chat_list_cache_v1';
  static const Duration maxAge = Duration(days: 3);
  static ChatListCache instance = ChatListCache();

  static String? _authId() => Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;

  final OutingBox _box;
  final String? Function() _currentUser;
  final DateTime Function() _clock;

  String? get _uid {
    final id = _currentUser();
    return id == null || id.isEmpty ? null : id;
  }

  String? get currentUid => _uid;

  Future<void> saveRooms(String bucket, List<Map<String, dynamic>> items, String? nextCursor, ChatUnread unread, {String? uid}) async {
    final u = _uid;
    if (u == null || uid != null && uid != u) return;
    await _box.init();
    await _box.write(
      '$u:rooms:$bucket',
      jsonEncode({
        'at': _clock().toUtc().toIso8601String(),
        'items': items,
        'next': nextCursor,
        'unread': {'people': unread.people, 'trips': unread.trips, 'requests': unread.requests, 'total': unread.total},
      }),
    );
  }

  Future<CachedRooms?> loadRooms(String bucket) async {
    final u = _uid;
    if (u == null) return null;
    await _box.init();
    final j = _read('$u:rooms:$bucket');
    final at = j == null ? null : DateTime.tryParse('${j['at']}');
    final items = j?['items'];
    if (j == null || at == null || items is! List || _expired(at)) return null;
    final unread = j['unread'];
    return CachedRooms(
      items: [for (final m in items) if (m is Map) Map<String, dynamic>.from(m)],
      nextCursor: j['next'] is String ? j['next'] as String : null,
      unread: ChatUnread.fromJson(unread is Map ? Map<String, dynamic>.from(unread) : null),
      savedAt: at,
    );
  }

  Future<void> saveConversations(Map<String, dynamic> data, {String? uid}) async {
    final u = _uid;
    if (u == null || uid != null && uid != u) return;
    await _box.init();
    await _box.write('$u:convs', jsonEncode({'at': _clock().toUtc().toIso8601String(), 'data': data}));
  }

  Future<Map<String, dynamic>?> loadConversations() async {
    final u = _uid;
    if (u == null) return null;
    await _box.init();
    final j = _read('$u:convs');
    final at = j == null ? null : DateTime.tryParse('${j['at']}');
    final data = j?['data'];
    if (at == null || data is! Map || _expired(at)) return null;
    return Map<String, dynamic>.from(data);
  }

  Future<void> wipeFor(String userId) async {
    await _box.init();
    for (final k in _box.keys().where((k) => k.startsWith('$userId:')).toList()) {
      await _box.remove(k);
    }
  }

  bool _expired(DateTime at) => at.isBefore(_clock().subtract(maxAge));

  Map<String, dynamic>? _read(String key) {
    try {
      final raw = _box.read(key);
      final j = raw is String ? jsonDecode(raw) : raw;
      return j is Map ? Map<String, dynamic>.from(j) : null;
    } catch (_) {
      return null;
    }
  }
}
