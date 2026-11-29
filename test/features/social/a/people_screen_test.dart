import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/buddy/buddies/data/buddies_api.dart';
import 'package:bakhli/features/buddy/buddies/models/buddy_models.dart';
import 'package:bakhli/features/buddy/buddy_navigation.dart';
import 'package:bakhli/features/buddy/scan/scan_outcome.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/buddy/shared/widgets/segment_tabs.dart';
import 'package:bakhli/features/social/a/people/discover/discover_card.dart';
import 'package:bakhli/features/social/a/people/discover/discover_chips.dart';
import 'package:bakhli/features/social/a/people/discover/discover_view.dart';
import 'package:bakhli/features/social/a/people/people_screen.dart';
import 'package:bakhli/features/social/a/people/people_strings.dart';
import 'package:bakhli/features/social/a/people/scan_to_follow.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/social/shared/social_nav.dart';
import 'package:bakhli/features/social/shared/social_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../shared/social_test_support.dart';

String _tab() => '${(Get.arguments as Map?)?['tab']}';

final _pages = [
  GetPage(name: AppRoutes.people, page: () => Scaffold(body: Text('PEOPLE ${_tab()}'))),
  GetPage(name: AppRoutes.followList, page: () => Scaffold(body: Text('FOLLOW ${_tab()}'))),
  GetPage(name: AppRoutes.closeFriends, page: () => const Scaffold(body: Text('CLOSE FRIENDS'))),
  GetPage(name: AppRoutes.followRequests, page: () => Scaffold(body: Text('REQUESTS ${_tab()}'))),
];

Map<String, dynamic> _discoverJson(String id, String name, Map<String, dynamic> reason, {bool followsMe = false, String? city}) => {
      ...personJson(id, name, city: city, level: 2),
      'followsMe': followsMe,
      'iFollow': false,
      'followRequested': false,
      'isPrivate': false,
      'reason': reason,
    };

SocialFakeServer _server({int requests = 2}) {
  final s = installServer();
  s.on('GET', '/social/discover', {
    'items': [
      _discoverJson('kavya', 'Kavya Sharma', {'kind': 'sameTrip', 'cityName': 'Manali', 'month': 202612}, city: 'Pune'),
      _discoverJson('rohit', 'Rohit Rana', {'kind': 'mutual', 'mutualName': 'Aman', 'mutualCount': 4}),
      _discoverJson('arjun', 'Arjun Negi', {'kind': 'travelledWith', 'cityName': 'Rishikesh'}, followsMe: true),
      _discoverJson('meera', 'Meera Joshi', {'kind': 'newTraveller'}),
    ],
    'nextCursor': null,
  });
  final me = socialMeJson(profile: myProfileJson());
  (me['counts'] as Map<String, dynamic>)['followRequests'] = requests;
  s.on('GET', '/social/me', me);
  Get.put(SocialMeController(), permanent: true);
  return s;
}

class _FindApi extends BuddiesApi {
  _FindApi({this.found = true});

  final bool found;
  final finds = <String>[];

  @override
  Future<BuddyResult<FindResult>> find(String query, {required String source}) async {
    finds.add('$query:$source');
    if (!found) return const BuddyOk(FindResult(found: false));
    return const BuddyOk(FindResult(
        found: true, person: FoundPerson(userId: 'vikram', name: 'Vikram', username: 'Bakhli#29583047', initial: 'V', relation: BuddyRelation.none, followState: 'none')));
  }
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  for (final size in socialSizes) {
    for (final scale in socialScales) {
      testWidgets('Discover only: header icons, three count boxes, three chips, short reason cards ($size, $scale)', (t) async {
        final s = _server();
        await pumpSocial(t, const PeopleScreen(), size: size, textScale: scale, pages: _pages);
        expect(find.byKey(PeopleScreen.searchKey), findsOneWidget);
        expect(find.byKey(PeopleScreen.scanQrKey), findsOneWidget);
        expect(find.byKey(PeopleScreen.requestsKey), findsOneWidget);
        expect(find.descendant(of: find.byKey(PeopleScreen.requestsBadgeKey), matching: find.text('2')), findsOneWidget);
        expect(find.byIcon(Icons.more_vert_rounded), findsNothing, reason: 'no three-dot menu');
        for (final (key, count, label) in [
          (PeopleScreen.followersKey, '128', SocialStringsA.followers),
          (PeopleScreen.followingKey, '41', SocialStringsA.followingTab),
          (PeopleScreen.closeFriendsKey, '6', PeopleStrings.closeFriends),
        ]) {
          expect(find.descendant(of: find.byKey(key), matching: find.text(count)), findsOneWidget);
          expect(find.descendant(of: find.byKey(key), matching: find.text(label)), findsOneWidget);
        }
        final boxes = [PeopleScreen.followersKey, PeopleScreen.followingKey, PeopleScreen.closeFriendsKey].map((k) => t.getRect(find.byKey(k))).toList();
        expect(boxes[1].width, closeTo(boxes[0].width, 0.5));
        expect(boxes[2].width, closeTo(boxes[0].width, 0.5));
        expect(find.byType(SegmentTabs), findsNothing, reason: 'no Followers / Following / My Buddies tabs');
        for (final chip in DiscoverChips.all) {
          expect(find.byKey(DiscoverChipsRow.keyOf(chip)), DiscoverChipsRow.shown.contains(chip) ? findsOneWidget : findsNothing);
        }
        expect(find.byIcon(Icons.lock_rounded), findsOneWidget, reason: 'Near you is Plus');
        expect(find.text(SocialStringsA.travellersForYou), findsOneWidget);
        expect(find.text('Also Manali'), findsOneWidget);
        expect(find.text('4 mutual'), findsOneWidget);
        expect(find.text(SocialStringsA.travelledWithYou), findsOneWidget);
        expect(find.text(PeopleStrings.newTraveller), findsOneWidget);
        expect(find.textContaining('like you'), findsNothing, reason: 'no long reason sentences');
        expect(find.textContaining('Pune'), findsOneWidget);
        expect(find.text(SocialStrings.followBack), findsOneWidget);
        final kavya = t.getRect(find.byKey(DiscoverCard.keyOf('kavya')));
        final rohit = t.getRect(find.byKey(DiscoverCard.keyOf('rohit')));
        expect(rohit.width, closeTo(kavya.width, 0.5));
        expect(rohit.height, closeTo(kavya.height, 0.5), reason: 'cards of one row keep the same size');
        expect(s.calls('GET', '/social/followers'), isEmpty);
        expect(s.calls('GET', '/social/follow-requests'), isEmpty);
        expect(s.calls('GET', '/buddies'), isEmpty);
        await drain(t);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('no badge when there are no follow requests; the button still opens the page', (t) async {
    _server(requests: 0);
    await pumpSocial(t, const PeopleScreen(), pages: _pages);
    expect(find.byKey(PeopleScreen.requestsBadgeKey), findsNothing);
    await t.tap(find.byKey(PeopleScreen.requestsKey));
    await settle(t);
    expect(find.text('REQUESTS ${SocialNav.tabReceived}'), findsOneWidget);
    await drain(t);
  });

  for (final (key, opens) in [
    (PeopleScreen.followersKey, 'FOLLOW ${SocialNav.tabFollowers}'),
    (PeopleScreen.followingKey, 'FOLLOW ${SocialNav.tabFollowing}'),
    (PeopleScreen.closeFriendsKey, 'CLOSE FRIENDS'),
    (PeopleScreen.requestsKey, 'REQUESTS ${SocialNav.tabReceived}'),
  ]) {
    testWidgets('$key opens $opens and the counts reload on return', (t) async {
      final s = _server();
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      final before = s.calls('GET', '/social/me').length;
      await t.tap(find.byKey(key));
      await settle(t);
      expect(find.text(opens), findsOneWidget);
      Get.back();
      await settle(t);
      expect(s.calls('GET', '/social/me').length, greaterThan(before));
      await drain(t);
    });
  }

  testWidgets('Search finds by username and opens the traveller', (t) async {
    _server();
    final api = _FindApi();
    final opened = <String>[];
    var asked = 0;
    final flow = ScanToFollow(
      api: api,
      typeUsername: (_) async {
        asked++;
        return 'bakhli#29583047';
      },
      openTraveller: opened.add,
    );
    await pumpSocial(t, PeopleScreen(scanToFollow: flow), pages: _pages);
    await t.tap(find.byKey(PeopleScreen.searchKey));
    await settle(t);
    expect(asked, 1);
    expect(api.finds, ['Bakhli#29583047:${BuddySource.search}']);
    expect(opened, ['vikram']);
    await drain(t);
  });

  testWidgets('Search: an unknown username says no traveller found', (t) async {
    _server();
    final api = _FindApi(found: false);
    final opened = <String>[];
    await pumpSocial(t, PeopleScreen(scanToFollow: ScanToFollow(api: api, typeUsername: (_) async => 'Bakhli#11112222', openTraveller: opened.add)), pages: _pages);
    await t.tap(find.byKey(PeopleScreen.searchKey));
    await settle(t);
    expect(api.finds, ['Bakhli#11112222:${BuddySource.search}']);
    expect(opened, isEmpty);
    expect(find.text(SocialStringsA.noTravellerFound), findsOneWidget);
    await drain(t);
  });

  testWidgets('Scan QR in the header: a scan opens the traveller profile to follow', (t) async {
    _server();
    final api = _FindApi();
    final opened = <String>[];
    var scans = 0;
    final flow = ScanToFollow(
      api: api,
      scan: () async {
        scans++;
        return const ScanFound('Bakhli#29583047');
      },
      openTraveller: opened.add,
    );
    await pumpSocial(t, PeopleScreen(scanToFollow: flow), pages: _pages);
    final scan = t.getRect(find.byKey(PeopleScreen.scanQrKey));
    final search = t.getRect(find.byKey(PeopleScreen.searchKey));
    expect(scan.center.dy, closeTo(search.center.dy, 1), reason: 'search, scan and requests sit in the header row');
    await t.tap(find.byKey(PeopleScreen.scanQrKey));
    await settle(t);
    expect(scans, 1);
    expect(api.finds, ['Bakhli#29583047:Qr']);
    expect(opened, ['vikram']);
    await drain(t);
  });

  group('entry points', () {
    test('People has no tab argument any more', () {
      expect(const PeopleScreen().scanToFollow, isA<ScanToFollow>());
    });

    testWidgets('openPeople() opens Discover; old list tabs open their own pages', (t) async {
      _server();
      await pumpSocial(
          t,
          Scaffold(
            body: Column(children: [
              TextButton(onPressed: () => SocialNav.openPeople(), child: const Text('DEFAULT')),
              TextButton(onPressed: () => SocialNav.openPeople(tab: 'followers'), child: const Text('OLD FOLLOWERS')),
              TextButton(onPressed: () => SocialNav.openPeople(tab: 'following'), child: const Text('OLD FOLLOWING')),
              TextButton(onPressed: () => SocialNav.openPeople(tab: 'buddies'), child: const Text('OLD BUDDIES')),
              TextButton(onPressed: () => SocialNav.openPeople(tab: 'requests'), child: const Text('OLD REQUESTS')),
              TextButton(onPressed: () => BuddyNavigation.openBuddies(tab: 'requests'), child: const Text('BUDDY REQUESTS')),
            ]),
          ),
          pages: _pages);
      for (final (button, page) in [
        ('DEFAULT', 'PEOPLE discover'),
        ('OLD FOLLOWERS', 'FOLLOW followers'),
        ('OLD FOLLOWING', 'FOLLOW following'),
        ('OLD BUDDIES', 'CLOSE FRIENDS'),
        ('OLD REQUESTS', 'REQUESTS received'),
        ('BUDDY REQUESTS', 'REQUESTS received'),
      ]) {
        await t.tap(find.text(button));
        await settle(t);
        expect(find.text(page), findsOneWidget, reason: button);
        Get.back();
        await settle(t);
      }
      await drain(t);
    });
  });

  group('Discover', () {
    testWidgets('X hides the card', (t) async {
      final s = _server();
      s.on('POST', '/social/discover/hidden/rohit', {});
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      await t.tap(find.byKey(DiscoverCard.hideKeyOf('rohit')));
      await settle(t);
      expect(s.calls('POST', '/social/discover/hidden/rohit'), hasLength(1));
      expect(find.byKey(DiscoverCard.keyOf('rohit')), findsNothing);
      expect(find.byKey(DiscoverCard.keyOf('kavya')), findsOneWidget);
      await drain(t);
    });

    testWidgets('locked Near you shows the Plus card over the For you list, no near call', (t) async {
      final s = _server();
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      await t.tap(find.byKey(DiscoverChipsRow.keyOf(DiscoverChips.near)));
      await settle(t);
      expect(find.byKey(DiscoverSliver.plusCardKey), findsOneWidget);
      expect(find.text(SocialStringsA.nearLockedTitle), findsOneWidget);
      expect(find.text(SocialStringsA.chipForYou.toUpperCase()), findsOneWidget);
      expect(find.byKey(DiscoverCard.keyOf('kavya')), findsOneWidget);
      expect(s.calls('GET', '/social/discover').where((o) => o.queryParameters['chip'] == DiscoverChips.near), isEmpty);
      await drain(t);
    });

    testWidgets('a follow elsewhere does not reload Discover, only the counts', (t) async {
      final s = _server();
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      final before = s.calls('GET', '/social/discover').length;
      final meBefore = s.calls('GET', '/social/me').length;
      SocialLive.followers.value++;
      await settle(t);
      expect(s.calls('GET', '/social/discover'), hasLength(before));
      expect(s.calls('GET', '/social/me').length, greaterThan(meBefore));
      await drain(t);
    });

    testWidgets('a follow made on another screen flips the Discover card, no reload', (t) async {
      final s = _server();
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      final before = s.calls('GET', '/social/discover').length;
      final kavya = find.byKey(DiscoverCard.keyOf('kavya'));
      expect(find.descendant(of: kavya, matching: find.text(SocialStrings.follow)), findsOneWidget);
      SocialLive.followChange.trigger(('kavya', true, false));
      await settle(t);
      expect(find.descendant(of: kavya, matching: find.text(SocialStrings.following)), findsOneWidget);
      SocialLive.followChange.trigger(('kavya', false, false));
      await settle(t);
      expect(find.descendant(of: kavya, matching: find.text(SocialStrings.follow)), findsOneWidget);
      expect(s.calls('GET', '/social/discover'), hasLength(before));
      await drain(t);
    });

    testWidgets('pull to refresh sends refresh=1 and reloads the counts', (t) async {
      final s = _server();
      await pumpSocial(t, const PeopleScreen(), pages: _pages);
      final meBefore = s.calls('GET', '/social/me').length;
      // A 400 px fling never arms the indicator on the 1400 px test surface with bouncing physics; start it directly.
      unawaited(t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show());
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      final calls = s.calls('GET', '/social/discover');
      expect(calls.first.queryParameters['refresh'], isNull);
      expect(calls.where((o) => '${o.queryParameters['refresh']}' == '1'), isNotEmpty);
      expect(s.calls('GET', '/social/me').length, greaterThan(meBefore));
      await drain(t);
    });
  });
}
