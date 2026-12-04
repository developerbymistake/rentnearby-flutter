import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/next_up/next_up_controller.dart';
import 'package:bakhli/features/explore/next_up/next_up_rail.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../../social/shared/social_test_support.dart' show drain, initSocialTestStorage, putSeeker, settle;
import '../goldens/explore_golden_kit.dart';
import 'next_up_kit.dart';

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> reload() async {}
}

Map<String, dynamic> _owner({int days = 15, Map<String, dynamic> more = const {}}) => itemJson(daysLeft: days, more: {'canRequestTaxi': true, ...more});

const _eventTitle = 'Sunset at the boat club';

Map<String, dynamic> _booked() => part('booked', source: 'request', request: requestId, name: 'Rakesh Singh');

final Map<String, List<Map<String, dynamic>>> _frames = {
  'TR_A2': [_owner(more: {'stay': part('none'), 'taxi': part('none'), 'joinRequests': 2})],
  'TR_A3': [_owner(days: 7, more: {'stay': part('none'), 'taxi': _booked()})],
  'TR_A4': [_owner(days: 3, more: {'stay': part('asked', source: 'enquiry'), 'taxi': _booked()})],
  'TR_A5': [itemJson(phase: 'running')],
  'TR_B2': [itemJson(role: 'member')],
  'TR_B4': [itemJson(role: 'member', phase: 'running')],
  'TR_C2': [itemJson(kind: 'event', title: _eventTitle, more: {'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 2})],
  'TR_C3': [itemJson(kind: 'event', title: _eventTitle, phase: 'running', goingCount: 4, more: {'taxi': _booked()})],
  'TR_C2J': [itemJson(kind: 'event', role: 'member', title: _eventTitle, goingCount: 4)],
  'TR_D': [
    _owner(days: 3, more: {'stay': part('asked', source: 'enquiry'), 'taxi': _booked()}),
    itemJson(tripId: 'd2', kind: 'event', title: _eventTitle, daysLeft: 6, more: {'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 2}),
    itemJson(tripId: 'd3', title: 'Manali road trip', daysLeft: 12, more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true}),
  ],
  'TR_E1': [itemJson(phase: 'ended', more: {'money': money('owe', name: 'Aman')})],
  'TR_E2': [itemJson(phase: 'ended', more: {'money': money('owed', amount: 900, people: 2)})],
  'TR_SMALL': [_owner(days: 5, more: {'stay': part('booked'), 'taxi': _booked()})],
};

void main() {
  late ExploreRepoKit kit;

  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  setUp(() {
    Get.reset();
    kit = ExploreRepoKit();
    OutingRepository.instance = kit.repo;
    TripClock.clockUtc = nextUpNow;
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  for (final f in _frames.entries) {
    for (final s in scrollSizes) {
      testWidgets('${f.key} at $s', (t) async {
        putSeeker();
        Get.put<HomeController>(_Home());
        TripCityCatalog.to.seedForTest(const []);
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(clean(exploreHomeJson())));
        kit.transport.when('GET', nextUpPath, (_) => envelope(feedJson(f.value)));
        Get.put(NextUpController(repository: kit.repo, clock: nextUpNow, userIdOf: () => kit.user, tabs: () => (stays: true, taxi: true)));
        Get.put<ExploreHomeController>(ExploreHomeController(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user));
        await pumpPhone(t, const Scaffold(extendBody: true, body: HomeScreen()), size: s.size, textScale: s.text, toastHost: true);
        await settle(t);
        expect(find.byKey(NextUpRail.railKey), findsOneWidget);
        await frameShot(t, 'goldens/${f.key}', s);
        if (f.value.length > 1) {
          final rail = find.descendant(of: find.byKey(NextUpRail.railKey), matching: find.byType(SingleChildScrollView));
          for (var i = 2; i <= f.value.length; i++) {
            await t.drag(rail, Offset(-s.size.width * 0.7, 0));
            await settle(t);
            await frameShot(t, 'goldens/${f.key}', s, extra: 'card$i');
          }
        }
        await drain(t);
      });
    }
  }

  testWidgets('TR_E3 nothing to show at 392', (t) async {
    putSeeker();
    Get.put<HomeController>(_Home());
    TripCityCatalog.to.seedForTest(const []);
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(clean(exploreHomeJson())));
    kit.transport.when('GET', nextUpPath, (_) => envelope(feedJson(const [])));
    Get.put(NextUpController(repository: kit.repo, clock: nextUpNow, userIdOf: () => kit.user, tabs: () => (stays: true, taxi: true)));
    Get.put<ExploreHomeController>(ExploreHomeController(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user));
    await pumpPhone(t, const Scaffold(extendBody: true, body: HomeScreen()), size: phone392.size, toastHost: true);
    await settle(t);
    expect(find.byKey(NextUpRail.railKey), findsNothing);
    await frameShot(t, 'goldens/TR_E3', phone392);
    await drain(t);
  });

  testWidgets('the card stands even when the explore answer failed', (t) async {
    putSeeker();
    Get.put<HomeController>(_Home());
    TripCityCatalog.to.seedForTest(const []);
    kit.transport.when('GET', OutingPaths.explore, (_) => throw refusal(OutingPaths.explore, 500, 'ServerError'));
    kit.transport.when('GET', nextUpPath, (_) => envelope(feedJson(_frames['TR_B2']!)));
    Get.put(NextUpController(repository: kit.repo, clock: nextUpNow, userIdOf: () => kit.user, tabs: () => (stays: true, taxi: true)));
    Get.put<ExploreHomeController>(ExploreHomeController(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user));
    await pumpPhone(t, const Scaffold(extendBody: true, body: HomeScreen()), toastHost: true);
    await settle(t);
    await t.pump(const Duration(seconds: 10));
    await settle(t);
    expect(find.byKey(NextUpRail.railKey), findsOneWidget);
    await drain(t);
  });
}
