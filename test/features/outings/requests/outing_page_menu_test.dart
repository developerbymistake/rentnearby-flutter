import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/outing_page_menu.dart';
import 'package:bakhli/features/social/c/chat/chat_mute.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'requests_test_kit.dart';

OutingPage pageOf(String name, [Map<String, Object?> patch = const {}]) => OutingPage.fromJson({...sample(name), ...patch});

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    ChatMute.forgetAll();
  });

  tearDown(Get.reset);

  Widget host(OutingPage p, {VoidCallback? onDeleted, VoidCallback? onLeft}) =>
      SheetHost(open: (c) => OutingPageMenu.show(c, p.card, page: p, repo: kit.reads, join: kit.join, onDeleted: onDeleted, onLeft: onLeft));

  group('OutingMenuRules (C5a / C5b / C5c)', () {
    test('owner: Edit, Members, Delete; Invite link only on a friends or private outing', () {
      final p = pageOf('outing_page_owner.json');
      expect(OutingMenuRules.of(p.card, viewer: p.viewer), [OutingMenuItem.edit, OutingMenuItem.members, OutingMenuItem.delete]);
      final priv = pageOf('outing_page_owner.json', {'visibility': 'private'});
      expect(OutingMenuRules.of(priv.card, viewer: priv.viewer), [OutingMenuItem.edit, OutingMenuItem.members, OutingMenuItem.inviteLink, OutingMenuItem.delete]);
    });

    test('member: Members, Leave, Mute chat, Report', () {
      final p = pageOf('outing_page_member.json');
      expect(OutingMenuRules.of(p.card, viewer: p.viewer, hasChat: true), [OutingMenuItem.members, OutingMenuItem.leave, OutingMenuItem.mute, OutingMenuItem.report]);
    });

    test('visitor who asked: Cancel request, Report, Block; without a request: Report, Block', () {
      final r = pageOf('outing_page_visitor_requested.json');
      expect(OutingMenuRules.of(r.card, viewer: r.viewer), [OutingMenuItem.cancelRequest, OutingMenuItem.report, OutingMenuItem.block]);
      final v = pageOf('outing_page_visitor.json');
      expect(OutingMenuRules.of(v.card, viewer: v.viewer), [OutingMenuItem.report, OutingMenuItem.block]);
    });

    test('a locked outing turns Edit and Invite link off for the owner', () {
      final o = pageOf('outing_page_owner.json', {'locked': true}).card;
      expect(OutingMenuRules.enabled(OutingMenuItem.edit, o), isFalse);
      expect(OutingMenuRules.enabled(OutingMenuItem.members, o), isTrue);
      expect(OutingMenuRules.enabled(OutingMenuItem.delete, o), isTrue);
    });
  });

  testWidgets('C5a owner rows', (t) async {
    await pumpRequests(t, host(pageOf('outing_page_owner.json')));
    await openHost(t);
    expect(find.text(OutingStrings.editItem(OutingKind.plan)), findsOneWidget);
    expect(find.text(OutingStrings.members), findsOneWidget);
    expect(find.text(OutingStrings.deleteItem(OutingKind.plan)), findsOneWidget);
  });

  testWidgets('C5d: delete with other travellers shows Remove members first and calls nothing', (t) async {
    await pumpRequests(t, host(pageOf('outing_page_owner.json', {'goingCount': 3})));
    await openHost(t);
    await t.tap(find.text(OutingStrings.deleteItem(OutingKind.plan)));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(OutingStrings.removeMembersFirstTitle), findsOneWidget);
    expect(kit.callsTo('DELETE', OutingPaths.trip(tripId)), isEmpty);
  });

  testWidgets('delete alone: confirm, then DELETE and onDeleted', (t) async {
    var deleted = 0;
    kit.t.when('DELETE', OutingPaths.trip(tripId), (_) => envelope(null));
    await pumpRequests(t, host(pageOf('outing_page_owner.json', {'goingCount': 1}), onDeleted: () => deleted++));
    await openHost(t);
    await t.tap(find.text(OutingStrings.deleteItem(OutingKind.plan)));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(OutingStrings.deleteTitle(OutingKind.plan)), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('outing_menu_delete_confirm')));
    await t.pump(const Duration(milliseconds: 400));
    expect(kit.callsTo('DELETE', OutingPaths.trip(tripId)).length, 1);
    expect(deleted, 1);
  });

  testWidgets('C5b / C5e: Leave asks first, then POST leave and onLeft', (t) async {
    var left = 0;
    kit.t.when('POST', OutingPaths.leave(tripId), (_) => envelope(null));
    await pumpRequests(t, host(pageOf('outing_page_member.json'), onLeft: () => left++));
    await openHost(t);
    expect(find.text(OutingStrings.muteChat), findsOneWidget);
    await t.tap(find.text(OutingStrings.leaveItem(OutingKind.plan)));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(OutingStrings.leaveTitle(OutingKind.plan)), findsOneWidget);
    expect(find.text(OutingStrings.leaveLine), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('outing_menu_leave_confirm')));
    await t.pump(const Duration(milliseconds: 400));
    expect(kit.callsTo('POST', OutingPaths.leave(tripId)).length, 1);
    expect(left, 1);
  });

  testWidgets('Mute chat flips to muted with one PUT', (t) async {
    const room = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
    kit.t.when('PUT', OutingPaths.chatMute(room), (c) => envelope({'roomId': room, 'muted': c.body!['muted']}));
    await pumpRequests(t, host(pageOf('outing_page_member.json')));
    await openHost(t);
    await t.tap(find.text(OutingStrings.muteChat));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(kit.callsTo('PUT', OutingPaths.chatMute(room)).single.body, {'muted': true});
    expect(ChatMute.of(room), isTrue);
    expect(find.text(OutingStrings.notificationsMuted), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('C5c: Cancel request deletes my request', (t) async {
    kit.t.when('DELETE', OutingPaths.myJoinRequest(tripId), (_) => envelope(null));
    await pumpRequests(t, host(pageOf('outing_page_visitor_requested.json')));
    await openHost(t);
    await t.tap(find.text(OutingStrings.cancelRequest));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(kit.callsTo('DELETE', OutingPaths.myJoinRequest(tripId)).length, 1);
    expect(find.text(OutingStrings.requestCancelled), findsOneWidget);
    await drainToasts(t);
  });

  group('ST1 menus at 7 sizes x text 1.0 / 1.3', () {
    for (final s in ['outing_page_owner.json', 'outing_page_member.json', 'outing_page_visitor_requested.json']) {
      testSevenSizes('menu $s', () => host(pageOf(s)), check: (t, size, scale) async {
        await openHost(t);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('goldens', () {
    final frames = {'C5a': 'outing_page_owner.json', 'C5b': 'outing_page_member.json', 'C5c': 'outing_page_visitor_requested.json'};
    for (final f in frames.entries) {
      testWidgets('frame ${f.key}', (t) async {
        await pumpRequests(t, host(pageOf(f.value, {'visibility': 'private'})));
        await openHost(t);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden(f.key)));
      });
    }

    testWidgets('frame C5d', (t) async {
      await pumpRequests(t, host(pageOf('outing_page_owner.json', {'goingCount': 3})));
      await openHost(t);
      await t.tap(find.text(OutingStrings.deleteItem(OutingKind.plan)));
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden('C5d')));
    });

    testWidgets('frame C5e', (t) async {
      await pumpRequests(t, host(pageOf('outing_page_member.json')));
      await openHost(t);
      await t.tap(find.text(OutingStrings.leaveItem(OutingKind.plan)));
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden('C5e')));
    });
  });
}
