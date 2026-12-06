import 'dart:async';

import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_coordinator.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/services/push_draw.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../notify/notify_fakes.dart';

class _FakeLink extends HubLink {
  _FakeLink({this.connected = true, this.alive = true});
  bool connected;
  bool alive;
  final List<String> calls = [];
  void Function()? onRestart;

  @override
  bool get isConnected => connected;

  @override
  Future<bool> probeAlive({Duration timeout = const Duration(seconds: 2)}) async {
    calls.add('probe');
    return alive;
  }

  @override
  Future<void> restartNow() async {
    calls.add('restart');
    connected = true;
    onRestart?.call();
  }
}

class _Timers {
  final List<({Duration delay, void Function() run, bool Function() cancelled})> pending = [];

  Timer make(Duration delay, void Function() run) {
    final t = _FakeTimer();
    pending.add((delay: delay, run: () { if (!t.cancelled) run(); }, cancelled: () => t.cancelled));
    return t;
  }

  void fireAll() {
    final list = [...pending];
    pending.clear();
    for (final p in list) {
      p.run();
    }
  }
}

class _FakeTimer implements Timer {
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled;
  @override
  int get tick => 0;
}

void main() {
  late ChatSyncBus bus;
  late List<ChatSyncEvent> seen;
  late DateTime now;
  late _Timers timers;
  late StreamController<DmEvent> dm;
  late List<String> cleared;
  late int refreshes;

  ChatSyncCoordinator make(_FakeLink link, {String? open}) => ChatSyncCoordinator(
        bus: bus,
        link: link,
        events: dm.stream,
        clock: () => now,
        timer: timers.make,
        random: null,
        refreshMe: () => refreshes++,
        clearTray: (id) async => cleared.add(id),
        openRoom: () => open,
      )..start();

  setUp(() {
    bus = ChatSyncBus();
    seen = [];
    bus.stream.listen(seen.add);
    now = DateTime(2026, 12, 6, 10);
    timers = _Timers();
    dm = StreamController<DmEvent>.broadcast(sync: true);
    cleared = [];
    refreshes = 0;
  });

  tearDown(() {
    dm.close();
    OpenRoomTracker.clear();
    RoomTray.notifier = null;
  });

  test('resume after 10 min on a silent socket restarts at once and then fires resume sync', () async {
    final link = _FakeLink(alive: false);
    final c = make(link);
    c.onPaused();
    now = now.add(const Duration(minutes: 10));
    await c.onResumed();
    expect(link.calls, ['restart']);
    expect(seen.map((e) => e.reason), [ChatSyncReason.resume]);
    expect(refreshes, 1);
  });

  test('a restart that already fired reconnect does not fire a second resume sync', () async {
    final link = _FakeLink(connected: false)..onRestart = () => bus.fire(ChatSyncReason.reconnect);
    final c = make(link);
    await c.onResumed();
    expect(seen.map((e) => e.reason), [ChatSyncReason.reconnect]);
    expect(refreshes, 1);
    link.connected = true;
    await c.onResumed();
    expect(seen.map((e) => e.reason), [ChatSyncReason.reconnect, ChatSyncReason.resume]);
  });

  test('resume with a disconnected link restarts without probing', () async {
    final link = _FakeLink(connected: false);
    final c = make(link);
    await c.onResumed();
    expect(link.calls, ['restart']);
    expect(seen.single.reason, ChatSyncReason.resume);
  });

  test('short resume with a healthy probe fires sync only', () async {
    final link = _FakeLink();
    final c = make(link);
    c.onPaused();
    now = now.add(const Duration(seconds: 5));
    await c.onResumed();
    expect(link.calls, ['probe']);
    expect(seen.single.reason, ChatSyncReason.resume);
  });

  test('short resume with a failed probe restarts', () async {
    final link = _FakeLink(alive: false);
    final c = make(link);
    await c.onResumed();
    expect(link.calls, ['probe', 'restart']);
  });

  test('push for a non-open room fires one debounced sync', () {
    final c = make(_FakeLink(), open: 'other');
    c.onChatPush('r1');
    c.onChatPush('r1');
    c.onChatPush('r1');
    expect(seen, isEmpty);
    expect(timers.pending.length, 1);
    expect(timers.pending.single.delay, ChatSyncCoordinator.pushDebounce);
    timers.fireAll();
    expect(seen.length, 1);
    expect(seen.single.reason, ChatSyncReason.push);
    expect(seen.single.roomId, 'r1');
    expect(refreshes, 1);
  });

  test('push for the open room also fires sync', () {
    final c = make(_FakeLink(), open: 'r1');
    c.onChatPush('r1');
    timers.fireAll();
    expect(seen.single.roomId, 'r1');
  });

  test('pushes for two rooms fire one sync per room', () {
    final c = make(_FakeLink());
    c.onChatPush('a');
    c.onChatPush('b');
    timers.fireAll();
    expect(seen.map((e) => e.roomId).toSet(), {'a', 'b'});
  });

  test('a hub resync hint fires resyncHint and a self read clears the tray', () {
    make(_FakeLink());
    dm.add(const DmResyncEvent(reason: 'overflow'));
    timers.fireAll();
    expect(seen.single.reason, ChatSyncReason.resyncHint);
    dm.add(const DmSelfReadEvent(roomId: 'r9', seq: 3, unread: 0));
    expect(cleared, ['r9']);
  });

  test('opening a room cancels its own tray tag only', () async {
    final n = FakeNotifier();
    RoomTray.notifier = n;
    OpenRoomTracker.open('0AB1C2D3-0000-4000-8000-000000000001');
    await Future<void>.delayed(Duration.zero);
    expect(n.cancelled, ['dm:0ab1c2d3000040008000000000000001']);
    expect(n.cancelled, isNot(contains(RoomTray.tagFor('other'))));
  });
}
