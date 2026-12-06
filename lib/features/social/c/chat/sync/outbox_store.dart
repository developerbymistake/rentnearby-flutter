import 'dart:convert';

import '../../../../../services/storage_service.dart';
import '../../../../outings/data/outing_cache.dart';

enum OutboxState { pending, sending, failed }

class OutboxEntry {
  OutboxEntry({
    required this.cid,
    required this.roomId,
    required this.text,
    required this.createdAt,
    this.attempts = 0,
    this.state = OutboxState.pending,
    this.refused = false,
  });

  final String cid;
  final String roomId;
  final String text;
  final DateTime createdAt;
  final int attempts;
  final OutboxState state;

  /// The server refused it for good (not a network problem): it is never re-sent on its own.
  final bool refused;

  OutboxEntry copyWith({int? attempts, OutboxState? state, bool? refused, DateTime? createdAt}) => OutboxEntry(
        cid: cid,
        roomId: roomId,
        text: text,
        createdAt: createdAt ?? this.createdAt,
        attempts: attempts ?? this.attempts,
        state: state ?? this.state,
        refused: refused ?? this.refused,
      );

  Map<String, dynamic> toJson() => {
        'cid': cid,
        'roomId': roomId,
        'text': text,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        'state': state.name,
        if (refused) 'refused': true,
      };

  static OutboxEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final cid = j['cid'], roomId = j['roomId'], text = j['text'];
    final at = DateTime.tryParse('${j['createdAt']}');
    if (cid is! String || roomId is! String || text is! String || at == null) return null;
    final st = OutboxState.values.where((s) => s.name == j['state']);
    return OutboxEntry(
      cid: cid,
      roomId: roomId,
      text: text,
      createdAt: at,
      attempts: (j['attempts'] as num?)?.toInt() ?? 0,
      state: st.isEmpty ? OutboxState.pending : st.first,
      refused: j['refused'] == true,
    );
  }
}

/// Unsent messages kept on disk so they survive a kill. Entries older than 24 h (the message life) are dropped.
/// Every key starts with the user id; a store only ever sees the signed-in user's entries.
class OutboxStore {
  OutboxStore({OutingBox? box, String? Function()? currentUser, DateTime Function()? clock})
      : _box = box ?? GetStorageOutingBox(boxName),
        _currentUser = currentUser ?? (() => StorageService.getUser()?.id),
        _clock = clock ?? DateTime.now;

  static const String boxName = 'chat_outbox_v1';
  static const Duration maxAge = Duration(hours: 24);
  static OutboxStore instance = OutboxStore();

  final OutingBox _box;
  final String? Function() _currentUser;
  final DateTime Function() _clock;

  String? get _uid {
    final id = _currentUser();
    return id == null || id.isEmpty ? null : id;
  }

  /// The signed-in user now; a queue captures it once so a late write never lands under the next user's key.
  String? get currentUserId => _uid;

  int _wipes = 0;

  Future<void> put(OutboxEntry e, {String? uid}) async {
    final u = uid ?? _uid;
    if (u == null) return;
    final wipes = _wipes;
    await _box.init();
    if (wipes != _wipes) return;
    final key = '$u:${e.cid}';
    await _box.write(key, jsonEncode(e.toJson()));
    if (wipes != _wipes) await _box.remove(key);
  }

  Future<void> remove(String cid, {String? uid}) async {
    final u = uid ?? _uid;
    if (u == null) return;
    await _box.init();
    await _box.remove('$u:$cid');
  }

  List<String> _ownKeys(String u) => _box.keys().where((k) => k.startsWith('$u:')).toList();

  Future<List<OutboxEntry>> all({String? uid}) async {
    final u = uid ?? _uid;
    if (u == null) return [];
    await _box.init();
    final out = <OutboxEntry>[];
    final cutoff = _clock().subtract(maxAge);
    for (final k in _ownKeys(u)) {
      OutboxEntry? e;
      try {
        final raw = _box.read(k);
        e = OutboxEntry.fromJson(raw is String ? jsonDecode(raw) : raw);
      } catch (_) {}
      if (e == null || e.createdAt.isBefore(cutoff)) {
        await _box.remove(k);
        continue;
      }
      out.add(e);
    }
    out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return out;
  }

  Future<List<OutboxEntry>> forRoom(String roomId, {String? uid}) async => (await all(uid: uid)).where((e) => e.roomId == roomId).toList();

  Future<int> prune() async {
    final u = _uid;
    if (u == null) return 0;
    await _box.init();
    final before = _ownKeys(u).length;
    await all();
    return before - _ownKeys(u).length;
  }

  /// Logout or role change: every unsent entry of that user goes.
  Future<void> wipeFor(String userId) async {
    _wipes++;
    await _box.init();
    for (final k in _box.keys().where((k) => k.startsWith('$userId:')).toList()) {
      await _box.remove(k);
    }
  }
}
