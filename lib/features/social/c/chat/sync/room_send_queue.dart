import 'dart:async';

import '../../../../buddy/shared/buddy_json.dart';
import '../../../../buddy/shared/buddy_result.dart';
import '../../../shared/social_error_types.dart';
import '../data/social_chat_api.dart';
import '../dm_hub_bridge.dart';
import '../models/chat_models.dart';
import 'chat_sync_bus.dart';
import 'chat_telemetry.dart';
import 'outbox_store.dart';

enum SendFailReason { offline, timeout, server, expired }

typedef AckedCallback = void Function(String cid, ChatMessageModel message);
typedef FailedCallback = void Function(String cid, SendFailReason reason);
typedef RefusedCallback = void Function(String cid, BuddyRefused<Object?> refusal);

class _Item {
  _Item(this.entry, this.order);

  OutboxEntry entry;
  int order;
  bool awaiting = true;
  int throttles = 0;
  DateTime? throttleSince;
  DateTime nextAt = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? inflight;
  Future<void> stored = Future<void>.value();
  bool halted = false;
  bool settled = false;
  bool notified = false;
  final List<Completer<void>> waiters = [];
}

/// One room's send line: persists first, then sends strictly one message at a time in order,
/// hub first with REST fallback and always the same cid (the server dedupes). It never touches lastSeq.
class RoomSendQueue {
  RoomSendQueue({
    required this.roomId,
    required DmTransport transport,
    required SocialChatApi api,
    required OutboxStore outbox,
    DateTime Function()? clock,
    ChatTelemetry? telemetry,
    ChatSyncBus? bus,
    String? userId,
    this.sendBudget = defaultSendBudget,
    this.backoff = const [Duration(seconds: 2), Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 30)],
    this.onAcked,
    this.onFailed,
    this.onRefused,
  })  : _transport = transport,
        _api = api,
        _outbox = outbox,
        _uid = userId ?? outbox.currentUserId,
        _clock = clock ?? DateTime.now,
        _telemetry = telemetry ?? ChatTelemetry.instance {
    _sub = (bus ?? ChatSyncBus.instance).stream.listen(_onSync);
  }

  /// Worst case of one attempt: hub 5 s, then REST connect 15 s + receive 15 s, plus a margin; only a hung attempt exceeds it.
  static const Duration defaultSendBudget = Duration(seconds: 40);

  /// A throttle that states a wait up to this long is retried with the same cid (the message may already be stored).
  static const Duration shortThrottleWait = Duration(seconds: 5);

  /// Consecutive throttle retries (or total throttle time) after which an item stops auto retry and waits for a manual Retry.
  static const int maxThrottleAttempts = 6;
  static const Duration maxThrottleTime = Duration(minutes: 2);

  final String roomId;
  final Duration sendBudget;
  final List<Duration> backoff;
  AckedCallback? onAcked;
  FailedCallback? onFailed;
  RefusedCallback? onRefused;

  final DmTransport _transport;
  final SocialChatApi _api;
  final OutboxStore _outbox;
  final String? _uid;
  final DateTime Function() _clock;
  final ChatTelemetry _telemetry;
  late final StreamSubscription<ChatSyncEvent> _sub;

  final List<_Item> _items = [];
  Timer? _wake;
  bool _pumping = false;
  bool _disposed = false;
  int _order = 0;

  List<OutboxEntry> get pending => _items.map((i) => i.entry).toList(growable: false);

  List<OutboxEntry> pendingFor(String room) => room == roomId ? pending : const [];

  bool get hasInflight => _items.any((i) => i.inflight != null);

  bool has(String cid) => _items.any((i) => i.entry.cid == cid);

  void _onSync(ChatSyncEvent e) {
    final r = e.reason;
    if (r != ChatSyncReason.reconnect && r != ChatSyncReason.connectivity && r != ChatSyncReason.resume && r != ChatSyncReason.manual) return;
    if (e.roomId != null && e.roomId != roomId) return;
    kick();
  }

  /// Retry everything now (socket back, network back, app resumed). Refused entries stay stopped.
  void kick() {
    if (_disposed) return;
    final now = _clock();
    for (final i in _items) {
      if (i.halted) continue;
      i.notified = false;
      if (i.throttles == 0 && i.nextAt.isAfter(now)) i.nextAt = now;
    }
    unawaited(_pump());
  }

  /// Reads this room's outbox entries (app start, room open) and sends them in order.
  Future<void> resume() async {
    if (!_usable) return;
    List<OutboxEntry> saved;
    try {
      saved = await _outbox.forRoom(roomId, uid: _uid);
    } catch (_) {
      return;
    }
    for (final e in saved) {
      if (_disposed) return;
      if (has(e.cid)) continue;
      final item = _Item(e.copyWith(state: e.refused ? OutboxState.failed : OutboxState.pending), ++_order);
      if (e.refused) {
        item.halted = true;
        item.notified = true;
      }
      _items.add(item);
    }
    _sort();
    unawaited(_pump());
  }

  Future<void> enqueue(String cid, String text) async {
    if (_disposed || has(cid)) return;
    if (!_usable) {
      onFailed?.call(cid, SendFailReason.server);
      return;
    }
    final entry = OutboxEntry(cid: cid, roomId: roomId, text: text, createdAt: _clock());
    final item = _Item(entry, ++_order);
    item.stored = _outbox.put(entry, uid: _uid).catchError((Object _) {});
    _items.add(item);
    _sort();
    await item.stored;
    unawaited(_pump());
  }

  /// Manual Retry: lifts a refusal or backoff and sends again with the same cid. A refused entry was skipped by the
  /// messages behind it, so it goes to the back of the line (server order = bubble order); true when its place changed.
  bool retryNow(String cid) {
    final i = _find(cid);
    if (i == null) return false;
    var moved = false;
    if (i.halted) {
      i.entry = i.entry.copyWith(createdAt: _clock(), refused: false);
      i.order = ++_order;
      final before = _items.indexOf(i);
      _sort();
      moved = _items.indexOf(i) != before;
      unawaited(_persist(i, OutboxState.pending));
    }
    i.halted = false;
    i.notified = false;
    i.throttles = 0;
    i.throttleSince = null;
    i.awaiting = true;
    i.nextAt = _clock();
    for (final h in _items) {
      if (identical(h, i)) break;
      if (!h.halted) {
        h.nextAt = i.nextAt;
        break;
      }
    }
    unawaited(_pump());
    return moved;
  }

  /// Completes when the current send round of [cid] has ended: acked, refused, failed (itself or the message ahead of it
  /// backing off), dropped or the queue closed. A refused (halted) entry has no round.
  Future<void> whenAttempted(String cid) {
    final i = _find(cid);
    if (i == null || i.settled || i.halted || !i.awaiting) return Future<void>.value();
    final c = Completer<void>();
    i.waiters.add(c);
    return c.future;
  }

  void _release(_Item i) {
    i.awaiting = false;
    for (final w in i.waiters) {
      if (!w.isCompleted) w.complete();
    }
    i.waiters.clear();
  }

  Future<void> discard(String cid) async {
    final i = _find(cid);
    if (i != null) i.settled = true;
    _items.removeWhere((i) => i.entry.cid == cid);
    try {
      await _outbox.remove(cid, uid: _uid);
    } catch (_) {}
    unawaited(_pump());
  }

  void dispose() {
    _disposed = true;
    _wake?.cancel();
    _wake = null;
    _sub.cancel();
    for (final i in _items) {
      i.settled = true;
      _release(i);
    }
  }

  _Item? _find(String cid) {
    for (final i in _items) {
      if (i.entry.cid == cid) return i;
    }
    return null;
  }

  bool get _usable => _uid != null;

  void _sort() => _items.sort((a, b) {
        final c = a.entry.createdAt.compareTo(b.entry.createdAt);
        return c != 0 ? c : a.order.compareTo(b.order);
      });

  bool _expired(_Item i) => _clock().difference(i.entry.createdAt) >= OutboxStore.maxAge;

  Future<void> _pump() async {
    if (_pumping || _disposed) return;
    _pumping = true;
    try {
      while (!_disposed) {
        _Item? head;
        for (final i in _items) {
          if (!i.halted) {
            head = i;
            break;
          }
        }
        if (head == null) return;
        if (_expired(head)) {
          await _drop(head, SendFailReason.expired);
          continue;
        }
        if (head.inflight != null) return;
        final now = _clock();
        if (head.nextAt.isAfter(now)) {
          _schedule(head.nextAt.difference(now));
          return;
        }
        head.inflight = _attempt(head);
        // Strict order: the next message waits until this one is acked, refused, dropped or failed (failed waits for its backoff).
        await head.inflight;
        head.inflight = null;
        _release(head);
        if (!head.settled && !head.halted) {
          _schedule(head.nextAt.difference(_clock()));
          return;
        }
      }
    } finally {
      _pumping = false;
    }
  }

  void _schedule(Duration d) {
    _wake?.cancel();
    final wait = d.isNegative ? Duration.zero : d;
    _wake = Timer(wait, () {
      _wake = null;
      unawaited(_pump());
    });
  }

  Future<void> _drop(_Item i, SendFailReason reason) async {
    i.settled = true;
    _items.remove(i);
    _release(i);
    try {
      await _outbox.remove(i.entry.cid, uid: _uid);
    } catch (_) {}
    _telemetry.count(ChatTelemetryNames.sendFailed, tags: {'reason': reason.name});
    if (!_disposed) onFailed?.call(i.entry.cid, reason);
  }

  Future<void> _persist(_Item i, OutboxState state) async {
    if (i.settled || _disposed) return;
    i.entry = i.entry.copyWith(state: state);
    try {
      await _outbox.put(i.entry, uid: _uid);
    } catch (_) {}
  }

  Future<void> _attempt(_Item i) async {
    final started = _clock();
    await i.stored;
    if (i.settled || _disposed) return;
    i.entry = i.entry.copyWith(attempts: i.entry.attempts + 1);
    await _persist(i, OutboxState.sending);
    if (i.settled || _disposed) return;
    final budget = Timer(sendBudget, () {
      if (i.settled) return;
      unawaited(_transient(i, SendFailReason.timeout));
    });
    try {
      await _deliver(i, started);
    } finally {
      budget.cancel();
    }
  }

  Future<void> _deliver(_Item i, DateTime started) async {
    final cid = i.entry.cid;
    final text = i.entry.text;
    Map<String, dynamic>? hub;
    try {
      hub = await _transport.send(roomId, cid, text);
    } catch (_) {
      hub = null;
    }
    if (i.settled || _disposed) return;
    if (hub != null) {
      _telemetry.count(ChatTelemetryNames.sendPath, tags: {'path': 'hub'});
      if (BuddyJson.boolean(hub['ok'])) {
        await _acked(i, started, ChatMessageModel.fromJson(BuddyJson.map(hub['message'])));
      } else {
        final type = BuddyJson.strOrNull(hub['type']);
        final data = BuddyJson.map(hub['data']);
        final stated = BuddyResult.statedWait(data);
        final refused = BuddyRefused<Object?>(
          type: type,
          statusCode: _statusOf(type),
          message: BuddyJson.strOrNull(hub['message']),
          data: data,
          shortThrottle: type == SocialErrorTypes.tooManyRequests && stated == null,
        );
        await _refusal(i, refused);
      }
      return;
    }
    _telemetry.count(ChatTelemetryNames.sendPath, tags: {'path': 'rest'});
    final r = await _api.send(roomId, clientMessageId: cid, text: text);
    if (i.settled || _disposed) return;
    switch (r) {
      case BuddyOk(:final value):
        await _acked(i, started, value);
      case BuddyRefused():
        await _refusal(i, r);
      case BuddyOffline():
        await _transient(i, r.slow ? SendFailReason.timeout : SendFailReason.offline);
      case BuddyFailed():
        await _transient(i, SendFailReason.server);
    }
  }

  static int _statusOf(String? type) => switch (type) {
        SocialErrorTypes.newChatLimit || SocialErrorTypes.tooManyRequests => 429,
        SocialErrorTypes.roomNotFound || SocialErrorTypes.personNotFound => 404,
        SocialErrorTypes.cannotMessage || SocialErrorTypes.seekerOnly || SocialErrorTypes.guidelinesNotAccepted => 403,
        SocialErrorTypes.textTooLong => 400,
        _ => 409,
      };

  Future<void> _acked(_Item i, DateTime started, ChatMessageModel m) async {
    i.settled = true;
    _items.remove(i);
    _telemetry.timing(ChatTelemetryNames.ackMs, _clock().difference(started).inMilliseconds);
    try {
      await _outbox.remove(i.entry.cid, uid: _uid);
    } catch (_) {}
    if (!_disposed) onAcked?.call(i.entry.cid, m);
    unawaited(_pump());
  }

  /// A server answer that is not a network problem. 401, typed 5xx, a short throttle (no stated wait or one up to 5 s) are
  /// retried; every other refusal (Plus lock, read-only, blocked, longer stated wait) stops auto retry and goes to the caller.
  /// The entry is always kept as a refused (not auto-resent) entry; with no caller attached the room adopts it on reopen.
  Future<void> _refusal(_Item i, BuddyRefused<Object?> r) async {
    final wait = r.waitSeconds;
    final shortWait = r.rateLimited && r.type != SocialErrorTypes.newChatLimit && wait != null && wait <= shortThrottleWait.inSeconds;
    final throttled = (r.rateLimited && r.shortThrottle) || shortWait;
    if (r.signedOut || r.statusCode >= 500 || throttled) {
      if (throttled && _throttleSpent(i)) {
        await _giveUp(i);
        return;
      }
      await _transient(i, r.statusCode >= 500 ? SendFailReason.server : SendFailReason.offline,
          minWait: shortWait ? Duration(seconds: wait) : null, throttle: throttled);
      return;
    }
    if (_disposed || i.settled) return;
    _telemetry.count(ChatTelemetryNames.sendFailed, tags: {'reason': 'refused', 'type': r.type ?? 'unknown'});
    i.halted = true;
    i.notified = true;
    i.entry = i.entry.copyWith(refused: true);
    await _persist(i, OutboxState.failed);
    _release(i);
    if (_disposed || i.settled) return;
    onRefused?.call(i.entry.cid, r);
    unawaited(_pump());
  }

  bool _throttleSpent(_Item i) {
    final since = i.throttleSince;
    return i.throttles >= maxThrottleAttempts || (since != null && _clock().difference(since) >= maxThrottleTime);
  }

  /// Throttled too long: stop auto retry (the entry stays on disk as failed), tell the bubble, let the messages behind go on.
  Future<void> _giveUp(_Item i) async {
    if (i.halted || i.settled || _disposed) return;
    i.halted = true;
    i.notified = true;
    i.entry = i.entry.copyWith(refused: true);
    await _persist(i, OutboxState.failed);
    _release(i);
    if (_disposed || i.settled) return;
    _telemetry.count(ChatTelemetryNames.sendFailed, tags: {'reason': SendFailReason.offline.name, 'throttle': 'capped'});
    onFailed?.call(i.entry.cid, SendFailReason.offline);
    unawaited(_pump());
  }

  Future<void> _transient(_Item i, SendFailReason reason, {Duration? minWait, bool throttle = false}) async {
    if (i.halted || i.settled) return;
    if (throttle) {
      i.throttles++;
      i.throttleSince ??= _clock();
    } else {
      i.throttles = 0;
      i.throttleSince = null;
    }
    final step = (i.entry.attempts - 1).clamp(0, backoff.length - 1);
    var delay = backoff[step];
    if (minWait != null && minWait > delay) delay = minWait;
    i.nextAt = _clock().add(delay);
    await _persist(i, OutboxState.failed);
    _release(i);
    if (_disposed) return;
    _notifyFailed(reason);
    if (i.inflight == null) _schedule(delay);
  }

  /// The head is in backoff: every bubble waiting behind it is told too (failed + Retry), each one once per retry round.
  void _notifyFailed(SendFailReason reason) {
    for (final x in List<_Item>.of(_items)) {
      if (x.notified || x.halted || x.settled) continue;
      x.notified = true;
      _telemetry.count(ChatTelemetryNames.sendFailed, tags: {'reason': reason.name});
      _release(x);
      onFailed?.call(x.entry.cid, reason);
    }
  }
}
