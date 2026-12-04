import 'dart:async';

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

enum RoomsLoad { idle, loading, ready, failed, offline }

class RoomsList {
  RoomsList(this.bucket);

  final String bucket;
  final items = <ChatRoomModel>[].obs;
  final state = RoomsLoad.idle.obs;
  final loadingMore = false.obs;
  final moreFailed = false.obs;
  String? nextCursor;
  int gen = 0;

  bool get hasMore => nextCursor != null;
}

class RoomsController extends GetxController {
  RoomsController({SocialChatApi api = const SocialChatApi(), DmTransport? transport, String? Function()? myId})
      : _api = api,
        _transport = transport ?? DmHubBridge.instance,
        _myId = myId ?? _authId;

  static RoomsController? get maybe => Get.isRegistered<RoomsController>() ? Get.find<RoomsController>() : null;

  static String? _authId() => Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;

  final SocialChatApi _api;
  final DmTransport _transport;
  final String? Function() _myId;
  final unread = ChatUnread.zero.obs;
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
    list.items.clear();
    list.nextCursor = null;
    list.state.value = RoomsLoad.idle;
    list.loadingMore.value = false;
    list.moreFailed.value = false;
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
    final me = SocialMeController.maybe;
    if (me != null) {
      _seedUnread(me.me.value);
      _meWorker = ever<SocialMe?>(me.me, _seedUnread);
    }
  }

  @override
  void onClose() {
    _sub?.cancel();
    _meWorker?.dispose();
    super.onClose();
  }

  void _seedUnread(SocialMe? m) {
    if (m != null) unread.value = m.chatUnread;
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
    list.loadingMore.value = false;
    if (list.items.isEmpty) list.state.value = RoomsLoad.loading;
    final r = await _api.rooms(list.bucket, query: query);
    if (gen != list.gen) return;
    switch (r) {
      case BuddyOk(:final value):
        list.items.assignAll(value.items);
        list.nextCursor = value.nextCursor;
        list.moreFailed.value = false;
        list.state.value = RoomsLoad.ready;
        _setUnread(value.unread);
      case BuddyOffline():
        if (list.items.isEmpty) list.state.value = RoomsLoad.offline;
      default:
        if (list.items.isEmpty) list.state.value = RoomsLoad.failed;
    }
  }

  Future<void> loadMore(String bucket) => _more(listOf(bucket), ChatCriteria.none);

  Future<void> loadMoreFound(String bucket) => _more(_foundOf(bucket), criteria);

  Future<void> _more(RoomsList list, ChatCriteria query) async {
    final cursor = list.nextCursor;
    if (cursor == null || list.loadingMore.value) return;
    list.loadingMore.value = true;
    list.moreFailed.value = false;
    final gen = list.gen;
    final r = await _api.rooms(list.bucket, cursor: cursor, query: query);
    if (gen != list.gen) return;
    list.loadingMore.value = false;
    if (r case BuddyOk(:final value)) {
      final known = {for (final x in list.items) x.roomId};
      list.nextCursor = value.nextCursor == cursor ? null : value.nextCursor;
      list.items.addAll(value.items.where((x) => !known.contains(x.roomId)));
      _setUnread(value.unread);
    } else {
      list.moreFailed.value = true;
    }
  }

  void _setUnread(ChatUnread u) {
    unread.value = u;
    SocialMeController.maybe?.applyUnread(u);
  }

  void applyRead(String roomId, int seq) {
    for (final list in [...all, ..._found]) {
      final i = list.items.indexWhere((x) => x.roomId == roomId);
      if (i < 0) continue;
      final r = list.items[i];
      if (seq <= r.lastReadSeq) continue;
      list.items[i] = r.copyWith(lastReadSeq: seq, unread: 0);
      // A read room leaves the Unread chip's answer.
      if (criteria.unread && _found.contains(list)) _drop(list, roomId);
    }
  }

  // A list emptied here while the server holds more asks it again.
  void _drop(RoomsList list, String roomId) {
    final before = list.items.length;
    list.items.removeWhere((x) => x.roomId == roomId);
    if (list.items.length < before && list.items.isEmpty && list.hasMore && list != requests) {
      unawaited(_loadInto(list, _found.contains(list) ? criteria : ChatCriteria.none));
    }
  }

  Future<bool> deleteRoom(String roomId) async {
    final r = await _api.deleteRoom(roomId);
    if (r.isOk) removeRoom(roomId);
    return r.isOk;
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
        _setUnread(unread);
      case DmRoomChangedEvent(:final roomId, :final status, :final lock):
        _onRoomChanged(roomId, status, lock);
      case DmReadEvent():
        break;
      case DmRoomSettingsEvent():
        break;
      case DmSessionEndedEvent():
        clear();
      case DmReconnectedEvent():
        unawaited(reloadAll());
    }
  }

  void _onMessage(DmMessageEvent e) {
    final m = e.message;
    final mine = m.senderId != null && m.senderId == _myId();
    final open = OpenRoomTracker.current == e.roomId;
    // Trip rooms send no DmUnread (the server computes their unread): +1 here until the next read or sync.
    if (e.kind == RoomKind.trip && !mine && !open && !m.isSystem) _bumpTripUnread();
    final bucket = e.kind == RoomKind.trip ? RoomBucket.trips : (e.roomStatus == RoomStatus.request && !mine ? RoomBucket.requests : RoomBucket.people);
    var found = false;
    for (final list in _found) {
      found = _bumpRow(list, e, mine: mine, open: open) || found;
    }
    // A new message can bring a room into the unread filter: only the server says whether it matches.
    if (!found && criteria.unread && !mine && !open && _searching(bucket)) unawaited(_loadInto(_foundOf(bucket), criteria));
    for (final list in all) {
      if (_bumpRow(list, e, mine: mine, open: open)) return;
    }
    unawaited(load(bucket));
  }

  bool _bumpRow(RoomsList list, DmMessageEvent e, {required bool mine, required bool open}) {
    final m = e.message;
    final i = list.items.indexWhere((x) => x.roomId == e.roomId);
    if (i < 0) return false;
    final r = list.items[i];
    final next = r.copyWith(
      status: e.roomStatus,
      lastSeq: m.seq > r.lastSeq ? m.seq : r.lastSeq,
      lastMessageAt: m.createdAt ?? DateTime.now().toUtc(),
      preview: r.isTrip ? _tripPreview(m) : m.text,
      unread: mine || open ? r.unread : r.unread + 1,
    );
    list.items
      ..removeAt(i)
      ..insert(0, next);
    return true;
  }

  void _bumpTripUnread() {
    final u = unread.value;
    _setUnread(ChatUnread(people: u.people, trips: u.trips + 1, requests: u.requests, total: u.total + 1));
  }

  static String _tripPreview(ChatMessageModel m) => m.isSystem || m.senderName == null ? m.text : '${m.senderName}: ${m.text}';

  void _onRoomChanged(String roomId, String status, String lock) {
    var moved = false;
    for (final list in [...all, ..._found]) {
      final i = list.items.indexWhere((x) => x.roomId == roomId);
      if (i < 0) continue;
      final r = list.items[i];
      if (list == requests && status == RoomStatus.active) {
        list.items.removeAt(i);
        moved = true;
      } else {
        list.items[i] = r.copyWith(status: status, lock: lock, canSend: lock == RoomLock.none);
      }
    }
    if (moved) unawaited(load(RoomBucket.people));
  }

  void clear() {
    dropCriteria();
    for (final list in [...all, ..._found]) {
      _reset(list);
    }
    unread.value = ChatUnread.zero;
  }
}
