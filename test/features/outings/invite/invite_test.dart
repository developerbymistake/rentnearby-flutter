import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/invite/invite_friends_screen.dart';
import 'package:bakhli/features/outings/invite/invite_link_sheet.dart';
import 'package:bakhli/features/outings/invite/invite_preview_screen.dart';
import 'package:bakhli/features/outings/models/outing_join_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/sections/outing_cover.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:bakhli/features/outings/page/states/outing_page_states.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/outings/requests/requests_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../page/outing_page_test_kit.dart' show pageJson;
import '../requests/requests_test_kit.dart';

Map<String, dynamic> candidate(String id, String name, {String state = 'none', int age = 28, String city = 'Dehradun'}) =>
    {'person': person(id, name, age: age, city: city), 'state': state};

const String code = '3f2b8c1e6a7d4e0f9b1c2d3e4f5a6b7c';

const String v3About = 'Going to Nainital. 6 seats for friends. Open to anyone. Let’s share the ride and the costs.';

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
  });

  tearDown(() {
    OutingLimitPrompt.debugReset();
    Get.reset();
  });

  void friends(List<Map<String, dynamic>> items) =>
      kit.t.when('GET', OutingPaths.inviteCandidates(tripId), (_) => envelope({'items': items, 'nextCursor': null}));

  final three = [candidate('k', 'Karan'), candidate('s', 'Sneha', age: 25, city: 'Delhi'), candidate('v', 'Vikram', age: 30, city: 'Haldwani', state: 'invited')];

  Widget friendsScreen() => InviteFriendsScreen(tripId: tripId, repo: kit.reads);

  group('V1 / V1b invite friends', () {
    testWidgets('V1: friends with a round check; the button counts the picks; send posts the ids with one clientRequestId', (t) async {
      friends(three);
      kit.t.when('POST', OutingPaths.invites(tripId), (_) => envelope({'results': const [], 'seatsLeft': 3}));
      await pumpRequests(t, friendsScreen());
      expect(find.text('Karan, 28'), findsOneWidget);
      expect(find.text(OutingStrings.invited), findsOneWidget);
      await t.tap(find.text('Karan, 28'));
      await t.pump();
      expect(find.text(OutingStrings.inviteN(1)), findsOneWidget);
      await t.tap(find.text('Sneha, 25'));
      await t.pump();
      expect(find.text(OutingStrings.inviteN(2)), findsOneWidget);
      await t.tap(find.byKey(InviteFriendsScreen.sendKey));
      await pumpToast(t, const Duration(milliseconds: 900));
      final body = kit.callsTo('POST', OutingPaths.invites(tripId)).single.body!;
      expect(body['userIds'], ['k', 's']);
      expect(body['clientRequestId'], isA<String>());
      expect(find.text(RequestsStrings.invitesSent(2)), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('an invited friend cannot be ticked', (t) async {
      friends(three);
      await pumpRequests(t, friendsScreen());
      await t.tap(find.text('Vikram, 30'));
      await t.pump();
      final label = find.descendant(of: find.byKey(InviteFriendsScreen.sendKey), matching: find.byType(Text));
      expect(t.widget<Text>(label).data, OutingStrings.inviteFriends, reason: 'nothing picked yet: the button carries no count and is off');
      expect(t.widget<GradientPillButton>(find.byKey(InviteFriendsScreen.sendKey)).enabled, isFalse);
    });

    testWidgets('the button counts the real picks: none, one, two', (t) async {
      friends(three);
      await pumpRequests(t, friendsScreen());
      String label() => t.widget<Text>(find.descendant(of: find.byKey(InviteFriendsScreen.sendKey), matching: find.byType(Text))).data!;
      expect(label(), OutingStrings.inviteFriends);
      await t.tap(find.text('Karan, 28'));
      await t.pump();
      expect(label(), OutingStrings.inviteN(1));
      await t.tap(find.text('Sneha, 25'));
      await t.pump();
      expect(label(), OutingStrings.inviteN(2));
      await t.tap(find.text('Karan, 28'));
      await t.tap(find.text('Sneha, 25'));
      await t.pump();
      expect(label(), OutingStrings.inviteFriends);
    });

    testWidgets('UIB-06: two searches keep the field mounted and focused; 0 results show the no-result line', (t) async {
      kit.t.when('GET', OutingPaths.inviteCandidates(tripId), (c) {
        final q = c.params?['q'] as String?;
        return envelope({'items': q == null ? three : const <Map<String, dynamic>>[], 'nextCursor': null});
      });
      await pumpRequests(t, friendsScreen());
      final field = find.descendant(of: find.byKey(InviteFriendsScreen.searchKey), matching: find.byType(EditableText));
      await t.showKeyboard(field);
      final state = t.state<EditableTextState>(field);
      for (final q in ['zz', 'zzz']) {
        t.testTextInput.enterText(q);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.byKey(InviteFriendsScreen.searchKey), findsOneWidget, reason: q);
        expect(t.state<EditableTextState>(field), same(state), reason: 'the same field stays mounted ($q)');
        expect(state.widget.focusNode.hasFocus, isTrue, reason: 'the field keeps focus ($q)');
        expect(find.byKey(InviteFriendsScreen.noResultKey), findsOneWidget, reason: q);
        expect(find.text(OutingStrings.noFriendFound), findsOneWidget, reason: 'one line, never a blank body ($q)');
        expect(find.byType(SkeletonBox), findsNothing, reason: 'a reload after the first load never swaps the body ($q)');
      }
      expect(kit.callsTo('GET', OutingPaths.inviteCandidates(tripId)).map((c) => c.params?['q']).toList(), [null, 'zz', 'zzz']);
      expect(t.testTextInput.isVisible, isTrue);
    });

    testWidgets('V1b: no friends shows one line and Share invite link; no Find travellers (RC-12)', (t) async {
      friends(const []);
      await pumpRequests(t, friendsScreen());
      expect(find.byKey(InviteFriendsScreen.emptyKey), findsOneWidget);
      expect(find.text(OutingStrings.noFriendsToInvite), findsOneWidget);
      expect(find.byType(Art3D), findsNothing);
      expect(find.text(OutingStrings.shareInviteLink), findsOneWidget);
      expect(find.textContaining('Find travellers'), findsNothing);
    });

    testWidgets('30 invites a day refusal shows the toast and keeps the picks', (t) async {
      friends(three);
      kit.t.when('POST', OutingPaths.invites(tripId), (c) => throw refusal(c.path, 429, 'TooManyRequests', {'scope': 'daily', 'retryAfterSeconds': 7200}));
      await pumpRequests(t, friendsScreen());
      await t.tap(find.text('Karan, 28'));
      await t.pump();
      await t.tap(find.byKey(InviteFriendsScreen.sendKey));
      await pumpToast(t, const Duration(milliseconds: 900));
      expect(find.text(OutingStrings.inviteN(1)), findsOneWidget);
      expect(find.text('Limit reached. Try again after 2 hours.'), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('only invited people are counted; the others are named', (t) async {
      friends(three);
      kit.t.when('POST', OutingPaths.invites(tripId), (_) => envelope({
            'results': [
              {'userId': 'k', 'outcome': 'Invited'},
              {'userId': 's', 'outcome': 'NotBuddy'},
            ],
            'seatsLeft': 3,
          }));
      await pumpRequests(t, friendsScreen());
      await t.tap(find.text('Karan, 28'));
      await t.pump();
      await t.tap(find.text('Sneha, 25'));
      await t.pump();
      await t.tap(find.byKey(InviteFriendsScreen.sendKey));
      await pumpToast(t, const Duration(milliseconds: 900));
      expect(find.text(RequestsStrings.inviteSentTo('Karan')), findsOneWidget);
      expect(find.text(RequestsStrings.couldNotInvite('Sneha')), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('KB1: the search keeps the header fixed and the button above the keyboard', (t) async {
      friends(three);
      await pumpRequests(t, friendsScreen());
      await probeKeyboard(
        t,
        header: find.text(OutingStrings.inviteFriends),
        cta: find.byKey(InviteFriendsScreen.sendKey),
        field: find.descendant(of: find.byKey(InviteFriendsScreen.searchKey), matching: find.byType(TextField)),
      );
    });

    testSevenSizes('V1 picker', () {
      friends(three);
      return friendsScreen();
    });
    testSevenSizes('V1b empty', () {
      friends(const []);
      return friendsScreen();
    });
  });

  group('V2 invite link sheet', () {
    Widget host({bool gender = false}) => SheetHost(open: (c) => InviteLinkSheet.show(c, tripId, seats: 6, genderLimited: gender, repo: kit.reads));

    testWidgets('shows the server link without https and only 6 code characters; expiry and uses left', (t) async {
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope(sample('invite_link.json')));
      await pumpRequests(t, host());
      await openHost(t);
      final shown = t.widget<Text>(find.byKey(InviteLinkSheet.linkKey)).data!;
      expect(shown, 'developerbymistake.tech/go/p#3f2b8c…');
      expect(shown.contains(code), isFalse);
      expect(find.text(OutingStrings.linkAnyoneJoin(OutingKind.plan)), findsOneWidget);
      expect(find.text('6 of 6'), findsOneWidget);
    });

    testWidgets('a gender-limited outing says "ask to join"', (t) async {
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope(sample('invite_link.json')));
      await pumpRequests(t, host(gender: true));
      await openHost(t);
      expect(find.text(OutingStrings.linkAnyoneAsk(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('Copy link copies the full url', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope(sample('invite_link.json')));
      await pumpRequests(t, host());
      await openHost(t);
      await t.tap(find.byKey(InviteLinkSheet.copyKey));
      await pumpToast(t);
      expect(copied, InviteLink.fromJson(sample('invite_link.json')).url);
      expect(find.text(OutingStrings.linkCopied), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('Make a new link asks first, then rotates', (t) async {
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope(sample('invite_link.json')));
      kit.t.when('POST', OutingPaths.rotateInviteLink(tripId), (_) => envelope({...sample('invite_link.json'), 'url': 'https://developerbymistake.tech/go/p#ZZZZZZZZZZZZ'}));
      await pumpRequests(t, host());
      await openHost(t);
      await t.tap(find.byKey(InviteLinkSheet.newLinkKey));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(OutingStrings.newLinkTitle), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('invite_link_new_confirm')));
      await t.pump(const Duration(milliseconds: 300));
      expect(kit.callsTo('POST', OutingPaths.rotateInviteLink(tripId)).length, 1);
      expect(t.widget<Text>(find.byKey(InviteLinkSheet.linkKey)).data, 'developerbymistake.tech/go/p#ZZZZZZ…');
    });

    testSevenSizes('V2 sheet', () {
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope(sample('invite_link.json')));
      return host();
    }, check: (t, size, scale) async {
      await openHost(t);
      expect(t.takeException(), isNull);
    });
  });

  group('V3 invite link opened', () {
    Widget preview() => InvitePreviewScreen(code: code, repo: kit.join);

    testWidgets('opening only previews: nothing is redeemed before the button (R-S9)', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview.json')));
      await pumpRequests(t, preview());
      expect(kit.callsTo('POST', OutingPaths.redeemInviteLink), isEmpty);
      expect(find.text(OutingStrings.joinItem(OutingKind.plan)), findsOneWidget);
      expect(find.textContaining(code), findsNothing);
    });

    testWidgets('a gender-limited link: Send request; 202 shows Request sent and Request pending', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview_request_mode.json')));
      kit.t.when('POST', OutingPaths.redeemInviteLink, (_) => envelope(sample('redeem_requested.json')));
      await pumpRequests(t, preview());
      expect(find.text(OutingStrings.sendRequest), findsOneWidget);
      await t.tap(find.byKey(InvitePreviewScreen.buttonKey));
      await pumpToast(t, const Duration(milliseconds: 400));
      final redeem = kit.callsTo('POST', OutingPaths.redeemInviteLink).single.body!;
      expect(redeem['code'], code);
      expect(redeem['clientRequestId'], isA<String>());
      expect(find.text(OutingStrings.requestSent), findsOneWidget);
      expect(find.text(OutingStrings.requestPending), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('join on an open link replaces the preview with the page', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview.json')));
      kit.t.when('POST', OutingPaths.redeemInviteLink, (_) => envelope(sample('redeem_joined.json')));
      await pumpRequests(t, preview(), pages: [GetPage<dynamic>(name: OutingRouteNames.page, page: () => const Scaffold(body: Text('PAGE')))]);
      await t.tap(find.byKey(InvitePreviewScreen.buttonKey));
      await pumpToast(t, const Duration(milliseconds: 400));
      expect(find.text(OutingStrings.youJoined(OutingKind.plan)), findsOneWidget);
      await drainToasts(t);
      expect(find.text('PAGE'), findsOneWidget);
    });

    testWidgets('V3 is the plan page: cover, creator photo, title and facts card, one button at the bottom; no form header', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview.json')));
      await pumpRequests(t, preview());
      final o = InvitePreview.fromJson(pageJson('invite_preview.json')).outing;
      expect(find.byType(OutingCover), findsOneWidget);
      expect(find.byType(CreatorBadge), findsOneWidget);
      expect(find.byType(OutingFactsCard), findsOneWidget);
      expect(find.text(o.title), findsOneWidget);
      expect(find.text(OutingStrings.inviteLink), findsNothing, reason: 'no form-style "Invite link" header');
      expect(find.byKey(InvitePreviewScreen.buttonKey), findsOneWidget);
      expect(t.getRect(find.byKey(InvitePreviewScreen.buttonKey)).top, greaterThan(t.getRect(find.byType(OutingFactsCard)).top), reason: 'the button floats at the bottom of the page');
      expect(kit.callsTo('POST', OutingPaths.redeemInviteLink), isEmpty);
    });

    testWidgets('V3 shows the Details card of the plan page from about, and redeems nothing (UIB3-05)', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope({...pageJson('invite_preview.json'), 'about': v3About}));
      await pumpRequests(t, preview());
      expect(find.byType(OutingDetailsCard), findsOneWidget);
      expect(find.text(v3About), findsOneWidget);
      expect(t.getRect(find.byType(OutingDetailsCard)).top, greaterThan(t.getRect(find.byType(OutingFactsCard)).bottom - 0.5), reason: 'Details sits under the facts, as on the plan page');
      expect(kit.callsTo('POST', OutingPaths.redeemInviteLink), isEmpty);
    });

    testWidgets('V3 with an empty about keeps the Details card with one line', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope({...pageJson('invite_preview.json'), 'about': '  '}));
      await pumpRequests(t, preview());
      expect(find.byType(OutingFactsCard), findsOneWidget);
      expect(find.byType(OutingDetailsCard), findsOneWidget);
      expect(find.text(OutingStrings.noDetails), findsOneWidget);
    });

    testWidgets('a wrong, used-up or rotated code is the one not-available screen (X1): locked art and Back', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (c) => throw refusal(c.path, 404, 'TripNotFound'));
      await pumpRequests(t, preview());
      expect(find.byKey(InvitePreviewScreen.notAvailableKey), findsOneWidget);
      expect(find.byType(OutingNotAvailable), findsOneWidget);
      expect(find.text(OutingStrings.back), findsOneWidget);
      expect(find.byKey(InvitePreviewScreen.buttonKey), findsNothing);
      expect(kit.callsTo('POST', OutingPaths.redeemInviteLink), isEmpty);
    });

    testWidgets('cannot redeem (gender): grey Cannot join with the reason line', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview_cannot.json')));
      await pumpRequests(t, preview());
      expect(find.text(OutingStrings.cannotJoin), findsOneWidget);
      expect(find.text(OutingStrings.genderOnly(OutingKind.plan, JoinGender.women)), findsOneWidget);
    });

    testSevenSizes('V3 preview', () {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope(pageJson('invite_preview.json')));
      return preview();
    });
  });

  group('goldens', () {
    testWidgets('frame V1', (t) async {
      friends(three);
      await pumpRequests(t, friendsScreen());
      await t.tap(find.text('Karan, 28'));
      await t.pump();
      final field = t.widget<TextField>(find.descendant(of: find.byKey(InviteFriendsScreen.searchKey), matching: find.byType(TextField)));
      for (final b in [field.decoration!.border, field.decoration!.enabledBorder, field.decoration!.focusedBorder, field.decoration!.disabledBorder]) {
        expect(b, InputBorder.none, reason: 'one pill: the theme outline never draws inside it');
      }
      await expectLater(find.byType(InviteFriendsScreen), matchesGoldenFile(golden('V1')));
    });

    testWidgets('frame V1b', (t) async {
      friends(const []);
      await pumpRequests(t, friendsScreen());
      await expectLater(find.byType(InviteFriendsScreen), matchesGoldenFile(golden('V1b')));
    });

    testWidgets('frame V2', (t) async {
      // The sheet prints days left from today, so the sample's fixed date would change the picture.
      final expiry = DateTime.now().toUtc().add(const Duration(days: 6, hours: -1)).toIso8601String();
      kit.t.when('GET', OutingPaths.inviteLink(tripId), (_) => envelope({...sample('invite_link.json'), 'expiresAt': expiry}));
      await pumpRequests(t, SheetHost(open: (c) => InviteLinkSheet.show(c, tripId, seats: 6, repo: kit.reads)));
      await openHost(t);
      await expectLater(find.byKey(InviteLinkSheet.sheetKey), matchesGoldenFile(golden('V2')));
    });

    testWidgets('frame V3', (t) async {
      kit.t.when('POST', OutingPaths.previewInviteLink, (_) => envelope({...pageJson('invite_preview.json'), 'about': v3About}));
      await pumpRequests(t, InvitePreviewScreen(code: code, repo: kit.join));
      await precacheArt(t);
      await expectLater(find.byType(InvitePreviewScreen), matchesGoldenFile(golden('V3')));
    });
  });
}
