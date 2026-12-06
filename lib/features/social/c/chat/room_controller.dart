import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../../../controllers/auth_controller.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../../outings/data/outing_errors.dart';
import '../../../outings/data/outing_repository.dart';
import '../../../outings/models/outing_models.dart';
import 'chat_mute.dart';
import 'data/social_chat_api.dart';
import 'dm_hub_bridge.dart';
import 'models/chat_models.dart';
import 'open_room_tracker.dart';
import 'rooms_controller.dart';
import 'sync/chat_sync_bus.dart';
import 'sync/chat_telemetry.dart';
import 'sync/gap_filler.dart';
import 'sync/outbox_store.dart';
import 'sync/room_send_queue.dart';
import 'sync/room_send_queues.dart';
import 'sync/room_cache_store.dart';
import 'sync/seq_window.dart';
import 'sync/server_clock.dart';

enum RoomView { loading, ready, failed, offline, gone }

/// Why a plan or event chat takes no messages (frames C4b, X5, L5): ended, locked (owner / member) or hidden.
enum ReadOnlyCause { none, ended, lockedOwner, lockedMember, hidden }

class RoomController extends GetxController {
  RoomController({
    this.roomId,
    this.userId,
    this.tripId,
    SocialChatApi api = const SocialChatApi(),
    DmTransport? transport,
    String? Function()? myId,
    DateTime Function()? now,
    String Function()? newId,
    bool Function()? foreground,
    OutingRepository? outings,
    ServerClock? serverClock,
    RoomCacheStore? cache,
    ChatSyncBus? bus,
    ChatTelemetry? telemetry,
    RoomSendQueues? queues,
    Timer Function(Duration, void Function())? schedule,
    Duration headCheckEvery = const Duration(seconds: 25),
    Duration saveDebounce = const Duration(seconds: 2),
  })  : _api = api,
        _outings = outings ?? OutingRepository.instance,
        _transport = transport ?? DmHubBridge.instance,
        _myId = myId ?? _authId,
        _deviceNow = now ?? _utcNow,
        _newId = newId ?? _uuid,
        _foreground = foreground ?? _appResumed,
        _serverClock = serverClock ?? ServerClock.instance,
        _cache = cache ?? RoomCacheStore.instance,
        _bus = bus ?? ChatSyncBus.instance,
        _telemetry = telemetry,
        _queuesArg = queues,
        _schedule = schedule,
        _headCheckEvery = headCheckEvery,
        _saveDebounce = saveDebounce;

  static const int maxLength = 500;
  static const int counterFrom = 100;
  static const int counterWarn = 20;
  static const int pageSize = 50;
  static const int pageMax = 100;

  final String? roomId;
  final String? userId;
  final String? tripId;
  final SocialChatApi _api;
  final DmTransport _transport;
  final String? Function() _myId;
  final DateTime Function() _deviceNow;
  final ServerClock _serverClock;
  final RoomCacheStore _cache;
  final ChatSyncBus _bus;
  final ChatTelemetry? _telemetry;
  final RoomSendQueues? _queuesArg;
  RoomSendQueues? _ownQueues;
  final Set<String> _boundRooms = {};
  final Set<String> _guidelinesRetried = {};
  final Set<Future<void>> _refusalWork = {};
  String? _adopted;
  bool _asking = false;
  final Timer Function(Duration, void Function())? _schedule;
  final Duration _headCheckEvery;
  final Duration _saveDebounce;
  final String Function() _newId;
  final bool Function() _foreground;
  final OutingRepository _outings;

  final room = Rxn<ChatRoomModel>();
  final readOnlyCause = ReadOnlyCause.none.obs;
  final muteBusy = false.obs;
  final preflight = Rxn<ChatPreflight>();
  final messages = <ChatMessageModel>[].obs;
  final view = RoomView.loading.obs;
  final peerLastReadSeq = 0.obs;
  final refusal = Rxn<BuddyRefused<Object?>>();
  final cannotMessageNow = false.obs;
  final plusLocked = false.obs;
  Future<bool> Function(bool group)? guidelinesPrompt;
  Completer<bool>? _guidelinesAsk;
  final bounced = Rxn<String>();
  final repliedFree = false.obs;
  final hasOlder = false.obs;
  final loadingOlder = false.obs;
  final syncStalled = false.obs;
  /// The room could not be reached, the screen shows the cached thread read-only until the network is back.
  final offlineCached = false.obs;
  SeqWindow _window = SeqWindow();
  late final GapFiller _filler;
  int _readSent = 0;
  int _gen = 0;
  bool _loaded = false;
  bool _cacheTried = false;
  Timer? _headTimer;
  Timer? _saveTimer;
  DateTime? _lastActivity;
  bool _cacheDropped = false;
  Future<void> _cacheDone = Future<void>.value();
  final math.Random _jitter = math.Random();
  StreamSubscription<ChatSyncEvent>? _busSub;

  /// The contiguous watermark: every seq up to here is shown (or invisible to this person).
  int get lastSeq => _window.contiguousSeq;

  DateTime _now() => _deviceNow().add(_serverClock.offset);
  Timer? _expiry;
  Timer? _dayReset;
  StreamSubscription<DmEvent>? _sub;
  AppLifecycleListener? _lifecycle;
  Worker? _plusWorker;
  Worker? _topWorker;
  Worker? _roomWorker;
  Worker? _freeWorker;
  bool _causeAsked = false;
  BuddyResult<Object?>? loadError;

  static String? _authId() => Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;

  static DateTime _utcNow() => DateTime.now().toUtc();

  static String _uuid() => const Uuid().v4();

  static bool _appResumed() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  String? get currentRoomId => room.value?.roomId;

  bool get isTrip => room.value?.isTrip ?? tripId != null;

  String get lock => room.value?.lock ?? preflight.value?.lock ?? RoomLock.none;

  bool get canMessage => room.value != null || (preflight.value?.canMessage ?? false);

  /// A Free sender after his one message in this room (direct or trip group): the Plus bar replaces the composer.
  bool get plusLockShown => plusLocked.value || lock == RoomLock.plus;

  FreeDirectText? get freeText => isTrip ? null : room.value?.freeText ?? preflight.value?.freeText;

  /// The starter of a Direct request waits on the other person's reply: only that reply (or Plus) unlocks it, never midnight.
  bool get waitsOnRequest {
    final r = room.value;
    if (r == null || r.isTrip || !r.iStarted) return false;
    return math.max(r.lastSeq, lastSeq) >= 1 && (r.status == RoomStatus.request || r.status == RoomStatus.declined);
  }

  /// NC3: today's free Direct text is really used; it comes back at [FreeDirectText.resetsAt].
  bool get dayTextUsed {
    final f = freeText;
    return f != null && f.spent && !waitsOnRequest && _now().isBefore(f.resetsAt);
  }

  void _scheduleDayReset() {
    _dayReset?.cancel();
    _dayReset = null;
    final f = freeText;
    if (f == null || !f.spent || waitsOnRequest) return;
    final wait = f.resetsAt.difference(_now());
    if (wait <= Duration.zero) return;
    _dayReset = Timer(wait, () {
      _dayReset = null;
      if (!isClosed) unawaited(refreshLock());
    });
  }

  /// A trip member while the owner set "Only me": the owner-only notice replaces the composer.
  bool get ownerOnlyShown {
    final t = room.value?.trip;
    return isTrip && lock != RoomLock.left && !readOnlyShown && t != null && !t.isOwner && (t.onlyOwnerSends || lock == RoomLock.ownerOnly);
  }

  /// The outing takes no messages (locked, hidden, or ended more than 48 h ago); members still read.
  bool get readOnlyShown => isTrip && (lock == RoomLock.readOnly || (room.value?.trip?.readOnly ?? false));

  OutingKind get outingKind => room.value?.trip?.outingKind ?? OutingKind.plan;

  bool get muted => room.value?.muted ?? false;

  bool get canSend {
    if (ownerOnlyShown || readOnlyShown) return false;
    if (view.value != RoomView.ready || !canMessage || cannotMessageNow.value || plusLockShown) return false;
    final r = room.value;
    if (r != null) return r.canSend && r.lock == RoomLock.none && r.status != RoomStatus.declined;
    return lock == RoomLock.none;
  }

  bool get needsGuidelines => SocialMeController.maybe?.guidelinesMissing ?? false;

  /// Shows the community guidelines once. Resolves true when the server holds the acceptance,
  /// false when there is no screen to ask on or the person closed the sheet.
  Future<bool> askGuidelines() {
    final running = _guidelinesAsk;
    if (running != null) return running.future;
    final prompt = guidelinesPrompt;
    if (prompt == null) return Future.value(false);
    final done = Completer<bool>();
    _guidelinesAsk = done;
    prompt(isTrip).then((ok) => ok, onError: (_) => false).then((ok) {
      _guidelinesAsk = null;
      done.complete(ok);
    });
    return done.future;
  }

  /// First entry to a trip chat: ask once, then open the room if the server had refused the entry.
  Future<void> ensureGuidelinesOnEntry() async {
    if (!needsGuidelines) return;
    final ok = await askGuidelines();
    if (ok && view.value == RoomView.failed) unawaited(open());
  }

  static bool _isGuidelines(BuddyResult<Object?> r) => r is BuddyRefused<Object?> && r.type == SocialErrorTypes.guidelinesNotAccepted;

  bool isMine(ChatMessageModel m) => m.senderId != null && m.senderId == _myId();

  @override
  void onInit() {
    super.onInit();
    _filler = GapFiller(
      fetch: (after) => _api.messages(currentRoomId ?? '', afterSeq: after, limit: pageMax),
      contiguous: () => _window.contiguousSeq,
      hasHole: () => _window.hasHole,
      apply: _applyFillPage,
      isActive: () => !isClosed && currentRoomId != null,
      foreground: _foreground,
      onStalled: (v) => syncStalled.value = v,
      schedule: _schedule,
      telemetry: _telemetry,
    );
    _sub = _transport.events.listen(onEvent);
    _busSub = _bus.stream.listen(_onSyncSignal);
    _armHeadTimer();
    _lifecycle = AppLifecycleListener(onResume: _onResume, onPause: _flushCache);
    _topWorker = ever<String?>(OpenRoomTracker.top, (id) {
      if (id != null && id == currentRoomId) markRead(force: true);
    });
    _roomWorker = ever<ChatRoomModel?>(room, _onRoomValue);
    _freeWorker = everAll([room, preflight], (_) => _scheduleDayReset());
    final me = SocialMeController.maybe;
    if (me != null) {
      var wasPlus = me.me.value?.plus.isPlus ?? false;
      _plusWorker = ever<SocialMe?>(me.me, (v) {
        final plus = v?.plus.isPlus ?? false;
        if (plus && !wasPlus) unawaited(refreshLock());
        wasPlus = plus;
      });
    }
    open();
  }

  /// Polls the head only when the room has been silent for a full interval; a live socket keeps it quiet. Jittered.
  void _armHeadTimer() {
    final wait = _headCheckEvery * (0.8 + _jitter.nextDouble() * 0.4);
    _headTimer = Timer(wait, () {
      final seen = _lastActivity;
      final quiet = seen == null || _deviceNow().difference(seen) >= _headCheckEvery;
      if (quiet && _loaded && _foreground() && currentRoomId != null) unawaited(fillGap());
      if (!isClosed) _armHeadTimer();
    });
  }

  void _touch() => _lastActivity = _deviceNow();

  @override
  void onClose() {
    _flushCache();
    _gen++;
    _sub?.cancel();
    _busSub?.cancel();
    _headTimer?.cancel();
    _filler.dispose();
    _expiry?.cancel();
    _dayReset?.cancel();
    _freeWorker?.dispose();
    _lifecycle?.dispose();
    _plusWorker?.dispose();
    _topWorker?.dispose();
    _roomWorker?.dispose();
    guidelinesPrompt = null;
    _unbindQueues();
    super.onClose();
  }

  void _onRoomValue(ChatRoomModel? r) {
    if (r == null) return;
    if (r.isTrip) ChatMute.remember(r.roomId, r.muted);
    if (r.lock == RoomLock.left) _dropCache(r.roomId);
    unawaited(_adoptPending(r.roomId));
    if (readOnlyShown) {
      unawaited(loadReadOnlyCause());
    } else {
      readOnlyCause.value = ReadOnlyCause.none;
      _causeAsked = false;
    }
  }

  /// One page read (cached, ETag) tells which read-only bar to show; only when the room says read-only.
  Future<void> loadReadOnlyCause() async {
    final id = room.value?.trip?.tripId ?? tripId;
    if (id == null || _causeAsked) return;
    _causeAsked = true;
    final r = await _outings.page(id);
    switch (r) {
      case OutingOk<OutingPage>(:final value):
        readOnlyCause.value = causeOf(value);
      case OutingErr<OutingPage>(:final failure):
        final hidden = failure is OutingNotFound;
        readOnlyCause.value = hidden ? ReadOnlyCause.hidden : ReadOnlyCause.none;
        _causeAsked = hidden;
    }
  }

  static ReadOnlyCause causeOf(OutingPage p) {
    final o = p.card;
    if (o.isCompleted) return ReadOnlyCause.ended;
    if (p.member?.hidden ?? false) return ReadOnlyCause.hidden;
    if (o.isOwner) return ReadOnlyCause.lockedOwner;
    return ReadOnlyCause.lockedMember;
  }

  /// C1 / C5b: mute or unmute this plan chat (pushes only; unread and badges go on). Null = done.
  Future<OutingFailure?> setMuted(bool value) async {
    final r = room.value;
    if (r == null || muteBusy.value) return null;
    muteBusy.value = true;
    room.value = r.copyWith(muted: value);
    final f = await ChatMute.set(r.roomId, value, repo: _outings);
    muteBusy.value = false;
    final now = room.value;
    if (f != null && now != null) room.value = now.copyWith(muted: !value);
    return f;
  }

  Future<void> open({bool quiet = false}) async {
    final gen = ++_gen;
    if (!quiet) view.value = RoomView.loading;
    cannotMessageNow.value = false;
    _loaded = false;
    final id = roomId;
    if (id != null) _cacheDone = _restoreCache(id, gen);
    final trip = tripId;
    final user = userId;
    if (id != null) {
      final r = await _roomOrGuidelines(() => _api.room(id), gen);
      if (r == null) return;
      if (r is BuddyOffline) await _cacheDone;
      _onRoom(r, gen);
    } else if (trip != null) {
      final r = await _roomOrGuidelines(() => _api.tripRoom(trip), gen);
      if (r == null) return;
      _onRoom(r, gen);
    } else if (user != null) {
      final r = await _api.withUser(user);
      if (gen != _gen) return;
      switch (r) {
        case BuddyOk(:final value):
          preflight.value = value;
          final existing = value.room;
          if (existing == null) {
            view.value = RoomView.ready;
          } else {
            room.value = existing;
            await loadMessages();
          }
        default:
          _fail(r);
      }
      return;
    } else {
      view.value = RoomView.gone;
      return;
    }
    if (gen == _gen && room.value != null) await loadMessages();
  }

  /// A group entry the server refuses until the guidelines are accepted: ask once, then fetch again.
  /// Returns null when this open was replaced meanwhile.
  Future<BuddyResult<ChatRoomModel>?> _roomOrGuidelines(Future<BuddyResult<ChatRoomModel>> Function() fetch, int gen) async {
    var r = await fetch();
    if (gen != _gen) return null;
    if (_isGuidelines(r)) {
      SocialMeController.maybe?.applyGuidelinesAccepted(false);
      if (await askGuidelines()) {
        if (gen != _gen) return null;
        r = await fetch();
        if (gen != _gen) return null;
      }
    }
    return r;
  }

  void _onRoom(BuddyResult<ChatRoomModel> r, int gen) {
    if (gen != _gen) return;
    if (r case BuddyOk(:final value)) {
      offlineCached.value = false;
      room.value = value;
    } else {
      _fail(r);
    }
  }

  void _fail(BuddyResult<Object?> r) {
    loadError = r;
    if (r is BuddyOffline && messages.any((m) => !m.isLocal)) {
      offlineCached.value = true;
      view.value = RoomView.ready;
      return;
    }
    final gone = r is BuddyRefused && r.statusCode == 404;
    if (gone) _dropCache(currentRoomId ?? roomId);
    view.value = switch (r) {
      BuddyOffline() => RoomView.offline,
      _ when gone => RoomView.gone,
      _ => RoomView.failed,
    };
  }

  Future<void> loadMessages() async {
    final id = currentRoomId;
    if (id == null) return;
    final gen = _gen;
    _cacheDone = _restoreCache(id, gen);
    final r = await _api.messages(id);
    if (gen != _gen) return;
    switch (r) {
      case BuddyOk(:final value):
        _learnClock(value.serverNow);
        offlineCached.value = false;
        final server = value.items.where((m) => m.seq > 0).toList()..sort((a, b) => a.seq.compareTo(b.seq));
        hasOlder.value = server.length >= pageSize;
        if (server.length >= pageSize && _window.contiguousSeq > 0 && server.first.seq > _window.contiguousSeq + 1) _resetThread();
        final top = server.isEmpty ? 0 : server.last.seq;
        _release(_window.applyPage(server, upTo: math.max(value.lastSeq, top)));
        _loaded = true;
        _saveCache();
        _bumpPeerRead(value.peerLastReadSeq ?? room.value?.peerLastReadSeq ?? 0);
        view.value = RoomView.ready;
        _scheduleExpiry();
        markRead();
        unawaited(fillGap());
      default:
        if (!_loaded) _fail(r);
    }
  }

  void _resetThread() {
    messages.removeWhere((m) => !m.isLocal);
    _window = SeqWindow();
  }

  Future<void> _restoreCache(String id, int gen) async {
    if (_cacheTried) return;
    _cacheTried = true;
    try {
      final s = await _cache.load(id);
      if (s == null || gen != _gen || _loaded || _window.contiguousSeq > 0 || _window.hasHole || messages.any((m) => !m.isLocal)) return;
      final now = _now();
      final list = [for (final j in s.messages) ChatMessageModel.fromJson(j)]
          .where((m) => m.seq > 0 && !(m.expiresAt?.isBefore(now) ?? false))
          .toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
      if (list.isEmpty) return;
      final top = list.last.seq;
      _window = SeqWindow(contiguous: math.max(s.lastSeq, top));
      messages.insertAll(0, list);
      _scheduleExpiry();
    } catch (_) {}
  }

  void _saveCache() {
    if (_cacheDropped) return;
    if (_saveDebounce <= Duration.zero) return _flushCache();
    _saveTimer ??= Timer(_saveDebounce, _flushCache);
  }

  void _flushCache() {
    final pending = _saveTimer != null;
    _saveTimer?.cancel();
    _saveTimer = null;
    final id = currentRoomId;
    if (_cacheDropped || id == null || !_loaded || (!pending && _saveDebounce > Duration.zero)) return;
    final tail = messages.where((m) => !m.isLocal).toList();
    final keep = tail.length > RoomCacheStore.maxMessages ? tail.sublist(tail.length - RoomCacheStore.maxMessages) : tail;
    final seq = lastSeq;
    unawaited(() async {
      try {
        await _cache.save(id, [for (final m in keep) _cacheJson(m)], seq);
      } catch (_) {}
    }());
  }

  /// The room is deleted, left or gone: its cached thread must not come back.
  void _dropCache(String? id) {
    _cacheDropped = true;
    _saveTimer?.cancel();
    _saveTimer = null;
    if (id == null) return;
    unawaited(() async {
      try {
        await _cache.remove(id);
      } catch (_) {}
    }());
  }

  static Map<String, dynamic> _cacheJson(ChatMessageModel m) => {
        'seq': m.seq,
        'senderId': m.senderId,
        'senderName': m.senderName,
        'text': m.text,
        'masked': m.masked,
        'system': m.system,
        'createdAt': m.createdAt?.toUtc().toIso8601String(),
        'expiresAt': m.expiresAt?.toUtc().toIso8601String(),
        'clientMessageId': m.clientMessageId,
      };

  /// Puts newly contiguous messages on screen: a matching own bubble is replaced, never doubled.
  void _release(List<ChatMessageModel> list) {
    if (list.isEmpty) return;
    final pendingCids = {for (final x in messages) if (x.isLocal && x.clientMessageId != null) x.clientMessageId};
    for (final m in list) {
      final cid = m.clientMessageId;
      if (cid != null && pendingCids.remove(cid)) messages.removeWhere((x) => x.isLocal && x.clientMessageId == cid);
      _insertSorted(m);
    }
    _scheduleExpiry();
    markRead();
    _saveCache();
  }

  void _bumpPeerRead(int seq) {
    if (seq > peerLastReadSeq.value) peerLastReadSeq.value = seq;
  }

  Future<bool> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || text.length > maxLength || !canSend) return false;
    if (needsGuidelines && guidelinesPrompt != null) {
      if (_asking) return false;
      _asking = true;
      final ok = await askGuidelines();
      _asking = false;
      if (!ok) return false;
    }
    if (!canSend) return false;
    final cid = _newId();
    messages.add(ChatMessageModel(seq: 0, senderId: _myId(), text: text, createdAt: _now(), clientMessageId: cid, sending: true));
    await _deliver(cid, text);
    return true;
  }

  Future<void> retry(String clientMessageId) async {
    final i = messages.indexWhere((m) => m.clientMessageId == clientMessageId && m.isLocal);
    if (i < 0) return;
    final m = messages[i];
    if (m.sending) return;
    messages[i] = m.copyWith(sending: true, failed: false);
    await _deliver(clientMessageId, m.text);
  }

  Future<void> _deliver(String cid, String text, {bool retried = false}) async {
    final current = room.value;
    if (current == null) {
      final user = userId;
      if (user == null) return;
      final r = await _api.start(toUserId: user, clientMessageId: cid, text: text);
      if (isClosed) return;
      switch (r) {
        case BuddyOk(:final value):
          room.value = value.room;
          _loaded = true;
          _confirm(value.message);
        case BuddyRefused():
          if (await _askAgain(r, retried) && !isClosed) {
            await _deliver(cid, text, retried: true);
            return;
          }
          _refused(cid, text, r);
        default:
          _markFailed(cid);
      }
      return;
    }
    final q = _queueFor(current.roomId);
    if (q.has(cid)) {
      if (q.retryNow(cid)) _moveToEnd(cid);
    } else {
      await q.enqueue(cid, text);
    }
    await q.whenAttempted(cid);
    while (_refusalWork.isNotEmpty) {
      await Future.wait(_refusalWork.toList());
    }
  }

  RoomSendQueue _queueFor(String id) {
    final qs = _queuesArg ??
        (RoomSendQueues.installed
            ? RoomSendQueues.instance
            : _ownQueues ??= RoomSendQueues(
                outbox: OutboxStore.instance,
                factory: (r) => RoomSendQueue(roomId: r, transport: _transport, api: _api, outbox: OutboxStore.instance, bus: _bus, telemetry: _telemetry),
              ));
    final q = qs.of(id);
    q.onAcked = _onQueueAcked;
    q.onFailed = _onQueueFailed;
    q.onRefused = _onQueueRefused;
    _boundRooms.add(id);
    return q;
  }

  void _unbindQueues() {
    final qs = _queuesArg ?? (RoomSendQueues.installed ? RoomSendQueues.instance : _ownQueues);
    if (qs != null) {
      for (final id in _boundRooms) {
        if (!qs.has(id)) continue;
        final q = qs.of(id);
        if (q.onAcked == _onQueueAcked) q.onAcked = null;
        if (q.onFailed == _onQueueFailed) q.onFailed = null;
        if (q.onRefused == _onQueueRefused) q.onRefused = null;
      }
    }
    _ownQueues?.dispose();
  }

  /// Rows left in the outbox by an earlier run or another screen come back as bubbles, then the queue sends them.
  Future<void> _adoptPending(String id) async {
    if (_adopted == id) return;
    _adopted = id;
    final q = _queueFor(id);
    await q.resume();
    if (isClosed) return;
    for (final e in q.pendingFor(id)) {
      if (messages.any((m) => m.clientMessageId == e.cid)) continue;
      final failed = e.state == OutboxState.failed;
      messages.add(ChatMessageModel(seq: 0, senderId: _myId(), text: e.text, createdAt: e.createdAt, clientMessageId: e.cid, sending: !failed, failed: failed));
    }
  }

  void _onQueueAcked(String cid, ChatMessageModel m) {
    if (isClosed) return;
    final before = room.value;
    if (before == null) {
      _confirm(m);
    } else {
      _sent(before, m);
    }
  }

  void _onQueueFailed(String cid, SendFailReason reason) {
    if (!isClosed) _markFailed(cid);
  }

  void _onQueueRefused(String cid, BuddyRefused<Object?> r) {
    if (isClosed) return;
    late final Future<void> f;
    f = _queueRefused(cid, r).whenComplete(() => _refusalWork.remove(f));
    _refusalWork.add(f);
  }

  Future<void> _queueRefused(String cid, BuddyRefused<Object?> r) async {
    final id = currentRoomId;
    if (id == null) return;
    final q = _queueFor(id);
    final text = q.pending.where((e) => e.cid == cid).map((e) => e.text).firstOrNull ?? messages.where((m) => m.clientMessageId == cid).map((m) => m.text).firstOrNull ?? '';
    if (await _askAgain(r, !_guidelinesRetried.add(cid))) {
      if (!isClosed) {
        if (q.retryNow(cid)) _moveToEnd(cid);
        await q.whenAttempted(cid);
      }
      return;
    }
    if (isClosed) return;
    if (_refused(cid, text, r)) await q.discard(cid);
  }

  /// The server refused because the guidelines are not accepted yet: show the sheet and, once accepted,
  /// send the same message again (once). Declined: the caller bounces the text back to the composer.
  Future<bool> _askAgain(BuddyRefused<Object?> r, bool retried) async {
    if (retried || !_isGuidelines(r)) return false;
    SocialMeController.maybe?.applyGuidelinesAccepted(false);
    return askGuidelines();
  }

  void _sent(ChatRoomModel before, ChatMessageModel m) {
    _confirm(m);
    if (before.isIncomingRequest) {
      room.value = room.value?.copyWith(status: RoomStatus.active, lock: RoomLock.none, canSend: true);
      repliedFree.value = true;
    }
    if (!(SocialMeController.maybe?.me.value?.plus.isPlus ?? false) || before.isRequest && before.iStarted) unawaited(_refreshRoom());
  }

  Future<void> _refreshRoom() async {
    final id = currentRoomId;
    if (id == null) return;
    final gen = _gen;
    final r = await _api.room(id);
    if (gen != _gen) return;
    if (r case BuddyOk(:final value)) room.value = value;
  }

  Future<BuddyResult<ChatRoomModel>> setSendMode(bool onlyOwner) async {
    final id = currentRoomId;
    if (id == null) return const BuddyFailed<ChatRoomModel>(message: '');
    final gen = _gen;
    final r = await _api.setSendMode(id, onlyOwnerSends: onlyOwner);
    if (gen == _gen && r is BuddyOk<ChatRoomModel>) room.value = r.value;
    return r;
  }

  Future<void> refreshLock() async {
    plusLocked.value = false;
    return _reloadLock();
  }

  Future<void> _reloadLock() async {
    if (currentRoomId != null) return _refreshRoom();
    final user = userId;
    if (user == null) return;
    final gen = _gen;
    final r = await _api.withUser(user);
    if (gen != _gen) return;
    if (r case BuddyOk(:final value)) {
      preflight.value = value;
      final existing = value.room;
      if (existing != null && room.value == null) {
        room.value = existing;
        await loadMessages();
      }
    }
  }

  void _confirm(ChatMessageModel m) {
    if (m.seq <= 0) return;
    if (_window.covers(m.seq)) {
      final cid = m.clientMessageId;
      if (cid != null) messages.removeWhere((x) => x.isLocal && x.clientMessageId == cid);
    } else {
      _release(_window.apply(m));
      if (_window.hasHole && _loaded) unawaited(fillGap());
    }
    if (m.seq <= lastSeq && m.seq > _readSent) _readSent = m.seq;
    _scheduleExpiry();
  }

  void _insertSorted(ChatMessageModel m) {
    var at = messages.length;
    for (var i = 0; i < messages.length; i++) {
      final x = messages[i];
      if (x.isLocal || x.seq > m.seq) {
        at = i;
        break;
      }
    }
    messages.insert(at, m);
  }

  /// True when the message was bounced back to the composer (no bubble left).
  bool _refused(String cid, String text, BuddyRefused<Object?> r) {
    final type = r.type;
    final bounce = type == SocialErrorTypes.awaitingReply ||
        type == SocialErrorTypes.newChatLimit ||
        type == SocialErrorTypes.cannotMessage ||
        type == SocialErrorTypes.guidelinesNotAccepted ||
        type == SocialErrorTypes.textTooLong ||
        type == SocialErrorTypes.roomNotFound ||
        type == SocialErrorTypes.personNotFound ||
        type == SocialErrorTypes.plusRequired ||
        type == SocialErrorTypes.onlyOwnerSends ||
        _readOnlyTypes.contains(type);
    if (!bounce) {
      _markFailed(cid);
      refusal.value = r;
      return false;
    }
    messages.removeWhere((m) => m.isLocal && m.clientMessageId == cid);
    bounced.value = text;
    final current = room.value;
    if (type == SocialErrorTypes.awaitingReply) {
      room.value = current?.copyWith(lock: RoomLock.awaitingReply, canSend: false);
    } else if (type == SocialErrorTypes.newChatLimit) {
      final p = preflight.value;
      if (p != null) preflight.value = ChatPreflight(room: p.room, peer: p.peer, canMessage: p.canMessage, lock: RoomLock.limit, newChats: p.newChats, isFree: p.isFree, freeText: p.freeText);
    } else if (type == SocialErrorTypes.cannotMessage) {
      cannotMessageNow.value = true;
      final p = preflight.value;
      if (p != null) preflight.value = ChatPreflight(room: p.room, peer: p.peer, canMessage: false, lock: p.lock, newChats: p.newChats, isFree: p.isFree, freeText: p.freeText);
    } else if (type == SocialErrorTypes.plusRequired) {
      plusLocked.value = true;
      SocialMeController.maybe?.refreshQuiet();
      if (!isTrip) unawaited(_reloadLock());
    } else if (type == SocialErrorTypes.onlyOwnerSends) {
      final t = current?.trip;
      room.value = current?.copyWith(lock: RoomLock.ownerOnly, canSend: false, trip: t?.copyWith(onlyOwnerSends: true));
      unawaited(_refreshRoom());
    } else if (_readOnlyTypes.contains(type)) {
      room.value = current?.copyWith(lock: RoomLock.readOnly, canSend: false);
    } else if (type == SocialErrorTypes.roomNotFound || type == SocialErrorTypes.personNotFound) {
      view.value = RoomView.gone;
    }
    refusal.value = r;
    return true;
  }

  static const Set<String> _readOnlyTypes = {OutingErrorTypes.outingReadOnly, OutingErrorTypes.outingHidden, OutingErrorTypes.tripCompleted};

  void _moveToEnd(String cid) {
    final i = messages.indexWhere((m) => m.isLocal && m.clientMessageId == cid);
    if (i < 0 || i == messages.length - 1) return;
    messages.add(messages.removeAt(i));
  }

  void _markFailed(String cid) {
    final i = messages.indexWhere((m) => m.isLocal && m.clientMessageId == cid);
    if (i >= 0) messages[i] = messages[i].copyWith(sending: false, failed: true);
  }

  void onEvent(DmEvent e) {
    final id = currentRoomId;
    switch (e) {
      case final DmMessageEvent m when m.roomId == id:
        _touch();
        unawaited(applyIncoming(m.message, roomStatus: m.roomStatus));
      case final DmReadEvent r when r.roomId == id && r.userId != _myId():
        _touch();
        _bumpPeerRead(r.seq);
      case final DmSelfReadEvent r when r.roomId == id:
        if (r.seq > _readSent) _readSent = r.seq;
      case final DmRoomChangedEvent c when c.roomId == id:
        _touch();
        final lock = c.lock;
        final current = room.value;
        room.value = current?.copyWith(status: c.status, lock: lock, canSend: lock == null ? null : lock == RoomLock.none, lockReason: c.lockReason);
        if (lock != RoomLock.none) unawaited(_refreshRoom());
      case final DmRoomRefreshEvent r when r.roomId == id:
        unawaited(_refreshRoom());
        if (_loaded) unawaited(fillGap(freshStart: true));
      case final DmRoomSettingsEvent s when s.roomId == id:
        final current = room.value;
        final t = current?.trip;
        if (current != null && t != null) room.value = current.copyWith(trip: t.copyWith(onlyOwnerSends: s.onlyOwnerSends, ownerName: s.ownerName.isEmpty ? null : s.ownerName));
        unawaited(_refreshRoom());
      case DmResyncEvent():
        if (id != null && _loaded) unawaited(fillGap(freshStart: true));
      case DmReconnectedEvent():
        _syncOpenRoom();
        if (id != null && isTrip) unawaited(_refreshRoom());
      default:
        break;
    }
  }

  void _learnClock(DateTime? serverNow) {
    if (serverNow == null) return;
    _serverClock.update(serverNow);
    _scheduleDayReset();
  }

  void _onResume() => _syncOpenRoom();

  void _onSyncSignal(ChatSyncEvent e) {
    final id = currentRoomId;
    if (id == null && offlineCached.value && (e.reason == ChatSyncReason.resume || e.reason == ChatSyncReason.reconnect || e.reason == ChatSyncReason.connectivity)) {
      unawaited(open(quiet: true));
      return;
    }
    if (id == null || (e.roomId != null && e.roomId != id)) return;
    switch (e.reason) {
      case ChatSyncReason.resume || ChatSyncReason.reconnect:
        _syncOpenRoom();
      case ChatSyncReason.timer:
        if (_loaded) unawaited(fillGap());
      case ChatSyncReason.push || ChatSyncReason.resyncHint || ChatSyncReason.connectivity || ChatSyncReason.manual:
        if (_loaded) unawaited(fillGap(freshStart: true));
    }
  }

  /// Resume or socket back: read what I missed and re-send my read mark, at once, no jitter.
  void _syncOpenRoom() {
    if (offlineCached.value) {
      unawaited(open(quiet: true));
      return;
    }
    markRead(force: true);
    if (currentRoomId != null && _loaded) unawaited(fillGap(freshStart: true));
  }

  Future<void> applyIncoming(ChatMessageModel m, {String? roomStatus}) async {
    final cid = m.clientMessageId;
    if (cid != null && messages.any((x) => x.isLocal && x.clientMessageId == cid)) {
      _confirm(m);
      return;
    }
    if (roomStatus != null && room.value?.status != roomStatus) room.value = room.value?.copyWith(status: roomStatus);
    if (m.seq <= 0 || _window.covers(m.seq)) return;
    final out = _window.apply(m);
    _release(out);
    if (!_loaded) return;
    // A member who left no longer holds back the group ticks: re-read the head.
    if (_window.hasHole || (out.isNotEmpty && isTrip && m.system == ChatMessageModel.left)) await fillGap();
  }

  /// Reads everything after the watermark, page by page, until the head; retried on a backoff when it fails.
  Future<void> fillGap({bool freshStart = false}) async {
    if (currentRoomId == null) return;
    final gen = _gen;
    await _filler.fill(freshStart: freshStart);
    if (gen != _gen) return;
    _scheduleExpiry();
    markRead();
  }

  Future<void> retrySync() => fillGap(freshStart: true);

  bool _applyFillPage(MessagesPage page, int after) {
    _learnClock(page.serverNow);
    _touch();
    var top = after;
    for (final m in page.items) {
      if (m.seq > top) top = m.seq;
    }
    final more = page.items.length >= pageMax && top < page.lastSeq;
    _release(_window.applyPage(page.items, upTo: more ? top : math.max(top, page.lastSeq)));
    _bumpPeerRead(page.peerLastReadSeq ?? 0);
    return !more;
  }

  Future<void> loadOlder() async {
    final id = currentRoomId;
    if (id == null || loadingOlder.value || !hasOlder.value) return;
    int? first;
    for (final m in messages) {
      if (m.seq > 0 && (first == null || m.seq < first)) first = m.seq;
    }
    if (first == null) {
      hasOlder.value = false;
      return;
    }
    final gen = _gen;
    loadingOlder.value = true;
    try {
      final r = await _api.messages(id, beforeSeq: first, limit: pageSize);
      if (gen != _gen) return;
      if (r case BuddyOk(:final value)) {
        final older = value.items.where((m) => m.seq > 0 && !messages.any((x) => x.seq == m.seq)).toList()..sort((a, b) => a.seq.compareTo(b.seq));
        if (older.isNotEmpty) messages.insertAll(0, older);
        hasOlder.value = value.items.length >= pageSize;
        _scheduleExpiry();
      }
    } finally {
      if (gen == _gen) loadingOlder.value = false;
    }
  }

  /// [force] re-sends the current position (open, resume, socket back); the bridge coalesces and acks it.
  void markRead({bool force = false}) {
    final id = currentRoomId;
    final seq = lastSeq;
    if (id == null || seq <= 0 || !_foreground()) return;
    if (!force && seq <= _readSent) return;
    final top = OpenRoomTracker.current;
    if (top != null && top != id) return;
    _readSent = seq;
    _transport.read(id, seq);
    RoomsController.maybe?.applyRead(id, seq);
  }

  void removeExpired() {
    final now = _now();
    messages.removeWhere((m) {
      final at = m.expiresAt;
      return at != null && !m.isLocal && !at.isAfter(now);
    });
    _scheduleExpiry();
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    _expiry = null;
    DateTime? first;
    for (final m in messages) {
      final at = m.expiresAt;
      if (at == null || m.isLocal) continue;
      if (first == null || at.isBefore(first)) first = at;
    }
    if (first == null) return;
    final wait = first.difference(_now());
    _expiry = Timer(wait.isNegative ? Duration.zero : wait, removeExpired);
  }

  Future<BuddyResult<void>> deleteRoom() async {
    final id = currentRoomId;
    if (id == null) return const BuddyFailed<void>(message: '');
    final r = await _api.deleteRoom(id);
    if (r.isOk) {
      _dropCache(id);
      RoomsController.maybe?.removeRoom(id);
    }
    return r;
  }

  int? latestOtherSeq() {
    for (var i = messages.length - 1; i >= 0; i--) {
      final m = messages[i];
      if (!m.isLocal && !m.isSystem && !isMine(m)) return m.seq;
    }
    return null;
  }

  LimitUse get newChats => preflight.value?.newChats ?? LimitUse.none;

  bool get isFreeChat => preflight.value?.isFree ?? false;
}
