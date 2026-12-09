import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../../../buddy/shared/buddy_json.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/social_models.dart';
import 'data/social_chat_api.dart';
import 'models/chat_models.dart';
import 'sync/chat_sync_bus.dart';
import 'sync/chat_telemetry.dart';

sealed class DmEvent {
  const DmEvent();
}

class DmMessageEvent extends DmEvent {
  const DmMessageEvent({required this.roomId, required this.kind, required this.roomStatus, required this.message});

  final String roomId;
  final String kind;
  final String roomStatus;
  final ChatMessageModel message;
}

class DmReadEvent extends DmEvent {
  const DmReadEvent({required this.roomId, required this.userId, required this.seq});

  final String roomId;
  final String userId;
  final int seq;
}

class DmRoomChangedEvent extends DmEvent {
  const DmRoomChangedEvent({required this.roomId, required this.status, required this.lock, this.lockReason});

  final String roomId;
  final String status;
  // null = the server sent no lock: refetch the room, never assume none.
  final String? lock;
  final String? lockReason;
}

class DmRoomSettingsEvent extends DmEvent {
  const DmRoomSettingsEvent({required this.roomId, required this.onlyOwnerSends, required this.ownerName});

  final String roomId;
  final bool onlyOwnerSends;
  final String ownerName;
}

class DmUnreadEvent extends DmEvent {
  const DmUnreadEvent(this.unread);

  final ChatUnread unread;
}

class DmSelfReadEvent extends DmEvent {
  const DmSelfReadEvent({required this.roomId, required this.seq, required this.unread});

  final String roomId;
  final int seq;
  final int unread;
}

class DmRoomRefreshEvent extends DmEvent {
  const DmRoomRefreshEvent({required this.roomId, this.tripId});

  final String roomId;
  final String? tripId;
}

class DmResyncEvent extends DmEvent {
  const DmResyncEvent({required this.reason, this.retryAfterMs});

  final String reason;
  final int? retryAfterMs;
}

class DmSessionEndedEvent extends DmEvent {
  const DmSessionEndedEvent(this.reason);

  final String reason;
}

class DmOfficialChatEvent extends DmEvent {
  const DmOfficialChatEvent(this.seq);

  final int seq;
}

class DmReconnectedEvent extends DmEvent {
  const DmReconnectedEvent();
}

abstract class DmTransport {
  Stream<DmEvent> get events;

  Future<Map<String, dynamic>?> send(String roomId, String clientMessageId, String text);

  void read(String roomId, int seq);
}

/// The slice of the SignalR connection the bridge needs, so tests can fake it.
abstract class DmHubPort {
  bool get connected;

  void on(String event, void Function(List<Object?>?) handler);

  void off(String event);

  Future<Object?> invoke(String method, List<Object> args);
}

class _SignalRPort implements DmHubPort {
  _SignalRPort(this._c);

  final HubConnection _c;

  @override
  bool get connected => _c.state == HubConnectionState.Connected;

  @override
  void on(String event, void Function(List<Object?>?) handler) => _c.on(event, handler);

  @override
  void off(String event) => _c.off(event);

  @override
  Future<Object?> invoke(String method, List<Object> args) => _c.invoke(method, args: args);
}

typedef DmRestRead = Future<BuddyResult<ChatUnread>> Function(String roomId, int seq);

class DmHubBridge implements DmTransport {
  DmHubBridge._()
      : _restRead = ((r, s) => const SocialChatApi().read(r, s)),
        readDebounce = defaultReadDebounce,
        _now = DateTime.now,
        _bus = null;

  @visibleForTesting
  DmHubBridge.forTest({
    DmRestRead? restRead,
    this.readDebounce = const Duration(milliseconds: 10),
    DateTime Function()? now,
    ChatSyncBus? bus,
  })  : _restRead = restRead ?? ((r, s) async => BuddyFailed<ChatUnread>(message: 'no rest')),
        _now = now ?? DateTime.now,
        _bus = bus;

  static final DmHubBridge instance = DmHubBridge._();

  static const Duration sendTimeout = Duration(seconds: 5);
  static const Duration defaultReadDebounce = Duration(seconds: 1);
  static const Duration readRetryDelay = Duration(seconds: 5);
  static const Duration parseSyncGap = Duration(seconds: 2);
  static const int maxRefusedReads = 6;
  static const List<String> _events = [
    'DmMessage', 'DmRead', 'DmRoomChanged', 'DmRoomSettings', 'DmUnread', 'SessionEnded', 'DmSelfRead', 'DmRoomRefresh', 'DmResync',
    'OfficialChat',
  ];

  final Duration readDebounce;
  final DmRestRead _restRead;
  final DateTime Function() _now;
  final ChatSyncBus? _bus;
  final _controller = StreamController<DmEvent>.broadcast();
  DmHubPort? _port;
  final Map<String, int> _pendingRead = {};
  final Map<String, int> _refused = {};
  final Map<String, DateTime> _lastParseSync = {};
  Timer? _readTimer;
  StreamSubscription<ChatSyncEvent>? _busSub;
  bool _flushing = false;
  bool _flushAgain = false;
  int _generation = 0;

  ChatSyncBus get _syncBus => _bus ?? ChatSyncBus.instance;

  static void attach(HubConnection connection) => instance.attachPort(_SignalRPort(connection));

  /// Logout or session end: drops pending reads (they belong to the signed-in account).
  static void detach() => instance.reset();

  static void notifyReconnected() => instance._onReconnected();

  /// App pause: sends the pending reads now instead of waiting for the debounce.
  static void flushNow() => unawaited(instance.flushReads());

  @override
  Stream<DmEvent> get events => _controller.stream;

  @visibleForTesting
  Map<String, int> get pendingReads => Map.unmodifiable(_pendingRead);

  void _onReconnected() {
    _controller.add(const DmReconnectedEvent());
    _kick();
  }

  void attachPort(DmHubPort port) {
    _unbind();
    _port = port;
    for (final e in _handlers.entries) {
      port.on(e.key, (a) => _emit(e.key, a, e.value));
    }
    _busSub ??= _syncBus.stream.listen((e) {
      if (e.reason == ChatSyncReason.manual || e.reason == ChatSyncReason.push || e.reason == ChatSyncReason.resyncHint) return;
      _kick();
    });
    if (_pendingRead.isNotEmpty) _kick();
  }

  void reset() {
    _unbind();
    _readTimer?.cancel();
    _readTimer = null;
    _busSub?.cancel();
    _busSub = null;
    _generation++;
    _pendingRead.clear();
    _refused.clear();
    _lastParseSync.clear();
  }

  void _unbind() {
    final p = _port;
    _port = null;
    if (p == null) return;
    for (final e in _events) {
      p.off(e);
    }
  }

  static Map<String, DmEvent Function(Map<String, dynamic>)> get _handlers => {
        'DmMessage': _message,
        'DmRead': (m) => DmReadEvent(roomId: BuddyJson.str(m['roomId']), userId: BuddyJson.str(m['userId']), seq: BuddyJson.integer(m['seq'])),
        'DmRoomChanged': (m) => DmRoomChangedEvent(roomId: BuddyJson.str(m['roomId']), status: BuddyJson.str(m['status']), lock: BuddyJson.strOrNull(m['lock']), lockReason: BuddyJson.strOrNull(m['lockReason'])),
        'DmRoomSettings': (m) => DmRoomSettingsEvent(roomId: BuddyJson.str(m['roomId']), onlyOwnerSends: BuddyJson.boolean(m['onlyOwnerSends']), ownerName: BuddyJson.str(m['ownerName'])),
        'DmUnread': (m) => DmUnreadEvent(ChatUnread.fromJson(m)),
        'SessionEnded': (m) => DmSessionEndedEvent(BuddyJson.str(m['reason'])),
        'DmSelfRead': (m) => DmSelfReadEvent(roomId: BuddyJson.str(m['roomId']), seq: BuddyJson.integer(m['seq']), unread: BuddyJson.integer(m['unread'])),
        'DmRoomRefresh': (m) => DmRoomRefreshEvent(roomId: BuddyJson.str(m['roomId']), tripId: BuddyJson.strOrNull(m['tripId']),
    ),
    'OfficialChat': (m) => DmOfficialChatEvent(BuddyJson.integer(m['seq'])),
        'DmResync': (m) => DmResyncEvent(reason: BuddyJson.str(m['reason']), retryAfterMs: BuddyJson.intOrNull(m['retryAfterMs'])),
      };

  static DmEvent _message(Map<String, dynamic> m) {
    final raw = m['message'];
    final roomId = BuddyJson.str(m['roomId']);
    if (raw is! Map || roomId.isEmpty || BuddyJson.integer(raw['seq']) <= 0) throw const FormatException('DmMessage');
    return DmMessageEvent(
      roomId: roomId,
      kind: BuddyJson.str(m['kind'], RoomKind.direct),
      roomStatus: BuddyJson.str(m['roomStatus'], RoomStatus.active),
      message: ChatMessageModel.fromJson(BuddyJson.map(raw)),
    );
  }

  void _emit(String name, List<Object?>? args, DmEvent Function(Map<String, dynamic>) parse) {
    final first = (args == null || args.isEmpty) ? null : args.first;
    if (first is! Map) {
      _parseFailed(name, first, null);
      return;
    }
    final map = BuddyJson.map(first);
    try {
      _controller.add(parse(map));
    } catch (e) {
      _parseFailed(name, first, e, map: map);
    }
  }

  void _parseFailed(String name, Object? payload, Object? error, {Map<String, dynamic>? map}) {
    final size = payload is Map ? payload.length : (payload == null ? 0 : 1);
    ChatTelemetry.instance.count(ChatTelemetryNames.parseFail, tags: {
      'event': name,
      'size': '$size',
      if (error != null) 'type': error.runtimeType.toString(),
    });
    final roomId = map == null ? null : _roomIdOf(map);
    if (roomId == null || roomId.isEmpty) return;
    final now = _now();
    final last = _lastParseSync[roomId];
    if (last != null && now.difference(last) < parseSyncGap) return;
    _lastParseSync[roomId] = now;
    _syncBus.fire(ChatSyncReason.manual, roomId: roomId);
  }

  static String? _roomIdOf(Map<String, dynamic> m) {
    final direct = BuddyJson.strOrNull(m['roomId']);
    if (direct != null) return direct;
    final inner = m['message'];
    return inner is Map ? BuddyJson.strOrNull(inner['roomId']) : null;
  }

  @override
  Future<Map<String, dynamic>?> send(String roomId, String clientMessageId, String text) async {
    final p = _port;
    if (p == null || !p.connected) {
      ChatTelemetry.instance.count(ChatTelemetryNames.sendPath, tags: {'path': 'hub_down'});
      return null;
    }
    try {
      final r = await p.invoke('DmSend', [roomId, clientMessageId, text]).timeout(sendTimeout);
      return r is Map ? BuddyJson.map(r) : null;
    } catch (e) {
      ChatTelemetry.instance.count(ChatTelemetryNames.sendPath, tags: {'path': 'hub_error', 'type': e.runtimeType.toString()});
      return null;
    }
  }

  @override
  void read(String roomId, int seq) {
    final had = _pendingRead[roomId] ?? 0;
    if (seq <= had) return;
    _pendingRead[roomId] = seq;
    _schedule(readDebounce);
  }

  void _schedule(Duration after) => _readTimer ??= Timer(after, () {
        _readTimer = null;
        unawaited(flushReads());
      });

  void _kick() {
    if (_pendingRead.isEmpty) return;
    _readTimer?.cancel();
    _readTimer = null;
    unawaited(flushReads());
  }

  @visibleForTesting
  Future<void> flushReads() async {
    if (_flushing) {
      _flushAgain = true;
      return;
    }
    _flushing = true;
    try {
      do {
        _flushAgain = false;
        await _flushOnce();
      } while (_flushAgain && _pendingRead.isNotEmpty);
    } finally {
      _flushing = false;
    }
  }

  Future<void> _flushOnce() async {
    final gen = _generation;
    Duration? retry;
    for (final e in Map<String, int>.from(_pendingRead).entries) {
      if (gen != _generation) return;
      if (_pendingRead[e.key] != e.value) continue;
      final wait = await _sendRead(e.key, e.value);
      if (gen != _generation) return;
      if (wait != null && (retry == null || wait < retry)) retry = wait;
    }
    if (retry != null && _pendingRead.isNotEmpty) _schedule(retry);
  }

  void _done(String roomId, int seq) {
    if (_pendingRead[roomId] == seq) _pendingRead.remove(roomId);
    _refused.remove(roomId);
  }

  // A server refusal is retried a few times, then dropped (the room is not readable by this user).
  Duration? _refusedRetry(String roomId, int seq) {
    final n = (_refused[roomId] ?? 0) + 1;
    if (n >= maxRefusedReads) {
      _done(roomId, seq);
      return null;
    }
    _refused[roomId] = n;
    ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'refused'});
    return readRetryDelay;
  }

  // Returns how long to wait before retrying, null when this entry is settled.
  Future<Duration?> _sendRead(String roomId, int seq) async {
    final p = _port;
    final gen = _generation;
    try {
      if (p != null && p.connected) {
        final r = await p.invoke('DmRead', [roomId, seq]).timeout(sendTimeout);
        if (gen != _generation) return null;
        if (r is Map) {
          if (BuddyJson.boolean(r['throttled'])) {
            ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'throttled'});
            final ms = BuddyJson.intOrNull(r['retryAfterMs']) ?? readRetryDelay.inMilliseconds;
            return Duration(milliseconds: ms < 500 ? 500 : ms);
          }
          if (r.containsKey('ok') && !BuddyJson.boolean(r['ok'])) return _refusedRetry(roomId, seq);
        }
        _done(roomId, seq);
        return null;
      }
      final r = await _restRead(roomId, seq);
      if (gen != _generation) return null;
      if (r is BuddyOk<ChatUnread>) {
        _controller.add(DmUnreadEvent(r.value));
        _done(roomId, seq);
        return null;
      }
      if (r is BuddyRefused<ChatUnread>) {
        if (r.rateLimited) {
          ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'rest_throttled'});
          final wait = Duration(seconds: r.retryAfterSeconds ?? readRetryDelay.inSeconds);
          return wait < const Duration(milliseconds: 500) ? const Duration(milliseconds: 500) : wait;
        }
        if (r.signedOut) {
          ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'signed_out'});
          return readRetryDelay;
        }
        return _refusedRetry(roomId, seq);
      }
      ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'rest_failed'});
      return readRetryDelay;
    } catch (e) {
      ChatTelemetry.instance.count(ChatTelemetryNames.readRetry, tags: {'why': 'error', 'type': e.runtimeType.toString()});
      return readRetryDelay;
    }
  }
}
