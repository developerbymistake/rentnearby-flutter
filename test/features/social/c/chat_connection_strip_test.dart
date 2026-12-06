import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/c/chat/dm_room_screen.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'social_c_test_kit.dart';

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  const strip = ValueKey('chat_connection_strip');

  Future<void> pumpStrip(WidgetTester t, Rx<HubLinkState> state) =>
      pumpSocial(t, Scaffold(body: Column(children: [ChatConnectionStrip(state: state)])));

  testWidgets('T11 the strip shows only after 2 s offline and hides on connect', (t) async {
    final state = HubLinkState.reconnecting.obs;
    await pumpStrip(t, state);
    expect(find.byKey(strip), findsNothing);
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(strip), findsNothing);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(strip), findsOneWidget);
    expect(find.text(ChatStrings.connecting), findsOneWidget);
    state.value = HubLinkState.offline;
    await t.pump();
    expect(find.text(ChatStrings.waitingForNetwork), findsOneWidget);
    state.value = HubLinkState.connected;
    await t.pump();
    expect(find.byKey(strip), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('T11 a blip shorter than 2 s never shows the strip', (t) async {
    final state = HubLinkState.connected.obs;
    await pumpStrip(t, state);
    state.value = HubLinkState.reconnecting;
    await t.pump(const Duration(milliseconds: 1000));
    state.value = HubLinkState.connected;
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(strip), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('T11 the thread screen carries the strip when the link is down', (t) async {
    HubLink.instance.stateRx.value = HubLinkState.reconnecting;
    await pumpSocial(t, const Scaffold(body: ChatConnectionStrip()));
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(strip), findsOneWidget);
    HubLink.instance.stateRx.value = HubLinkState.connected;
    await t.pump();
    expect(find.byKey(strip), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('a stalled refresh shows a tappable strip that retries', (t) async {
    final stalled = false.obs;
    var retries = 0;
    await pumpSocial(t, Scaffold(body: Column(children: [ChatConnectionStrip(state: HubLinkState.connected.obs, stalled: stalled, onRetry: () => retries++)])));
    expect(find.text(ChatStrings.syncStalled), findsNothing);
    stalled.value = true;
    await t.pump();
    expect(find.text(ChatStrings.syncStalled), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('chat_sync_stalled_strip')));
    expect(retries, 1);
    stalled.value = false;
    await t.pump();
    expect(find.text(ChatStrings.syncStalled), findsNothing);
    await disposeSocial(t);
  });
}
