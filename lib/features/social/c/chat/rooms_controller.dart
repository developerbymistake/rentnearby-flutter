import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../../controllers/auth_controller.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import 'chat_criteria.dart';
import 'data/social_chat_api.dart';
import 'dm_hub_bridge.dart';
import 'models/chat_models.dart';
import 'open_room_tracker.dart';
import 'sync/chat_list_cache.dart';
import 'sync/chat_sync_bus.dart';

enum RoomsLoad { idle, loading, ready, failed, offline }

// The static parts of a row a local event can change; `all` is a whole-row refetch.
enum RoomField { status, lock, all }

/// Removes the tray notifications of a room once it is read on another device.
abstract class TrayCleaner {
  void cancelRoom(String roomId);
}

class RoomsList {
  RoomsList(this.bucket);

  final String bucket;
  final items = <ChatRoomModel>[].obs;
  final state = RoomsLoad.idle.obs;
  final loadingMore = false.obs;
  final moreFailed = false.obs;
  String? nextCursor;
  int gen = 0;
  bool stale = false;
  DateTime? startedAt;
  bool refreshFailed = false;
  // True while a cache-painted list is being revalidated: a local filter then shows loading, never "nothing".
  final revalidating = false.obs;
  bool fromCache = false;
  int plainLoads = 0;
  // Bumped by every local row change (through RoomsController._setRow/_promote/_dropRow); a load that started before it holds an older snapshot.
  int events = 0;
  // Rooms removed locally, with the events value of the removal: a load that started earlier must not bring them back.
  final removed = <String, int>{};
  // Rooms whose row was changed by an event other than a message (lock, status, refetch), with the events value: the snapshot of an older load must not undo it.
  final touched = <String, int>{};
  // Which static fields of a touched room changed locally, with the events value of that change.
  final touchedFields = <String, Map<RoomField, int>>{};

  void syncRevalidating() => revalidating.value = fromCache && plainLoads > 0;

  bool get hasMore => nextCursor != null;
}

/// Seqs above [base] (the row's top when the server last set it) already counted into one row's unread; bounded.
class _SeqTrack {
  _SeqTrack(this.base);

  @visibleForTesting
  static int cap = 64;

  int base;
  final _seen = <int>{};
  bool _evicted = false;
  bool uncertain = false;

  bool takeEvicted() {
    final e = _evicted;
    _evicted = false;
    return e;
  }

  int get size => _seen.length;

  bool add(int seq) {
    if (!_seen.add(seq)) return false;
    if (_seen.length > cap) {
      final low = _seen.reduce(min);
      _seen.remove(low);
      if (low > base) base = low;
      _evicted = true;
      uncertain = true;
    }
    return true;
  }

  int above(int seq) => _seen.where((x) => x > seq).length;

  void readTo(int seq) {
    _seen.removeWhere((x) => x <= seq);
    if (seq > base) base = seq;
  }
}

class RoomsController extends GetxController {
  RoomsController({
    SocialChatApi api = const SocialChatApi(),
    DmTransport? transport,
    String? Function()? myId,
    ChatSyncBus? bus,
    TrayCleaner? tray,
    ChatListCache? cache,
    this.reloadDebounce = const Duration(milliseconds: 1500),
    this.followUpGap = const Duration(seconds: 5),
    Random? random,
  })  : _api = api,
        _random = random ?? Random(),
        _transport = transport ?? DmHubBridge.instance,
        _myId = myId ?? _authId,
        _bus = bus,
        _tray = tray,
        _cache = cache;

  /// Bumped when a controller registers or closes so a header badge built earlier re-reads it.
  static final registration = 0.obs;

  static TrayCleaner? trayCleaner;

  @visibleForTesting
  static int get trackCap => _SeqTrack.cap;

  @visibleForTesting
  static set trackCap(int v) => _SeqTrack.cap = v;

  final Duration reloadDebounce;
  // Event-driven loads of one bucket start at least this far apart (plus jitter).
  final Duration followUpGap;

  static RoomsController? get maybe => Get.isRegistered<RoomsController>() ? Get.find<RoomsController>() : null;

  static String? _authId() => Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;

  final SocialChatApi _api;
  final DmTransport _transport;
  final String? Function() _myId;
  final ChatSyncBus? _bus;
  final TrayCleaner? _tray;
  final ChatListCache? _cache;
  ChatListCache get _store => _cache ?? ChatListCache.instance;
  final _timers = <String, Timer>{};
  final _cooling = <String, Timer>{};
  final _wanted = <String>{};
  final _refetching = <String, bool>{};
  final Random _random;
  int _epoch = 0;
  bool _closed = false;
  int _unreadGen = 0;
  StreamSubscription<ChatSyncEvent>? _busSub;
  final unread = ChatUnread.zero.obs;
  // A refresh failed while an older list stays on screen.
  final refreshFailed = false.obs;
  final people = RoomsList(RoomBucket.people);
  final trips = RoomsList(RoomBucket.trips);
  final requests = RoomsList(RoomBucket.requests);
  // The server's answer to the Chats chip / search; the plain lists above stay whole for their other readers.
  final foundPeople = RoomsList(RoomBucket.people);
  final foundTrips = RoomsList(RoomBucket.trips);
  ChatCriteria criteria = ChatCriteria.none;
  Set<String> _asked = const {};
  StreamSubscription<DmEvent>? _sub;
  Worker? _meWorker;

  List<RoomsList> get all => [people, trips, requests];

  List<RoomsList> get _found => [foundPeople, foundTrips];

  RoomsList _foundOf(String bucket) => bucket == RoomBucket.trips ? foundTrips : foundPeople;

  bool _searching(String bucket) => !criteria.isNone && _asked.contains(bucket);

  /// True while the server answers the chip or search for this bucket.
  bool asks(String bucket) => _searching(bucket);

  void setCriteria(ChatCriteria next, Set<String> buckets) {
    criteria = next;
    _asked = buckets;
    for (final list in _found) {
      _reset(list);
    }
    if (next.isNone) return;
    for (final bucket in buckets) {
      unawaited(_loadInto(_foundOf(bucket), next));
    }
  }

  // The page closes: no more silent reloads. No list is touched, the widgets are going away.
  void dropCriteria() {
    criteria = ChatCriteria.none;
    _asked = const {};
  }

  void _reset(RoomsList list) {
    list.gen++;
    _untrack(list);
    list.items.clear();
    list.events = 0;
    list.removed.clear();
    list.touched.clear();
    list.touchedFields.clear();
    list.nextCursor = null;
    list.state.value = RoomsLoad.idle;
    list.loadingMore.value = false;
    list.moreFailed.value = false;
    list.refreshFailed = false;
    _syncFailed();
  }

  void _syncFailed() {
    refreshFailed.value = [...all, if (criteria.q.isEmpty) ..._found].any((l) => l.refreshFailed);
  }

  /// Paints the last saved first pages at once; a list the network already answered is left alone.
  Future<void> hydrate() async {
    final epoch = _epoch;
    try {
      for (final l in all) {
        final c = await _store.loadRooms(l.bucket);
        if (c == null || _closed || epoch != _epoch || l.items.isNotEmpty || l.state.value == RoomsLoad.ready) continue;
        if (l.events > 0) continue;
        _untrack(l);
        l.items.assignAll([for (final m in c.items) ChatRoomModel.fromJson(m)].where((r) => !l.removed.containsKey(r.roomId)));
        l.nextCursor = c.nextCursor;
        l.state.value = RoomsLoad.ready;
        l.fromCache = true;
        l.syncRevalidating();
        if (unread.value.total == 0 && c.unread.total > 0 && (SocialMeController.maybe?.me.value == null || DateTime.now().difference(c.savedAt) < const Duration(minutes: 1))) _setUnread(c.unread, bump: false);
      }
    } catch (_) {}
  }

  void _persist(RoomsList list, RoomsPage page, String? uid) {
    final raw = page.raw;
    if (raw == null) return;
    unawaited(_store.saveRooms(list.bucket, raw, page.nextCursor, page.unread, uid: uid).catchError((Object _) {}));
  }

  /// A list asked for within [maxAge] (loading or answered) is not asked again.
  Future<void> refreshIfStale(String bucket, {Duration maxAge = const Duration(seconds: 5)}) {
    final list = listOf(bucket);
    final at = list.startedAt;
    final live = list.state.value == RoomsLoad.loading || list.state.value == RoomsLoad.ready;
    if (live && at != null && DateTime.now().difference(at) < maxAge) return Future.value();
    return load(bucket);
  }

  /// Chats opened or resumed: people and trips first, then the requests list, none of them twice within seconds.
  Future<void> reloadForOpen() async {
    await Future.wait([refreshIfStale(RoomBucket.people), refreshIfStale(RoomBucket.trips)]);
    await refreshIfStale(RoomBucket.requests, maxAge: const Duration(seconds: 30));
  }

  RoomsList listOf(String bucket) => switch (bucket) {
        RoomBucket.trips => trips,
        RoomBucket.requests => requests,
        _ => people,
      };

  @override
  void onInit() {
    super.onInit();
    _sub = _transport.events.listen(onEvent);
    _busSub = (_bus ?? ChatSyncBus.instance).stream.listen(_onSync);
    scheduleMicrotask(() => registration.value++);
    final me = SocialMeController.maybe;
    if (me != null) {
      _seedUnread(me.me.value);
      _meWorker = ever<SocialMe?>(me.me, _seedUnread);
    }
  }

  @override
  void onClose() {
    _closed = true;
    _epoch++;
    _sub?.cancel();
    _busSub?.cancel();
    _meWorker?.dispose();
    _cancelTimers();
    scheduleMicrotask(() => registration.value++);
    super.onClose();
  }

  void _seedUnread(SocialMe? m) {
    if (m != null) unread.value = m.chatUnread;
  }

  void _cancelTimers() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    for (final t in _cooling.values) {
      t.cancel();
    }
    _cooling.clear();
    _wanted.clear();
  }

  void _onSync(ChatSyncEvent e) {
    if (e.reason == ChatSyncReason.manual) return;
    _reloadLoaded(jitter: true);
  }

  // Every list that was ever asked for reloads; an untouched list loads when it is first shown.
  void _reloadLoaded({Duration? delay, bool jitter = false}) {
    var wait = delay;
    if (wait == null && jitter) {
      final ms = reloadDebounce.inMilliseconds;
      wait = reloadDebounce + Duration(milliseconds: ms > 0 ? _random.nextInt(ms) : 0);
    }
    for (final l in all) {
      if (l.state.value == RoomsLoad.idle) continue;
      _scheduleLoad(l.bucket, delay: wait, replace: delay != null);
    }
  }

  // A server delay replaces a timer that is already armed; a plain event rides on it and never shortens it.
  void _scheduleLoad(String bucket, {Duration? delay, bool replace = false}) {
    if (_closed) return;
    final armed = _timers[bucket];
    if (armed != null) {
      if (!replace) return;
      armed.cancel();
    } else if (!replace && _cooling.containsKey(bucket)) {
      _wanted.add(bucket);
      return;
    }
    _timers[bucket] = Timer(delay ?? reloadDebounce, () {
      _timers.remove(bucket);
      _fire(bucket);
    });
  }

  void _fire(String bucket) {
    if (_closed) return;
    _startCooling(bucket);
    unawaited(load(bucket));
  }

  // One event-driven load per bucket per gap: events during the gap ride on a single later load.
  void _startCooling(String bucket) {
    _cooling[bucket]?.cancel();
    final ms = followUpGap.inMilliseconds;
    final jitter = ms >= 4 ? _random.nextInt(ms ~/ 4) : 0;
    _cooling[bucket] = Timer(followUpGap + Duration(milliseconds: jitter), () {
      _cooling.remove(bucket);
      if (_wanted.remove(bucket) && !_timers.containsKey(bucket)) _fire(bucket);
    });
  }

  /// Loads a list that was never loaded or that missed events while it was out of sight.
  Future<void> ensureFresh(String bucket) {
    final list = listOf(bucket);
    if (list.state.value == RoomsLoad.idle || list.stale) return load(bucket);
    return Future.value();
  }

  Future<void> reloadAll() => Future.wait([for (final l in all) load(l.bucket)]);

  Future<void> load(String bucket) async {
    await Future.wait([
      _loadInto(listOf(bucket), ChatCriteria.none),
      if (_searching(bucket)) _loadInto(_foundOf(bucket), criteria),
    ]);
  }

  Future<void> _loadInto(RoomsList list, ChatCriteria query) async {
    final gen = ++list.gen;
    final unreadGen = _unreadGen;
    final events = list.events;
    list.removed.removeWhere((_, at) => at <= events);
    list.touched.removeWhere((_, at) => at <= events);
    list.touchedFields.removeWhere((_, f) {
      f.removeWhere((_, at) => at <= events);
      return f.isEmpty;
    });
    final uid = _myId();
    list.loadingMore.value = false;
    list.startedAt = DateTime.now();
    if (list.items.isEmpty) list.state.value = RoomsLoad.loading;
    if (query.isNone) {
      list.plainLoads++;
      list.syncRevalidating();
    }
    final r = await _api.rooms(list.bucket, query: query);
    if (query.isNone) {
      list.plainLoads--;
      if (r is BuddyOk && gen == list.gen) list.fromCache = false;
      list.syncRevalidating();
    }
    if (gen != list.gen || uid != _myId()) return;
    switch (r) {
      case BuddyOk(:final value):
        final changed = events != list.events;
        if (changed) {
          final merged = _merge(list, value.items, events);
          _tracks[list]?.removeWhere((id, _) => !merged.kept.contains(id));
          list.items.assignAll(merged.rows);
        } else {
          _untrack(list);
          list.items.assignAll(value.items);
        }
        list.nextCursor = value.nextCursor;
        list.moreFailed.value = false;
        list.state.value = RoomsLoad.ready;
        list.refreshFailed = false;
        if (query.isNone) {
          list.stale = false;
          if (!changed) _persist(list, value, uid);
        }
        if (!changed && unreadGen == _unreadGen) _setUnread(value.unread, bump: false);
        if (changed) {
          _syncHeader(list);
          _scheduleLoad(list.bucket);
        }
      case BuddyOffline():
        if (list.items.isEmpty) list.state.value = RoomsLoad.offline;
        list.refreshFailed = !query.isNone || list.items.isNotEmpty;
      default:
        if (list.items.isEmpty) list.state.value = RoomsLoad.failed;
        list.refreshFailed = !query.isNone || list.items.isNotEmpty;
    }
    _syncFailed();
  }

  // The snapshot brings every static field of a kept room, except those a local event changed after the load began; local counters win when newer.
  ({List<ChatRoomModel> rows, Set<String> kept}) _merge(RoomsList list, List<ChatRoomModel> server, int since) {
    final local = {for (final x in list.items) x.roomId: x};
    final kept = <String>{};
    final ahead = <ChatRoomModel>[];
    final rest = <ChatRoomModel>[];
    for (final s in server) {
      if ((list.removed[s.roomId] ?? 0) > since) continue;
      final l = local[s.roomId];
      if (l == null || l.lastSeq < s.lastSeq) {
        rest.add(s);
        continue;
      }
      kept.add(s.roomId);
      final fields = {
        for (final e in (list.touchedFields[s.roomId] ?? const <RoomField, int>{}).entries)
          if (e.value > since) e.key,
      };
      if (fields.contains(RoomField.all)) {
        (l.lastSeq > s.lastSeq ? ahead : rest).add(l);
      } else if (l.lastSeq > s.lastSeq) {
        ahead.add(_overlay(s.copyWith(status: l.status, lastSeq: l.lastSeq, lastReadSeq: l.lastReadSeq, unread: l.unread, lastMessageAt: l.lastMessageAt, preview: l.preview, peerLastReadSeq: l.peerLastReadSeq), l, fields));
      } else {
        rest.add(_overlay(s.copyWith(unread: l.unread, lastReadSeq: max(l.lastReadSeq, s.lastReadSeq)), l, fields));
      }
    }
    ahead.sort((a, b) => list.items.indexWhere((x) => x.roomId == a.roomId).compareTo(list.items.indexWhere((x) => x.roomId == b.roomId)));
    return (rows: [...ahead, ...rest], kept: kept);
  }

  static ChatRoomModel _overlay(ChatRoomModel base, ChatRoomModel l, Set<RoomField> fields) {
    var r = base;
    if (fields.contains(RoomField.status)) r = r.copyWith(status: l.status);
    if (fields.contains(RoomField.lock)) r = r.withLockOf(l);
    return r;
  }

  Future<void> loadMore(String bucket) => _more(listOf(bucket), ChatCriteria.none);

  Future<void> loadMoreFound(String bucket) => _more(_foundOf(bucket), criteria);

  Future<void> _more(RoomsList list, ChatCriteria query) async {
    final cursor = list.nextCursor;
    if (cursor == null || list.loadingMore.value) return;
    list.loadingMore.value = true;
    list.moreFailed.value = false;
    final gen = list.gen;
    final unreadGen = _unreadGen;
    final r = await _api.rooms(list.bucket, cursor: cursor, query: query);
    if (gen != list.gen) return;
    list.loadingMore.value = false;
    if (r case BuddyOk(:final value)) {
      final known = {for (final x in list.items) x.roomId};
      list.nextCursor = value.nextCursor == cursor ? null : value.nextCursor;
      list.items.addAll(value.items.where((x) => !known.contains(x.roomId)));
      if (unreadGen == _unreadGen) _setUnread(value.unread, bump: false);
      _syncHeader(list);
    } else {
      list.moreFailed.value = true;
    }
  }

  // Events and local changes are newer than any response still in flight: bump, so those responses are dropped.
  void _setUnread(ChatUnread u, {bool bump = true}) {
    if (bump) _unreadGen++;
    unread.value = u;
    SocialMeController.maybe?.applyUnread(u);
  }

  static String _bucketOf(ChatRoomModel r) => r.isTrip ? RoomBucket.trips : (r.isIncomingRequest ? RoomBucket.requests : RoomBucket.people);

  void _subtract(String bucket, int n) {
    final u = unread.value;
    int less(int v) => v - n < 0 ? 0 : v - n;
    _setUnread(ChatUnread(
      people: bucket == RoomBucket.people ? less(u.people) : u.people,
      trips: bucket == RoomBucket.trips ? less(u.trips) : u.trips,
      requests: bucket == RoomBucket.requests ? less(u.requests) : u.requests,
      total: less(u.total),
        official: u.official,
      ));
  }

  void applyRead(String roomId, int seq, {int? roomUnread}) {
    var headerDone = false;
    String? uncertain;
    String? later;
    for (final list in [...all, ..._found]) {
      final i = list.items.indexWhere((x) => x.roomId == roomId);
      if (i < 0) continue;
      final r = list.items[i];
      if (seq <= r.lastReadSeq) continue;
      final track = _tracks[list]?[roomId];
      var left = 0;
      if (seq >= r.lastSeq) {
        _untrack(list, roomId);
        left = roomUnread ?? 0;
        if (left > 0) later ??= _bucketOf(r);
      } else if (seq >= (track?.base ?? r.lastSeq) && track != null) {
        left = track.above(seq);
        track.readTo(seq);
      } else if (roomUnread != null) {
        left = roomUnread;
      } else {
        left = r.unread;
        uncertain ??= _bucketOf(r);
      }
      if (!headerDone) {
        headerDone = true;
        if (r.unread > left) _subtract(_bucketOf(r), r.unread - left);
      }
      _setRow(list, i, r.copyWith(lastReadSeq: seq, unread: left));
      // A read room leaves the Unread chip's answer.
      if (left == 0 && criteria.unread && _found.contains(list)) _drop(list, roomId);
    }
    if (uncertain != null) _scheduleLoad(uncertain);
    if (later != null) _scheduleLoad(later);
  }

  // A list emptied here while the server holds more asks it again.
  void _drop(RoomsList list, String roomId) {
    final before = list.items.length;
    _dropRow(list, roomId);
    if (list.items.length < before && list.items.isEmpty && list.hasMore && list != requests) {
      unawaited(_loadInto(list, _found.contains(list) ? criteria : ChatCriteria.none));
    }
  }

  void _setRow(RoomsList list, int i, ChatRoomModel row, {Set<RoomField>? touch}) {
    list.events++;
    if (touch != null) {
      list.touched[row.roomId] = list.events;
      final f = list.touchedFields[row.roomId] ??= {};
      for (final x in touch) {
        f[x] = list.events;
      }
    }
    list.items[i] = row;
    _syncHeader(list);
  }

  void _promote(RoomsList list, int i, ChatRoomModel row) {
    list.events++;
    list.items
      ..removeAt(i)
      ..insert(0, row);
    _syncHeader(list);
  }

  // Also marks a room that is not in the list yet: a load already in flight must not bring it back.
  void _dropRow(RoomsList list, String roomId) {
    list.events++;
    list.removed[roomId] = list.events;
    _untrack(list, roomId);
    final i = list.items.indexWhere((x) => x.roomId == roomId);
    if (i < 0) return;
    final gone = list.items.removeAt(i);
    _syncHeader(list);
    _nudge(list, -gone.unread);
  }

  static int _of(ChatUnread u, String bucket) => switch (bucket) {
        RoomBucket.trips => u.trips,
        RoomBucket.requests => u.requests,
        _ => u.people,
      };

  static ChatUnread _with(ChatUnread u, String bucket, int v) {
    final d = v - _of(u, bucket);
    final total = u.total + d;
    return ChatUnread(
      people: bucket == RoomBucket.people ? v : u.people,
      trips: bucket == RoomBucket.trips ? v : u.trips,
      requests: bucket == RoomBucket.requests ? v : u.requests,
      total: total < 0 ? 0 : total,
      official: u.official,
    );
  }

  // The rows are the whole bucket only when nothing is left on the server and the list is not a stale cache paint.
  bool _provable(RoomsList list) => !_closed && all.contains(list) && list.state.value == RoomsLoad.ready && !list.hasMore && !list.fromCache;

  int _rowSum(RoomsList list) => list.items.fold(0, (a, r) => a + r.unread);

  // A fully loaded bucket's badge is the sum of its rows.
  void _syncHeader(RoomsList list) {
    if (!_provable(list)) return;
    final sum = _rowSum(list);
    if (_of(unread.value, list.bucket) != sum) _setUnread(_with(unread.value, list.bucket, sum));
  }

  // A bucket the rows do not cover keeps the server value plus the local change.
  void _nudge(RoomsList list, int d) {
    if (d == 0 || !all.contains(list) || _provable(list)) return;
    _nudgeBucket(list.bucket, d);
  }

  void _nudgeBucket(String bucket, int d) {
    final v = _of(unread.value, bucket) + d;
    _setUnread(_with(unread.value, bucket, v < 0 ? 0 : v));
  }

  // A server badge never overwrites the rows of a fully loaded bucket; any difference is settled by one reload.
  void _onServerUnread(ChatUnread server) {
    var u = server;
    for (final l in all) {
      if (!_provable(l)) continue;
      final sum = _rowSum(l);
      if (_of(u, l.bucket) == sum) continue;
      u = _with(u, l.bucket, sum);
      _scheduleLoad(l.bucket);
    }
    _setUnread(u);
  }

  Future<bool> deleteRoom(String roomId) async {
    final r = await _api.deleteRoom(roomId);
    if (r.isOk) removeRoom(roomId);
    return r.isOk;
  }

  int? _roomUnread(String roomId) {
    for (final list in all) {
      final i = list.items.indexWhere((x) => x.roomId == roomId);
      if (i >= 0) return list.items[i].unread;
    }
    return null;
  }

  /// The official chat was read: its count leaves the badge at once, the server totals replace it when they arrive.
  void applyOfficialRead([ChatUnread? server]) {
    if (server != null) {
      _onServerUnread(server);
      return;
    }
    final u = unread.value;
    if (u.official == 0) return;
    _setUnread(
      ChatUnread(
        people: u.people,
        trips: u.trips,
        requests: u.requests,
        total: u.total - u.official < 0 ? 0 : u.total - u.official,
      ),
    );
  }

  void removeRoom(String roomId) {
    for (final list in [...all, ..._found]) {
      _drop(list, roomId);
    }
  }

  void onEvent(DmEvent e) {
    switch (e) {
      case final DmMessageEvent m:
        _onMessage(m);
      case DmUnreadEvent(:final unread):
        _onServerUnread(unread);
      case DmRoomChangedEvent(:final roomId, :final status, :final lock):
        _onRoomChanged(roomId, status, lock);
      case DmReadEvent():
        break;
      case DmRoomSettingsEvent():
        break;
      case DmSelfReadEvent(:final roomId, :final seq, :final unread):
        applyRead(roomId, seq, roomUnread: unread);
        final rowLeft = _roomUnread(roomId);
        if (rowLeft == null ? unread == 0 : rowLeft == 0) (_tray ?? trayCleaner)?.cancelRoom(roomId);
      case DmRoomRefreshEvent(:final roomId):
        unawaited(_refetchRoom(roomId));
      case DmResyncEvent(:final retryAfterMs):
        _reloadLoaded(delay: retryAfterMs == null ? null : Duration(milliseconds: retryAfterMs), jitter: retryAfterMs == null);
      case DmSessionEndedEvent():
        clear();
      case DmReconnectedEvent():
        _reloadLoaded(jitter: true);
      case DmOfficialChatEvent():
        unawaited(SocialMeController.maybe?.refreshQuiet());
    }
  }

  void _onMessage(DmMessageEvent e) {
    final m = e.message;
    final mine = m.senderId != null && m.senderId == _myId();
    final open = OpenRoomTracker.current == e.roomId;
    final countable = !mine && !open && !m.isSystem;
    final bucket = e.kind == RoomKind.trip ? RoomBucket.trips : (e.roomStatus == RoomStatus.request && !mine ? RoomBucket.requests : RoomBucket.people);
    var found = false;
    var foundCounted = false;
    for (final list in _found) {
      final hit = _bumpRow(list, e, countable: countable);
      found = hit.found || found;
      foundCounted = hit.counted || foundCounted;
    }
    // A new message can bring a room into the unread filter: only the server says whether it matches.
    if (!found && criteria.unread && !mine && !open && _searching(bucket)) unawaited(_loadInto(_foundOf(bucket), criteria));
    var inAll = false;
    var allCounted = false;
    for (final list in all) {
      final hit = _bumpRow(list, e, countable: countable);
      inAll = hit.found || inAll;
      allCounted = hit.counted || allCounted;
    }
    if (!inAll && foundCounted) _nudgeBucket(bucket, 1);
    if (!inAll) _scheduleLoad(bucket);
  }

  ({bool found, bool counted}) _bumpRow(RoomsList list, DmMessageEvent e, {required bool countable}) {
    final m = e.message;
    final i = list.items.indexWhere((x) => x.roomId == e.roomId);
    if (i < 0) return (found: false, counted: false);
    final r = list.items[i];
    final track = (_tracks[list] ??= {})[e.roomId] ??= _SeqTrack(r.lastSeq);
    if (m.seq <= r.lastSeq) {
      // Below the row's top: counted only if the server snapshot did not already hold it and it was never counted here.
      if (!countable || m.seq <= r.lastReadSeq) return (found: true, counted: false);
      if (m.seq <= track.base) {
        if (track.uncertain) _scheduleLoad(list.bucket);
        return (found: true, counted: false);
      }
      if (!track.add(m.seq)) return (found: true, counted: false);
      if (track.takeEvicted()) _scheduleLoad(list.bucket);
      _setRow(list, i, r.copyWith(unread: r.unread + 1));
      _nudge(list, 1);
      return (found: true, counted: true);
    }
    final counts = countable && m.seq > r.lastReadSeq;
    if (counts && track.add(m.seq) && track.takeEvicted()) _scheduleLoad(list.bucket);
    final next = r.copyWith(
      status: e.roomStatus,
      lastSeq: m.seq,
      lastMessageAt: m.createdAt ?? DateTime.now().toUtc(),
      preview: r.isTrip ? _tripPreview(m) : m.text,
      unread: counts ? r.unread + 1 : r.unread,
    );
    _promote(list, i, next);
    if (counts) _nudge(list, 1);
    return (found: true, counted: counts);
  }

  final _tracks = <RoomsList, Map<String, _SeqTrack>>{};

  @visibleForTesting
  int trackedCount(RoomsList list, String roomId) => _tracks[list]?[roomId]?.size ?? 0;

  void _untrack(RoomsList list, [String? roomId]) {
    if (roomId == null) {
      _tracks.remove(list);
    } else {
      _tracks[list]?.remove(roomId);
    }
  }

  static String _tripPreview(ChatMessageModel m) => m.isSystem || m.senderName == null ? m.text : '${m.senderName}: ${m.text}';

  void _onRoomChanged(String roomId, String status, String? lock) {
    var moved = false;
    for (final list in [...all, ..._found]) {
      final i = list.items.indexWhere((x) => x.roomId == roomId);
      if (i < 0) continue;
      final r = list.items[i];
      if (list == requests && status == RoomStatus.active) {
        _dropRow(list, roomId);
        moved = true;
      } else {
        _setRow(list, i, lock == null ? r.copyWith(status: status) : r.copyWith(status: status, lock: lock, canSend: lock == RoomLock.none), touch: lock == null ? const {RoomField.status} : const {RoomField.status, RoomField.lock});
      }
    }
    if (moved) unawaited(load(RoomBucket.people));
    if (lock == null) unawaited(_refetchRoom(roomId));
  }

  // The server row is the truth for lock, title and counts; a refresh never resets a lock locally.
  Future<void> _refetchRoom(String roomId) async {
    if (_refetching.containsKey(roomId)) {
      _refetching[roomId] = true;
      return;
    }
    _refetching[roomId] = false;
    final epoch = _epoch;
    final r = await _api.room(roomId);
    if (epoch != _epoch) return;
    final again = _refetching.remove(roomId) ?? false;
    if (r case BuddyOk(:final value)) {
      var present = false;
      for (final list in [...all, ..._found]) {
        final i = list.items.indexWhere((x) => x.roomId == roomId);
        if (i < 0) continue;
        present = true;
        if (list == requests && value.status == RoomStatus.active) {
          _drop(list, roomId);
          _scheduleLoad(RoomBucket.people);
        } else {
          _untrack(list, roomId);
          final d = value.unread - list.items[i].unread;
          _setRow(list, i, value, touch: const {RoomField.all});
          _nudge(list, d);
        }
      }
      if (!present) _scheduleLoad(_bucketOf(value));
    }
    if (again) unawaited(_refetchRoom(roomId));
  }

  void clear() {
    _cancelTimers();
    _epoch++;
    _refetching.clear();
    dropCriteria();
    for (final list in [...all, ..._found]) {
      _reset(list);
    }
    unread.value = ChatUnread.zero;
    refreshFailed.value = false;
  }
}
