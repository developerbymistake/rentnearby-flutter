import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/home/explore_home_body.dart';
import 'package:bakhli/features/explore/home/explore_search_pill.dart';
import 'package:bakhli/features/explore/home/home_stats_card.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/enquiries/my_enquiry_count_controller.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/owner_fakes.dart' as owner;
import '../../social/shared/social_test_support.dart';
import 'explore_home_kit.dart';

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> reload() async {}
}

class _Me extends SocialMeController {
  int quiet = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> refreshQuiet() async => quiet++;
}

class _Enquiries extends MyEnquiryCountController {
  int asks = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> refresh() async => asks++;
}

late _Me _me;
late owner.FakeTabs _tabs;
late _Enquiries _enquiries;

void _register({int requests = 0, int offers = 0}) {
  Get.reset();
  exploreVisited.clear();
  putSeeker();
  Get.delete<TabConfigController>(force: true);
  _tabs = Get.put<TabConfigController>(owner.FakeTabs()) as owner.FakeTabs;
  Get.put<HomeController>(_Home());
  TripCityCatalog.to.seedForTest(const []);
  _me = Get.put<SocialMeController>(_Me()) as _Me;
  _me.me.value = SocialMe(counts: MeCounts(friendRequests: requests));
  _enquiries = Get.put<MyEnquiryCountController>(_Enquiries()) as _Enquiries;
  _enquiries.offers.value = offers;
  putExplore(home: fullHome());
}

final _routes = [OutingRouteNames.friendRequests, AppRoutes.myEnquiries, AppRoutes.jobs, AppRoutes.notifications];

Future<void> _pump(WidgetTester t, {Size size = const Size(392, 1400), double scale = 1.0}) =>
    pumpSocial(t, const Scaffold(extendBody: true, body: HomeScreen()), size: size, textScale: scale, pages: exploreStubPages(_routes));

Finder _in(Key part, Finder f) => find.descendant(of: find.byKey(part), matching: f);

Finder _art(String asset) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset);

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  tearDown(Get.reset);

  testWidgets('right below the search: Requests, Enquiries, Jobs with their 3D icons at the bell size', (t) async {
    _register();
    await _pump(t);
    final card = t.getRect(find.byKey(HomeStatsCard.cardKey));
    expect(card.top, greaterThanOrEqualTo(t.getRect(find.byKey(ExploreSearchPill.pillKey)).bottom));
    expect(card.top - t.getRect(find.byKey(ExploreSearchPill.pillKey)).bottom, lessThan(40));
    expect(card.bottom, lessThan(t.getTopLeft(find.text('Travellers You May Know')).dy));
    for (final (key, label, art) in [
      (HomeStatsCard.requestsKey, 'Requests', ListingArt.friendRequest),
      (HomeStatsCard.enquiriesKey, 'Enquiries', ListingArt.clipboard),
      (HomeStatsCard.jobsKey, 'Jobs', ListingArt.briefcase),
    ]) {
      expect(_in(key, find.text(label)), findsOneWidget);
      expect(_in(key, _art(art)), findsOneWidget);
      expect(t.getSize(_in(key, _art(art))), const Size(HomeStatsCard.iconSize, HomeStatsCard.iconSize));
    }
    expect(find.text('0'), findsNothing);
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('Requests person carries the small navy + mark at its bottom right; the others have none', (t) async {
    _register(requests: 4);
    await _pump(t);
    final plus = find.byKey(HomeStatsCard.requestsPlusKey);
    expect(plus, findsOneWidget);
    expect(_in(HomeStatsCard.requestsKey, plus), findsOneWidget);
    expect(_in(HomeStatsCard.requestsKey, find.byIcon(Icons.add)), findsOneWidget);
    expect(_in(HomeStatsCard.enquiriesKey, find.byIcon(Icons.add)), findsNothing);
    expect(_in(HomeStatsCard.jobsKey, find.byIcon(Icons.add)), findsNothing);
    final icon = t.getRect(_in(HomeStatsCard.requestsKey, _art(ListingArt.friendRequest)));
    final mark = t.getRect(plus);
    expect(mark.center.dx, greaterThan(icon.center.dx));
    expect(mark.center.dy, greaterThan(icon.center.dy));
    expect(mark.overlaps(t.getRect(_in(HomeStatsCard.requestsKey, find.text('4')))), isFalse);
    await drain(t);
  });

  testWidgets('counts are the header red badge on the icon; 99+ above 99; Jobs never has a number', (t) async {
    _register(requests: 2, offers: 120);
    await _pump(t);
    expect(_in(HomeStatsCard.requestsKey, find.text('2')), findsOneWidget);
    expect(_in(HomeStatsCard.enquiriesKey, find.text('99+')), findsOneWidget);
    expect(_in(HomeStatsCard.jobsKey, find.byType(Text)), findsOneWidget);
    final badge = t.getRect(_in(HomeStatsCard.requestsKey, find.text('2')));
    final icon = t.getRect(_in(HomeStatsCard.requestsKey, _art(ListingArt.friendRequest)));
    expect(badge.overlaps(icon), isTrue);
    _me.me.value = const SocialMe(counts: MeCounts(friendRequests: 0));
    _enquiries.offers.value = 3;
    await t.pump();
    expect(_in(HomeStatsCard.requestsKey, find.text('2')), findsNothing);
    expect(_in(HomeStatsCard.enquiriesKey, find.text('3')), findsOneWidget);
    await drain(t);
  });

  testWidgets('a 99+ badge starts where a one-digit badge starts and grows away from the icon', (t) async {
    _register(requests: 2, offers: 120);
    await _pump(t, size: const Size(320, 1400), scale: 1.3);
    Rect badge(Key part, String text) => t.getRect(find.ancestor(of: _in(part, find.text(text)), matching: find.byType(Container)).first);
    final one = t.getRect(_in(HomeStatsCard.requestsKey, _art(ListingArt.friendRequest)));
    final many = t.getRect(_in(HomeStatsCard.enquiriesKey, _art(ListingArt.clipboard)));
    expect(badge(HomeStatsCard.enquiriesKey, '99+').left - many.left, closeTo(badge(HomeStatsCard.requestsKey, '2').left - one.left, 0.5));
    expect(badge(HomeStatsCard.enquiriesKey, '99+').right, lessThanOrEqualTo(t.getRect(find.byKey(HomeStatsCard.cardKey)).right));
    await drain(t);
  });

  testWidgets('jobs browsing off: two parts, back to three when it is on again', (t) async {
    _register();
    _tabs.setOff({AppTabKeys.jobs});
    await _pump(t);
    expect(find.byKey(HomeStatsCard.jobsKey), findsNothing);
    expect(find.byKey(HomeStatsCard.requestsKey), findsOneWidget);
    expect(find.byKey(HomeStatsCard.enquiriesKey), findsOneWidget);
    _tabs.setOff({});
    await t.pump();
    expect(find.byKey(HomeStatsCard.jobsKey), findsOneWidget);
    _tabs.setOff({AppTabKeys.stays});
    await t.pump();
    expect(find.byKey(HomeStatsCard.jobsKey), findsNothing);
    await drain(t);
  });

  for (final (key, route) in [
    (HomeStatsCard.requestsKey, OutingRouteNames.friendRequests),
    (HomeStatsCard.enquiriesKey, AppRoutes.myEnquiries),
    (HomeStatsCard.jobsKey, AppRoutes.jobs),
  ]) {
    testWidgets('a tap on $key opens $route', (t) async {
      _register(requests: 1);
      await _pump(t);
      await t.tap(find.byKey(key));
      await t.pumpAndSettle();
      expect(exploreVisited, [route]);
      expect(Get.currentRoute, route);
      await drain(t);
    });
  }

  testWidgets('sits with the search: both stay while the page scrolls', (t) async {
    _register();
    await _pump(t, size: const Size(392, 800));
    final pill = t.getRect(find.byKey(ExploreSearchPill.pillKey));
    final before = t.getRect(find.byKey(HomeStatsCard.cardKey)).top;
    await t.drag(find.byKey(ExploreHomeBody.scrollKey), const Offset(0, -300));
    await t.pump();
    expect(t.getRect(find.byKey(HomeStatsCard.cardKey)).top, before);
    expect(t.getRect(find.byKey(ExploreSearchPill.pillKey)), pill);
    await drain(t);
  });

  testWidgets('opening Home asks the counts again; other tabs do not', (t) async {
    _register();
    final auth = Get.find<AuthController>();
    auth.tabIndex.value = AppTabs.home;
    await _pump(t);
    expect(_me.quiet, 0);
    expect(_enquiries.asks, 0);
    auth.tabIndex.value = AppTabs.trips;
    await t.pump();
    expect(_me.quiet, 0);
    auth.tabIndex.value = AppTabs.home;
    await t.pump();
    expect(_me.quiet, 1);
    expect(_enquiries.asks, 1);
    await drain(t);
  });

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('no overflow at $width wide, text x$scale, with 99+ badges', (t) async {
        _register(requests: 150, offers: 150);
        await _pump(t, size: Size(width, 1400), scale: scale);
        expect(t.takeException(), isNull);
        expect(t.getRect(find.byKey(HomeStatsCard.cardKey)).right, lessThanOrEqualTo(width));
        await drain(t);
      });
    }
  }
}
