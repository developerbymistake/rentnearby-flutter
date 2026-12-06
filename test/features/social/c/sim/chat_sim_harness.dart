import 'dart:async';
import 'dart:math';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/social/c/chat/sync/server_clock.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../chat_fakes.dart';

/// The room the server keeps: one seq line, one stored message per client id, one read mark per user.
class SimServer {
  SimServer({this.roomId = 'r1'});

  final String roomId;
  final List<ChatMessageModel> log = [];
  final Map<String, ChatMessageModel> _byCid = {};
  final Map<String, int> reads = {};
  final Map<String, List<SimHub>> _devices = {};

  int get head => log.length;

  int stored(String cid) => log.where((m) => m.clientMessageId == cid).length;

  ChatMessageModel append({required String sender, String? text, String? cid}) {
    if (cid != null) {
      final old = _byCid[cid];
      if (old != null) return old;
    }
    final seq = log.length + 1;
    final m = msgOf(seq, sender: sender, text: text ?? 'm$seq', cid: cid);
    log.add(m);
    if (cid != null) _byCid[cid] = m;
    return m;
  }

  List<ChatMessageModel> appendMany(int n, String sender) => [for (var i = 0; i < n; i++) append(sender: sender)];

  DmMessageEvent eventOf(ChatMessageModel m) => DmMessageEvent(roomId: roomId, kind: 'D', roomStatus: 'Active', message: m);

  /// The server broadcast of one stored message to every connected device of the room.
  void fanOut(ChatMessageModel m) {
    for (final hubs in _devices.values) {
      for (final h in hubs) {
        h.deliver([eventOf(m)]);
      }
    }
  }

  void attach(String user, SimHub hub) => _devices.putIfAbsent(user, () => []).add(hub);

  MessagesPage page({int? afterSeq, int? beforeSeq, int limit = 50, String? asUser}) {
    List<ChatMessageModel> items;
    if (afterSeq != null) {
      items = log.where((m) => m.seq > afterSeq).take(limit).toList();
    } else if (beforeSeq != null) {
      final older = log.where((m) => m.seq < beforeSeq).toList();
      items = older.length > limit ? older.sublist(older.length - limit) : older;
    } else {
      items = log.length > limit ? log.sublist(log.length - limit) : List.of(log);
    }
    final others = reads.entries.where((e) => e.key != asUser).map((e) => e.value);
    return MessagesPage(
      items: items,
      lastSeq: head,
      peerLastReadSeq: others.isEmpty ? null : others.reduce(max),
      serverNow: DateTime.utc(2026, 11, 26, 10),
    );
  }

  int unreadFor(String user) {
    final mark = reads[user] ?? 0;
    return log.where((m) => m.seq > mark && m.senderId != user && !m.isSystem).length;
  }

  /// A read mark only moves up; every device of that user hears DmSelfRead (the server's own event).
  void read(String user, int seq) {
    if (seq <= (reads[user] ?? 0)) return;
    reads[user] = seq;
    for (final h in _devices[user] ?? const <SimHub>[]) {
      h.deliver([DmSelfReadEvent(roomId: roomId, seq: seq, unread: unreadFor(user))]);
    }
  }
}

enum SendFault { none, loseRequest, loseAck }

/// A hub that can drop, duplicate, reorder, hold and cut events, and lose a send request or its ack.
class SimHub implements DmTransport {
  SimHub(this.server, {this.user = myId, Random? rnd}) : rnd = rnd ?? Random(1) {
    server.attach(user, this);
  }

  final SimServer server;
  final String user;
  final Random rnd;
  final StreamController<DmEvent> _ctrl = StreamController<DmEvent>.broadcast();
  final List<DmEvent> _held = [];
  final List<String> hubIds = [];
  final List<(String, int)> readsSent = [];

  bool connected = true;
  bool hold = false;
  bool shuffle = false;
  double drop = 0;
  double dup = 0;
  SendFault sendFault = SendFault.none;

  @override
  Stream<DmEvent> get events => _ctrl.stream;

  void deliver(List<DmEvent> batch) {
    if (!connected) return;
    final out = <DmEvent>[];
    for (final e in batch) {
      if (rnd.nextDouble() < drop) continue;
      out.add(e);
      if (rnd.nextDouble() < dup) out.add(e);
    }
    if (shuffle) out.shuffle(rnd);
    if (hold) {
      _held.addAll(out);
      return;
    }
    for (final e in out) {
      _ctrl.add(e);
    }
  }

  void release() {
    final list = List<DmEvent>.of(_held);
    _held.clear();
    if (shuffle) list.shuffle(rnd);
    if (!connected) return;
    for (final e in list) {
      _ctrl.add(e);
    }
  }

  void cut() => connected = false;

  void restore({bool announce = true}) {
    connected = true;
    if (announce) _ctrl.add(const DmReconnectedEvent());
  }

  void push(DmEvent e) {
    if (connected) _ctrl.add(e);
  }

  @override
  Future<Map<String, dynamic>?> send(String roomId, String clientMessageId, String text) async {
    hubIds.add(clientMessageId);
    if (!connected) return null;
    final never = Completer<Map<String, dynamic>?>();
    if (sendFault == SendFault.loseRequest) return never.future;
    final m = server.append(sender: user, text: text, cid: clientMessageId);
    server.fanOut(m);
    if (sendFault == SendFault.loseAck) return never.future;
    return {'ok': true, 'message': messageJson(m.seq, sender: user, text: m.text, cid: clientMessageId)};
  }

  @override
  void read(String roomId, int seq) {
    readsSent.add((roomId, seq));
    server.read(user, seq);
  }

  Future<void> close() => _ctrl.close();
}

/// REST side of the same server; [online] false answers every call like a dead network.
class SimApi extends FakeChatApi {
  SimApi(this.server, {this.user = myId});

  final SimServer server;
  final String user;
  bool online = true;

  @override
  Future<BuddyResult<ChatRoomModel>> room(String roomId) async {
    roomCalls++;
    if (!online) return const BuddyOffline();
    return BuddyOk(roomOf(roomId: server.roomId, lastSeq: server.head));
  }

  @override
  Future<BuddyResult<MessagesPage>> messages(String roomId, {int? beforeSeq, int? afterSeq, int limit = 50}) async {
    if (afterSeq != null) afterCalls.add(afterSeq);
    if (!online) return const BuddyOffline();
    return BuddyOk(server.page(afterSeq: afterSeq, beforeSeq: beforeSeq, limit: limit, asUser: user));
  }

  @override
  Future<BuddyResult<ChatMessageModel>> send(String roomId, {required String clientMessageId, required String text}) async {
    sentIds.add(clientMessageId);
    if (!online) return const BuddyOffline();
    final m = server.append(sender: user, text: text, cid: clientMessageId);
    server.fanOut(m);
    return BuddyOk(m);
  }

  @override
  Future<BuddyResult<ChatUnread>> read(String roomId, int seq) async {
    if (!online) return const BuddyOffline();
    server.read(user, seq);
    return const BuddyOk(ChatUnread.zero);
  }
}

class SimTimer implements Timer {
  SimTimer(this.run);

  final void Function() run;
  bool cancelled = false;
  bool fired = false;

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled && !fired;

  @override
  int get tick => 0;
}

/// Every retry the controller asks for is parked here; the test decides when it runs, so no real time passes.
class SimTimers {
  final List<SimTimer> all = [];

  Timer schedule(Duration after, void Function() run) {
    final t = SimTimer(run);
    all.add(t);
    return t;
  }

  int get active => all.where((t) => t.isActive).length;

  int fireAll() {
    var n = 0;
    for (final t in List<SimTimer>.of(all)) {
      if (!t.isActive) continue;
      t.fired = true;
      t.run();
      n++;
    }
    return n;
  }
}

class SimDevice {
  SimDevice({required this.server, SimHub? hub, SimApi? api, Random? rnd})
      : hub = hub ?? SimHub(server, rnd: rnd),
        api = api ?? SimApi(server),
        timers = SimTimers(),
        bus = ChatSyncBus();

  final SimServer server;
  final SimHub hub;
  final SimApi api;
  final SimTimers timers;
  final ChatSyncBus bus;
  int _ids = 0;

  Future<RoomController> openRoom({String prefix = 'c'}) async {
    final clock = DateTime.utc(2026, 11, 26, 10);
    final c = Get.put(RoomController(
      roomId: server.roomId,
      api: api,
      transport: hub,
      myId: () => user,
      now: () => clock,
      newId: () => '$prefix${_ids++}',
      foreground: () => true,
      bus: bus,
      schedule: timers.schedule,
      serverClock: ServerClock(device: () => clock),
      cache: RoomCacheStore(box: MemoryOutingBox(), currentUser: () => null),
      headCheckEvery: const Duration(days: 1),
      saveDebounce: Duration.zero,
    ));
    await settle();
    return c;
  }

  String get user => hub.user;

  /// The network is back and the app asks "what did I miss"; retries parked meanwhile run too.
  Future<void> heal() async {
    api.online = true;
    hub.hold = false;
    hub.drop = 0;
    hub.dup = 0;
    hub.shuffle = false;
    hub.connected = true;
    hub.release();
    hub.push(const DmReconnectedEvent());
    bus.fire(ChatSyncReason.resume);
    await settle();
    for (var i = 0; i < 12; i++) {
      if (timers.fireAll() == 0) break;
      await settle();
    }
  }
}

Future<void> disposeSim() async {
  Get.reset();
}

List<int> shownSeqs(RoomController c) => [for (final m in c.messages) if (!m.isLocal) m.seq];

/// Shown messages are one unbroken, strictly increasing run: no hole, no duplicate, no swap.
void expectOneUnbrokenRun(RoomController c) {
  final seqs = shownSeqs(c);
  for (var i = 1; i < seqs.length; i++) {
    expect(seqs[i], seqs[i - 1] + 1, reason: 'hole, duplicate or reorder in $seqs');
  }
}

void expectExactly(RoomController c, int from, int to) {
  expect(shownSeqs(c), [for (var i = from; i <= to; i++) i]);
  expect(c.messages.where((m) => m.isLocal), isEmpty, reason: 'a local bubble was left behind');
}
