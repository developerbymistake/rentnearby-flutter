import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/buddy/shared/buddy_json.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _Port implements DmHubPort {
  @override
  bool connected = true;
  final Map<String, void Function(List<Object?>?)> handlers = {};

  @override
  void on(String event, void Function(List<Object?>?) handler) => handlers[event] = handler;

  @override
  void off(String event) => handlers.remove(event);

  @override
  Future<Object?> invoke(String method, List<Object> args) async => null;
}

Map<String, dynamic> _sample(String name) => BuddyJson.map(jsonDecode(File('test/contract_samples/chat/$name.json').readAsStringSync()));

void main() {
  late _Port port;
  late DmHubBridge bridge;

  setUp(() {
    port = _Port();
    bridge = DmHubBridge.forTest();
    bridge.attachPort(port);
  });

  tearDown(() => bridge.reset());

  // A swallowed parse error shows up as no event: the bridge counts it and goes on.
  Future<DmEvent> receive(String name) async {
    final next = bridge.events.first;
    port.handlers[name]!([_sample(name)]);
    return next.timeout(const Duration(seconds: 1), onTimeout: () => fail('$name was swallowed by the bridge parser'));
  }

  test('DmMessage sample parses to a typed event with the full message', () async {
    final e = await receive('DmMessage') as DmMessageEvent;
    expect(e.roomId, '11111111-1111-1111-1111-111111111111');
    expect(e.kind, 'T');
    expect(e.roomStatus, 'Active');
    expect(e.message.seq, 7);
    expect(e.message.senderId, '22222222-2222-2222-2222-222222222222');
    expect(e.message.senderName, 'Aman');
    expect(e.message.text, 'Hello');
    expect(e.message.clientMessageId, '44444444-4444-4444-4444-444444444444');
    expect(e.message.createdAt, DateTime.utc(2026, 12, 6, 10));
    expect(e.message.expiresAt, DateTime.utc(2026, 12, 7, 10));
  });

  test('DmRead sample parses', () async {
    final e = await receive('DmRead') as DmReadEvent;
    expect((e.roomId, e.userId, e.seq), ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 7));
  });

  test('DmRoomChanged sample parses with its lock', () async {
    final e = await receive('DmRoomChanged') as DmRoomChangedEvent;
    expect(e.roomId, '11111111-1111-1111-1111-111111111111');
    expect(e.status, 'Active');
    expect(e.lock, 'left');
  });

  test('DmSelfRead sample parses', () async {
    final e = await receive('DmSelfRead') as DmSelfReadEvent;
    expect((e.roomId, e.seq, e.unread), ('11111111-1111-1111-1111-111111111111', 7, 2));
  });

  test('DmUnread sample parses to the badge counts', () async {
    final e = await receive('DmUnread') as DmUnreadEvent;
    expect((e.unread.people, e.unread.trips, e.unread.requests, e.unread.total), (1, 2, 0, 3));
  });

  test('MessagesPage sample parses with items, head, peer read and server time', () {
    final p = MessagesPage.fromJson(_sample('MessagesPage'));
    expect(p.items, hasLength(1));
    expect(p.items.single.seq, 7);
    expect(p.items.single.clientMessageId, '44444444-4444-4444-4444-444444444444');
    expect(p.lastSeq, 7);
    expect(p.peerLastReadSeq, 5);
    expect(p.serverNow, DateTime.utc(2026, 12, 6, 10, 0, 5));
  });

  test('a DmMessage with the seq removed is rejected by the bridge, not shown', () async {
    final bad = _sample('DmMessage');
    (bad['message'] as Map).remove('seq');
    var got = false;
    final sub = bridge.events.listen((_) => got = true);
    port.handlers['DmMessage']!([bad]);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await sub.cancel();
    expect(got, isFalse);
  });
}
