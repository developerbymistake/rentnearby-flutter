import 'dart:async';

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/features/friends/friend_state_store.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/friends/widgets/friend_limit_sheet.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/pill_buttons_3d.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';
import 'friends_test_kit.dart';

const _id = '33333333-3333-4333-8333-333333333333';

Widget _host({FriendState state = FriendState.none, bool twice = false, bool compact = false,
  bool round = false,
}) => Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FriendButton(userId: _id, state: state, name: 'Kabir Joshi', compact: compact,
          round: round,
        ),
          if (twice) FriendButton(key: const ValueKey('second'), userId: _id, state: state, name: 'Kabir Joshi', compact: true),
        ]),
      ),
    );

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  testWidgets(
    'N-41: the round form is icon only (58 dp), keeps the label for screen readers and taps like the pill',
    (t) async {
      final tr = installFriends();
      tr.when(
        'POST',
        OutingPaths.friendRequests,
        (_) => envelope(sample('friend_request_created.json')),
      );
      await pumpSocial(t, _host(round: true));
      expect(find.text(FriendsStrings.addFriend), findsNothing);
      expect(t.getSize(find.byKey(FriendButton.addKey)).width, DS.s(58));
      expect(find.bySemanticsLabel(FriendsStrings.addFriend), findsOneWidget);
      await t.tap(find.byKey(FriendButton.addKey));
      await settle(t);
      expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets('N-41: round Request pending is not tappable', (t) async {
    await pumpSocial(
      t,
      _host(
        round: true,
        state: const FriendState(
          state: FriendStateKind.requested,
          requestId: 'r1',
        ),
      ),
    );
    expect(t.getSize(find.byKey(FriendButton.pendingKey)).width, DS.s(58));
    expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
  });

  test('labels of the states (P4a-P4c, received)', () {
    expect(FriendButton.labelOf(FriendStateKind.none), FriendsStrings.addFriend);
    expect(FriendButton.labelOf(FriendStateKind.requested), FriendsStrings.requestPending);
    expect(FriendButton.labelOf(FriendStateKind.received), FriendsStrings.accept);
    expect(FriendButton.labelOf(FriendStateKind.friends), FriendsStrings.message);
    expect(FriendButton.labelOf(FriendStateKind.cooldown), FriendsStrings.addFriend);
  });

  testWidgets('self shows nothing', (t) async {
    installFriends();
    await pumpSocial(t, _host(state: const FriendState(state: FriendStateKind.self)));
    expect(find.byType(GradientPillButton), findsNothing);
  });

  testWidgets('Add friend flips to Request pending at once, the green toast follows, every button of the person flips', (t) async {
    final tr = installFriends();
    final gate = Completer<void>();
    tr.when('POST', OutingPaths.friendRequests, (_) async {
      await gate.future;
      return envelope(sample('friend_request_created.json'));
    });
    await pumpSocial(t, _host(twice: true));
    expect(find.text(FriendsStrings.addFriend), findsNWidgets(2));
    await t.tap(find.byKey(FriendButton.addKey).first);
    await t.pump();
    expect(find.text(FriendsStrings.requestPending), findsNWidgets(2), reason: 'optimistic, both buttons');
    gate.complete();
    await settle(t);
    expect(FriendStateStore.to.of(_id).state, FriendStateKind.requested);
    expect(FriendStateStore.to.of(_id).requestId, isNotNull);
    expect(find.text(FriendsStrings.requestSent), findsOneWidget);
    expect(tr.calls.where((c) => c.method == 'POST').single.body!['source'], 'profile');
    await drain(t);
  });

  testWidgets('one clientRequestId per button across a retry', (t) async {
    final tr = installFriends();
    var n = 0;
    tr.when('POST', OutingPaths.friendRequests, (c) {
      n++;
      if (n == 1) throw refusal(c.path, 500, 'Boom');
      return envelope(sample('friend_request_created.json'));
    });
    await pumpSocial(t, _host());
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(find.text(FriendsStrings.addFriend), findsOneWidget, reason: 'rolled back');
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    final ids = tr.calls.where((c) => c.method == 'POST').map((c) => c.body!['clientRequestId']).toSet();
    expect(ids, hasLength(1));
    await drain(t);
  });

  testWidgets('a 429 FriendDailyLimit rolls back and opens the P7 sheet with the countdown', (t) async {
    final tr = installFriends();
    tr.when('POST', OutingPaths.friendRequests, (c) => throw refusal(c.path, 429, 'FriendDailyLimit', sample('error_FriendDailyLimit.json')['data']));
    await pumpSocial(t, _host());
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(find.text(FriendsStrings.addFriend), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.sheetKey), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.countdownKey), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.plusKey), findsOneWidget, reason: 'canUpgrade = Get Plus');
    await drain(t);
  });

  testWidgets('a 409 FriendWaitingLimit opens the waiting variant', (t) async {
    final tr = installFriends();
    tr.when('POST', OutingPaths.friendRequests, (c) => throw refusal(c.path, 409, 'FriendWaitingLimit', sample('error_FriendWaitingLimit.json')['data']));
    await pumpSocial(t, _host());
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(find.text(FriendsStrings.waitingTitle), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.sentKey), findsOneWidget);
    await drain(t);
  });

  testWidgets('a resend cooldown greys the button and it comes back at availableAt', (t) async {
    final tr = installFriends();
    final at = DateTime.now().toUtc().add(const Duration(seconds: 30));
    tr.when('POST', OutingPaths.friendRequests,
        (c) => throw refusal(c.path, 409, 'FriendResendCooldown', {'availableAt': at.toIso8601String(), 'serverNow': DateTime.now().toUtc().toIso8601String(), 'retryAfterSeconds': 30}));
    await pumpSocial(t, _host());
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(FriendStateStore.to.of(_id).state, FriendStateKind.cooldown);
    expect(find.text(ErrorMessages.limitLine(30)), findsOneWidget);
    await t.pump(const Duration(seconds: 31));
    await t.pump();
    expect(FriendStateStore.to.of(_id).state, FriendStateKind.none);
    await drain(t);
  });

  testWidgets('received = Accept; friends = Message', (t) async {
    final tr = installFriends();
    tr.when('POST', OutingPaths.acceptFriend('r1'), (_) => envelope({'state': 'accepted', 'friend': sample('person_lite.json')}));
    await pumpSocial(t, _host(state: const FriendState(state: FriendStateKind.received, requestId: 'r1')));
    await t.tap(find.byKey(FriendButton.acceptKey));
    await settle(t);
    expect(find.byKey(FriendButton.messageKey), findsOneWidget);
    expect(find.text(FriendsStrings.nowFriends('Kabir')), findsOneWidget);
    await drain(t);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('floating and compact buttons fit at ${sizeLabel(size)} @$scale', (t) async {
        installFriends();
        await pumpAtSize(t, _host(twice: true), size, textScale: scale);
        expect(t.takeException(), isNull);
      });
    }
  }
}
