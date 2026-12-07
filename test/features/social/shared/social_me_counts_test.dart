import 'dart:async';

import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'social_test_support.dart';

Map<String, dynamic> _json(Map<String, dynamic> extra) {
  final j = socialMeJson(profile: myProfileJson());
  j['counts'] = {...(j['counts'] as Map), ...extra};
  return j;
}

class _CountingApi extends SocialMeApi {
  _CountingApi();

  int calls = 0;

  @override
  Future<BuddyResult<SocialMe>> me() async {
    calls++;
    return BuddyOk(SocialMe.fromJson(_json({'invites': calls})));
  }
}

class _HeldApi extends SocialMeApi {
  int calls = 0;
  final waiting = <Completer<BuddyResult<SocialMe>>>[];

  @override
  Future<BuddyResult<SocialMe>> me() {
    calls++;
    final c = Completer<BuddyResult<SocialMe>>();
    waiting.add(c);
    return c.future;
  }

  void answer(Map<String, dynamic> counts) => waiting.removeAt(0).complete(BuddyOk(SocialMe.fromJson(_json(counts))));
}

void main() {
  tearDown(Get.reset);

  test('fromJson reads the invite, join request and friend request counts', () {
    final me = SocialMe.fromJson(_json({'invites': 2, 'joinRequests': 3, 'friendRequests': 4}));
    expect(me.counts.invites, 2);
    expect(me.counts.joinRequests, 3);
    expect(me.counts.friendRequests, 4);
  });

  test('missing or null values fall back to 0', () {
    final missing = SocialMe.fromJson(_json({}));
    expect(missing.counts.invites, 0);
    expect(missing.counts.joinRequests, 0);
    final empty = SocialMe.fromJson(_json({'invites': null, 'joinRequests': null}));
    expect(empty.counts.invites, 0);
    expect(empty.counts.joinRequests, 0);
  });

  test('copyWith keeps the counts', () {
    final me = SocialMe.fromJson(_json({'invites': 4, 'joinRequests': 5}));
    final next = me.copyWith(chatUnread: ChatUnread.zero, guidelinesAccepted: true);
    expect(next.counts.invites, 4);
    expect(next.counts.joinRequests, 5);
  });

  group('refreshOnShow', () {
    var now = DateTime(2026, 12, 7, 10);

    test('calls made while one is running make one request, and none again within the gap', () async {
      final api = _HeldApi();
      final c = SocialMeController(api: api, clock: () => now);
      final first = c.load();
      await c.refreshOnShow();
      expect(api.waiting.length, 1, reason: 'nothing loaded yet: the running load owns it');
      api.answer({'profileViews': 1});
      await first;
      await c.refreshOnShow();
      expect(api.calls, 1);

      now = now.add(SocialMeController.showRefreshGap);
      final a = c.refreshOnShow();
      final b = c.refreshOnShow();
      final d = c.refreshOnShow();
      expect(api.calls, 2);
      api.answer({'profileViews': 4});
      await Future.wait([a, b, d]);
      expect(c.counts.profileViews, 4);
    });

    test('the views page count wins over an answer that was already on its way', () async {
      final api = _HeldApi();
      final c = SocialMeController(api: api, clock: () => now);
      final first = c.load();
      api.answer({'profileViews': 2, 'friends': 3, 'joinedEvents': 5});
      await first;

      final stale = c.refreshQuiet();
      c.applyProfileViews(9);
      expect((c.counts.profileViews, c.counts.friends, c.counts.joinedEvents), (9, 3, 5));
      api.answer({'profileViews': 2, 'friends': 4});
      await stale;
      expect((c.counts.profileViews, c.counts.friends), (9, 4));

      final next = c.refreshQuiet();
      api.answer({'profileViews': 11});
      await next;
      expect(c.counts.profileViews, 11, reason: 'a later answer is newer than the page');
    });
  });

  test('a tripInvites hub scope reloads the shared trips list', () {
    final before = BuddyLive.sharedTrips.value;
    SocialLive.onScope('tripInvites');
    expect(BuddyLive.sharedTrips.value, before + 1);
  });

  testWidgets('a sharedTrips bump reloads me once after the debounce', (t) async {
    final api = _CountingApi();
    final c = Get.put(SocialMeController(api: api));
    await t.pump();
    expect(api.calls, 1);
    BuddyLive.sharedTrips.value++;
    await t.pump(const Duration(milliseconds: 300));
    BuddyLive.sharedTrips.value++;
    await t.pump(SocialMeController.sharedTripsDebounce - const Duration(milliseconds: 1));
    expect(api.calls, 1);
    await t.pump(const Duration(milliseconds: 1));
    await t.pump();
    expect(api.calls, 2);
    expect(c.me.value?.counts.invites, 2);
  });

  testWidgets('no reload runs after the controller closes', (t) async {
    final api = _CountingApi();
    Get.put(SocialMeController(api: api));
    await t.pump();
    BuddyLive.sharedTrips.value++;
    await t.pump(const Duration(milliseconds: 100));
    Get.delete<SocialMeController>();
    await t.pump(const Duration(seconds: 2));
    expect(api.calls, 1);
  });
}
