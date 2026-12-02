import 'dart:async';
import 'dart:math';

import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:flutter_test/flutter_test.dart';

const _trip = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _window = Duration(seconds: 5);

void main() {
  var meCalls = 0;

  setUp(() {
    SocialLive.reset();
    SocialLive.random = Random(1);
    meCalls = 0;
    SocialLive.meRefresher = () async => meCalls++;
  });

  tearDown(() {
    SocialLive.reset();
    SocialLive.meRefresher = null;
  });

  testWidgets('a page hint refetches that page only and never calls /social/me', (tester) async {
    final page = SocialLive.trip(_trip, PlanScopes.page);
    final before = page.value;
    SocialLive.onPlanChangedEvent([
      {'tripId': _trip, 'scope': 'page'},
    ]);
    SocialLive.onPlanChanged(const PlanChanged(tripId: _trip, scope: PlanScopes.places));
    await tester.pump(_window);
    expect(page.value, before + 1);
    expect(SocialLive.trip(_trip, PlanScopes.places).value, 1);
    expect(meCalls, 0);
  });

  testWidgets('hints inside the debounce window coalesce into one refetch (2 s + random 0-2 s)', (tester) async {
    final page = SocialLive.trip(_trip, PlanScopes.members);
    for (var i = 0; i < 10; i++) {
      SocialLive.onPlanChanged(const PlanChanged(tripId: _trip, scope: PlanScopes.members));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(page.value, 0, reason: 'trailing: nothing before the burst ends');
    await tester.pump(_window);
    expect(page.value, 1);
  });

  testWidgets('a friends hint refreshes /social/me once and bumps the friends list signal and BuddyLive', (tester) async {
    final friends = SocialLive.friends.value;
    final buddies = BuddyLive.buddies.value;
    SocialLive.onPlanChangedEvent([
      {'tripId': null, 'scope': 'friends'},
    ]);
    SocialLive.onPlanChanged(const PlanChanged(scope: PlanScopes.limits));
    await tester.pump(_window);
    expect(meCalls, 1, reason: 'limits and friends share one /social/me refetch');
    expect(SocialLive.friends.value, friends + 1);
    expect(BuddyLive.buddies.value, buddies + 1);
  });

  testWidgets('dirty flag: the trailing hint during a load triggers one more refetch', (tester) async {
    final first = Completer<void>();
    var calls = 0;
    SocialLive.meRefresher = () async {
      calls++;
      if (calls == 1) await first.future;
    };
    SocialLive.onPlanChanged(const PlanChanged(scope: PlanScopes.limits));
    await tester.pump(_window);
    expect(calls, 1);
    SocialLive.onPlanChanged(const PlanChanged(scope: PlanScopes.friendRequests));
    await tester.pump(_window);
    expect(calls, 1);
    first.complete();
    await tester.pump();
    await tester.pump();
    expect(calls, 2);
  });

  for (final scope in [PlanScopes.members, PlanScopes.page]) {
    testWidgets('SEC-14: a $scope hint drops the disk page snapshot of that trip, other trips keep theirs', (tester) async {
      final saved = OutingCache.instance;
      addTearDown(() => OutingCache.instance = saved);
      final cache = OutingCache.instance = OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1');
      const other = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
      await tester.runAsync(() async {
        await cache.savePage(_trip, {'card': {'tripId': _trip}});
        await cache.savePage(other, {'card': {'tripId': other}});
      });
      SocialLive.onPlanChanged(PlanChanged(tripId: _trip, scope: scope));
      await tester.pump(_window);
      await tester.runAsync(() async {
        expect(await cache.readPage(_trip), isNull);
        expect(await cache.readPage(other), isNotNull);
      });
    });
  }

  testWidgets('a places hint keeps the disk page snapshot', (tester) async {
    final saved = OutingCache.instance;
    addTearDown(() => OutingCache.instance = saved);
    final cache = OutingCache.instance = OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1');
    await tester.runAsync(() => cache.savePage(_trip, {'card': {'tripId': _trip}}));
    SocialLive.onPlanChanged(const PlanChanged(tripId: _trip, scope: PlanScopes.places));
    await tester.pump(_window);
    await tester.runAsync(() async => expect(await cache.readPage(_trip), isNotNull));
  });

  testWidgets('a hint without a trip id for a trip scope is ignored', (tester) async {
    SocialLive.onPlanChanged(const PlanChanged(scope: PlanScopes.page));
    await tester.pump(_window);
    expect(meCalls, 0);
  });
}
