import 'dart:async';

import '../data/social_chat_api.dart';
import '../dm_hub_bridge.dart';
import 'chat_sync_bus.dart';
import 'outbox_store.dart';
import 'room_send_queue.dart';

typedef RoomSendQueueFactory = RoomSendQueue Function(String roomId);

/// The only owner of RoomSendQueue instances: one queue per room, shared by the room controller and the app-wide flush.
class RoomSendQueues {
  RoomSendQueues({required RoomSendQueueFactory factory, required OutboxStore outbox, ChatSyncBus? bus})
      : _factory = factory,
        _outbox = outbox,
        _bus = bus ?? ChatSyncBus.instance;

  static RoomSendQueues? _instance;

  /// Set once at app start (login) with the real transport and api; the controller then calls of(roomId).
  static RoomSendQueues get instance {
    final i = _instance;
    if (i == null) throw StateError('RoomSendQueues.install was not called');
    return i;
  }

  /// Session start: the real hub bridge, REST api and disk outbox; resumes every unsent row at once.
  static RoomSendQueues installDefault() {
    final outbox = OutboxStore.instance;
    final q = install(RoomSendQueues(
      outbox: outbox,
      factory: (id) => RoomSendQueue(roomId: id, transport: DmHubBridge.instance, api: const SocialChatApi(), outbox: outbox),
    ));
    q.start();
    return q;
  }

  static bool get installed => _instance != null;

  static RoomSendQueues install(RoomSendQueues q) {
    _instance?.dispose();
    return _instance = q;
  }

  /// Logout or role change: stops every queue (the outbox itself is wiped by OutboxStore.wipeFor).
  static void reset() {
    _instance?.dispose();
    _instance = null;
  }

  final RoomSendQueueFactory _factory;
  final OutboxStore _outbox;
  final ChatSyncBus _bus;
  final Map<String, RoomSendQueue> _queues = {};
  StreamSubscription<ChatSyncEvent>? _sub;
  bool _flushing = false;
  bool _again = false;
  bool _disposed = false;

  int get length => _queues.length;

  RoomSendQueue of(String roomId) => _queues.putIfAbsent(roomId, () => _factory(roomId));

  bool get hasInflight => _queues.values.any((q) => q.hasInflight);

  bool has(String roomId) => _queues.containsKey(roomId);

  /// Listens for app start, reconnect, connectivity and resume events and flushes every room that has unsent entries.
  void start() {
    if (_disposed || _sub != null) return;
    _sub = _bus.stream.listen((e) {
      final r = e.reason;
      if (r == ChatSyncReason.reconnect || r == ChatSyncReason.connectivity || r == ChatSyncReason.resume || r == ChatSyncReason.manual) {
        unawaited(resumeAll());
      }
    });
    unawaited(resumeAll());
  }

  /// Rooms nobody opened included: every room in the outbox gets its queue and is resumed.
  Future<void> resumeAll() async {
    if (_disposed) return;
    if (_flushing) {
      _again = true;
      return;
    }
    _flushing = true;
    try {
      do {
        _again = false;
        List<OutboxEntry> all;
        try {
          all = await _outbox.all();
        } catch (_) {
          all = const [];
        }
        if (_disposed) return;
        for (final room in all.map((e) => e.roomId).toSet()) {
          await of(room).resume();
        }
      } while (_again && !_disposed);
    } finally {
      _flushing = false;
    }
  }

  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _sub = null;
    for (final q in _queues.values) {
      q.dispose();
    }
    _queues.clear();
  }
}
