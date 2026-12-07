import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/chats_inbox_widgets.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_list_cache.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'social_c_test_kit.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Rooms extends RoomsController {
  _Rooms(FakeChatApi api) : super(api: api, transport: FakeTransport(), myId: () => myId, cache: ChatListCache(box: MemoryOutingBox(), currentUser: () => myId));

  int opens = 0;

  @override
  Future<void> reloadForOpen() async {
    opens++;
    await super.reloadForOpen();
  }
}

void main() {
  useBuddyRenderScale();
  setUp(() => HubLink.instance.stateRx.value = HubLinkState.connected);
  tearDown(() {
    HubLink.instance.stateRx.value = HubLinkState.reconnecting;
    Get.reset();
  });

  _Auth traveller() {
    final auth = Get.put<AuthController>(_Auth()) as _Auth;
    auth.shellKind.value = ShellKind.seeker;
    auth.roleKey.value = UserRoleKeys.seeker;
    return auth;
  }

  _Rooms rooms({int count = 30}) {
    final api = FakeChatApi()
      ..pages[RoomBucket.people] = BuddyOk(RoomsPage(
        items: [for (var i = 0; i < count; i++) roomOf(roomId: 'p$i', preview: 'Message $i')],
        raw: [for (var i = 0; i < count; i++) roomJson(roomId: 'p$i', preview: 'Message $i')],
      ));
    return Get.put<RoomsController>(_Rooms(api), permanent: true) as _Rooms;
  }

  testWidgets('as a tab: no back button; the pushed list keeps it', (t) async {
    traveller();
    rooms(count: 1);
    await pumpSocial(t, const ChatsListScreen(asTab: true));
    expect(find.text('Chats'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    await disposeSocial(t);
    await pumpSocial(t, const ChatsListScreen());
    expect(find.byTooltip('Back'), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('as a tab: New chat and the list end sit above the bottom bar', (t) async {
    traveller();
    rooms();
    await pumpSocial(t, const ChatsListScreen(asTab: true));
    final screen = t.getSize(find.byType(ChatsListScreen));
    final fab = t.getRect(find.byKey(NewChatFab.fabKey));
    expect(screen.height - fab.bottom, greaterThanOrEqualTo(BarMetrics.boxHeight));
    final list = t.widget<ListView>(find.byType(ListView));
    final pad = (list.padding! as EdgeInsets).bottom;
    expect(pad, greaterThanOrEqualTo(BarMetrics.boxHeight + DS.s(NewChatFab.height)));
    await t.drag(find.byType(ListView), const Offset(0, -20000));
    await t.pumpAndSettle();
    final last = t.getRect(find.text('Message 29'));
    expect(last.bottom, lessThanOrEqualTo(fab.top));
    await disposeSocial(t);
  });

  testWidgets('as a tab: opening the tab again refreshes the rooms; resume only while it is shown', (t) async {
    final auth = traveller();
    auth.tabIndex.value = AppTabs.chats;
    final r = rooms(count: 1);
    await pumpSocial(t, const ChatsListScreen(asTab: true));
    final first = r.opens;
    expect(first, 1);
    auth.tabIndex.value = AppTabs.home;
    await t.pump();
    expect(r.opens, first);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(r.opens, first);
    auth.tabIndex.value = AppTabs.chats;
    await t.pump();
    expect(r.opens, first + 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(r.opens, first + 2);
    await disposeSocial(t);
  });

  testWidgets('as a tab: leaving the tab (back to Home included) closes an open search and clears its text', (t) async {
    final auth = traveller();
    auth.tabIndex.value = AppTabs.chats;
    rooms(count: 1);
    await pumpSocial(t, const ChatsListScreen(asTab: true));
    await t.tap(find.byTooltip('Search'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Mes');
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip('Close search'), findsOneWidget);
    auth.tabIndex.value = AppTabs.home;
    await t.pumpAndSettle();
    auth.tabIndex.value = AppTabs.chats;
    await t.pumpAndSettle();
    expect(find.byTooltip('Close search'), findsNothing);
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.text('Mes'), findsNothing);
    expect(find.text('Message 0'), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('as a tab: a session teardown never puts the rooms back', (t) async {
    final auth = traveller();
    auth.cleaningUp.value = true;
    await pumpSocial(t, const ChatsListScreen(asTab: true));
    expect(Get.isRegistered<RoomsController>(), isFalse);
    await disposeSocial(t);
  });
}
