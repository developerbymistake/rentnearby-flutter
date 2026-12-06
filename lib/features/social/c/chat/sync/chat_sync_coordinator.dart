import 'dart:async';
import 'dart:math';

import '../../../../../services/hub_link.dart';
import '../../../../../services/push_draw.dart';
import '../../../shared/social_me_controller.dart';
import '../dm_hub_bridge.dart';
import '../open_room_tracker.dart';
import 'chat_sync_bus.dart';
import 'room_send_queues.dart';

typedef SyncTimerFactory = Timer Function(Duration delay, void Function() run);

/// The catch-up contract: opening the app, a chat push or a server resync hint brings the chat to the server state at once.
class ChatSyncCoordinator {
  ChatSyncCoordinator({
    ChatSyncBus? bus,
    HubLink? link,
    Stream<DmEvent>? events,
    DateTime Function()? clock,
    SyncTimerFactory? timer,
    Random? random,
    void Function()? refreshMe,
    Future<void> Function(String roomId)? clearTray,
    String? Function()? openRoom,
  })  : _bus = bus,
        _link = link,
        _events = events,
        _clock = clock ?? DateTime.now,
        _timer = timer ?? Timer.new,
        _random = random ?? Random(),
        _refreshMe = refreshMe ?? (() => SocialMeController.maybe?.refreshQuiet()),
        _clearTray = clearTray ?? RoomTray.cancelRoom,
        _openRoom = openRoom ?? (() => OpenRoomTracker.current);

  static final ChatSyncCoordinator instance = ChatSyncCoordinator();

  static const Duration staleAfter = Duration(seconds: 20);
  static const Duration pushDebounce = Duration(seconds: 1);
  static const Duration restartWait = Duration(seconds: 5);
  static const Set<String> chatPushTypes = {'social_chat_message', 'social_trip_chat_message'};

  final ChatSyncBus? _bus;
  final HubLink? _link;
  final Stream<DmEvent>? _events;
  final DateTime Function() _clock;
  final SyncTimerFactory _timer;
  final Random _random;
  final void Function() _refreshMe;
  final Future<void> Function(String roomId) _clearTray;
  final String? Function() _openRoom;

  StreamSubscription<DmEvent>? _sub;
  StreamSubscription<ChatSyncEvent>? _busSub;
  int _reconnects = 0;
  DateTime? _pausedAt;
  Timer? _pushTimer;
  Timer? _hintTimer;
  final Set<String?> _pushRooms = {};
  int _resumeRun = 0;

  ChatSyncBus get _syncBus => _bus ?? ChatSyncBus.instance;

  HubLink get _hub => _link ?? HubLink.instance;

  /// Idempotent; call once when the signed-in shell is up.
  void start() {
    _sub ??= (_events ?? DmHubBridge.instance.events).listen(_onDm);
    _busSub ??= _syncBus.stream.listen((e) {
      if (e.reason == ChatSyncReason.reconnect) _reconnects++;
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _busSub?.cancel();
    _busSub = null;
    _pushTimer?.cancel();
    _pushTimer = null;
    _hintTimer?.cancel();
    _hintTimer = null;
    _pushRooms.clear();
    _pausedAt = null;
    _resumeRun++;
  }

  void onPaused() => _pausedAt = _clock();

  /// App resumed: socket first (restart at once when it may be dead), then every room refetches, then the tray is cleaned.
  Future<void> onResumed() async {
    final run = ++_resumeRun;
    final since = _pausedAt;
    _pausedAt = null;
    final reconnectsBefore = _reconnects;
    final away = since == null ? Duration.zero : _clock().difference(since);
    try {
      final stale = away > staleAfter || !_hub.isConnected;
      final sending = RoomSendQueues.installed && RoomSendQueues.instance.hasInflight;
      if (stale || (!sending && !await _hub.probeAlive())) {
        await _hub.restartNow().timeout(restartWait);
      }
    } catch (_) {}
    if (run != _resumeRun) return;
    // The restart above already fired `reconnect` (same listeners, same work): a second `resume` would refetch twice.
    if (_reconnects == reconnectsBefore) _syncBus.fire(ChatSyncReason.resume);
    _refreshMe();
    final open = _openRoom();
    if (open != null) unawaited(_clearTray(open));
  }

  /// A foreground chat push proves the server has data for this user: re-check even when the room is open or the hub is up.
  void onChatPush(String? roomId) {
    _pushRooms.add(roomId);
    _pushTimer ??= _timer(pushDebounce, _flushPush);
  }

  void _flushPush() {
    _pushTimer = null;
    final rooms = [..._pushRooms];
    _pushRooms.clear();
    for (final id in rooms) {
      _syncBus.fire(ChatSyncReason.push, roomId: id);
    }
    _refreshMe();
  }

  void _onDm(DmEvent e) {
    if (e is DmSelfReadEvent) {
      if (e.roomId.isNotEmpty) unawaited(_clearTray(e.roomId));
    } else if (e is DmResyncEvent) {
      _hint(e.retryAfterMs ?? 0);
    }
  }

  // The server asks everyone to re-check: spread the phones over the hinted window.
  void _hint(int windowMs) {
    if (_hintTimer != null) return;
    final delay = windowMs > 0 ? Duration(milliseconds: _random.nextInt(windowMs + 1)) : Duration.zero;
    _hintTimer = _timer(delay, () {
      _hintTimer = null;
      _syncBus.fire(ChatSyncReason.resyncHint);
    });
  }
}
