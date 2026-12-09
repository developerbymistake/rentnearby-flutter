import 'dart:async';

import 'package:get/get.dart';

import '../../../../buddy/shared/buddy_result.dart';
import '../dm_hub_bridge.dart';
import '../rooms_controller.dart';
import '../../../shared/social_models.dart';
import 'official_chat_api.dart';
import 'official_chat_models.dart';

/// The official Bakhli chat: one read-only conversation, oldest message first. The unread count is the server's
/// (`ChatUnread.official`, kept by [RoomsController]); this controller owns the messages, the read marker and the mute.
class OfficialChatController extends GetxController {
  OfficialChatController({
    OfficialChatApi api = const OfficialChatApi(),
    DmTransport? transport,
  }) : _api = api,
       _transport = transport ?? DmHubBridge.instance;

  static OfficialChatController? get maybe =>
      Get.isRegistered<OfficialChatController>()
      ? Get.find<OfficialChatController>()
      : null;

  final OfficialChatApi _api;
  final DmTransport _transport;

  final messages = <OfficialMessage>[].obs;
  final state = RoomsLoad.idle.obs;
  final hasMore = false.obs;
  final loadingOlder = false.obs;
  final olderFailed = false.obs;
  final muted = false.obs;
  int _lastRead = 0;
  int _open = 0;
  bool _closed = false;
  bool _again = false;
  Future<void>? _loading;
  StreamSubscription<DmEvent>? _sub;

  OfficialMessage? get latest => messages.isEmpty ? null : messages.last;

  @override
  void onInit() {
    super.onInit();
    _sub = _transport.events.listen(_onEvent);
  }

  @override
  void onClose() {
    _closed = true;
    _sub?.cancel();
    super.onClose();
  }

  void clear() {
    messages.clear();
    state.value = RoomsLoad.idle;
    hasMore.value = false;
    olderFailed.value = false;
    muted.value = false;
    _lastRead = 0;
    _open = 0;
  }

  void screenOpened() => _open++;

  void screenClosed() {
    if (_open > 0) _open--;
  }

  void _onEvent(DmEvent e) {
    switch (e) {
      case DmOfficialChatEvent() || DmReconnectedEvent() || DmResyncEvent():
        if (state.value == RoomsLoad.ready) unawaited(refreshNew());
      case DmSessionEndedEvent():
        clear();
      default:
        break;
    }
  }

  Future<void> load() {
    final running = _loading;
    if (running != null) {
      _again = true;
      return running;
    }
    return _loading = _load().whenComplete(() {
      _loading = null;
      if (_again && !_closed) {
        _again = false;
        unawaited(load());
      }
    });
  }

  Future<void> _load() async {
    if (messages.isEmpty) state.value = RoomsLoad.loading;
    final r = await _api.messages();
    if (_closed) return;
    switch (r) {
      case BuddyOk<OfficialPage>(:final value):
        messages.assignAll(value.items);
        hasMore.value = value.hasMore;
        muted.value = value.muted;
        _lastRead = value.lastReadSeq;
        olderFailed.value = false;
        state.value = RoomsLoad.ready;
        _readIfOpen();
      default:
        if (messages.isEmpty)
          state.value = r is BuddyOffline<OfficialPage>
              ? RoomsLoad.offline
              : RoomsLoad.failed;
    }
  }

  Future<void> refreshNew() async {
    final top = latest?.seq;
    if (state.value != RoomsLoad.ready || top == null) return load();
    final r = await _api.messages(afterSeq: top);
    if (_closed) return;
    if (r is! BuddyOk<OfficialPage> || r.value.hasMore) return load();
    final known = messages.map((m) => m.seq).toSet();
    final fresh = r.value.items
        .where((m) => m.seq > top && !known.contains(m.seq))
        .toList();
    if (fresh.isNotEmpty) messages.addAll(fresh);
    _readIfOpen();
  }

  Future<void> loadOlder() async {
    final first = messages.isEmpty ? null : messages.first.seq;
    if (first == null || !hasMore.value || loadingOlder.value) return;
    loadingOlder.value = true;
    olderFailed.value = false;
    final r = await _api.messages(beforeSeq: first);
    if (_closed) return;
    loadingOlder.value = false;
    if (r is BuddyOk<OfficialPage>) {
      final known = messages.map((m) => m.seq).toSet();
      messages.insertAll(0, r.value.items.where((m) => !known.contains(m.seq)));
      hasMore.value = r.value.hasMore;
    } else {
      olderFailed.value = true;
    }
  }

  void _readIfOpen() {
    if (_open > 0) unawaited(markRead());
  }

  Future<void> markRead() async {
    final top = latest?.seq ?? 0;
    if (top <= _lastRead) return;
    final before = _lastRead;
    _lastRead = top;
    final rooms = RoomsController.maybe;
    rooms?.applyOfficialRead();
    final r = await _api.read(top);
    if (_closed) return;
    if (r is BuddyOk<ChatUnread>) {
      rooms?.applyOfficialRead(r.value);
    } else {
      _lastRead = before;
    }
  }

  Future<bool> setMuted(bool value) async {
    final before = muted.value;
    muted.value = value;
    final r = await _api.mute(value);
    if (_closed) return r.isOk;
    if (!r.isOk) muted.value = before;
    return r.isOk;
  }
}
