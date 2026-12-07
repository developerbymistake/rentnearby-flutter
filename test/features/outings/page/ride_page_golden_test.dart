import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/sections/add_to_trip_card.dart';
import 'package:bakhli/features/outings/page/sections/created_by_card.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart' show settlePhone;
import '../../rides/page/ride_page_kit.dart';
import '../../social/shared/social_test_support.dart' show initSocialTestStorage;
import 'outing_page_test_kit.dart';

// Ride page renders (mock Mode/ride_future_mock.html frames 10 / 10b), looked at against the mock.
void main() {
  late FakeOutingTransport t;

  setUpAll(initSocialTestStorage);

  setUp(() {
    t = FakeOutingTransport();
    HubLink.instance = FakeHub();
    OutingRepository.instance = repoWith(t);
    stubSeams([]);
    TravelFind.allowed = (_) => true;
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });

  tearDown(() {
    TravelFind.reset();
    TripClock.resetClock();
    SocialLive.forgetTrip(tripId);
    Get.reset();
  });

  Future<void> shot(WidgetTester tester, String name, Map<String, dynamic> page, {Key? at, Size size = const Size(392, 800), double scale = 1.0}) async {
    t.when('GET', OutingPaths.trip(tripId), (_) => envelope(page));
    t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
    await pumpAtSize(tester, const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap), size, textScale: scale);
    await tester.pump(const Duration(milliseconds: 50));
    if (at != null) {
      await tester.scrollUntilVisible(find.byKey(at), 200, scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first);
      await Scrollable.ensureVisible(tester.element(find.byKey(at)), alignment: 0.5);
      await tester.pump();
    }
    await settlePhone(tester);
    expect(tester.takeException(), isNull, reason: name);
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('R10 top', (tester) => shot(tester, 'ride_page_top', ridePage()));
  testWidgets('R10b lower part', (tester) => shot(tester, 'ride_page_bottom', ridePage(), at: AddToTripCard.stayKey));
  testWidgets('R10 live with expenses', (tester) => shot(tester, 'ride_page_live', ridePage(top: {'status': 'live'}), at: ExpensesEntryCard.cardKey));
  testWidgets('R10 top 320 at text 1.3', (tester) => shot(tester, 'ride_page_top_320_t13', ridePage(), size: const Size(320, 640), scale: 1.3));

  testWidgets('R10 meet sheet', (tester) async {
    t.when('GET', OutingPaths.trip(tripId), (_) => envelope(ridePage()));
    t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
    await pumpAtSize(tester, const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap), const Size(392, 800));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(OutingFactsCard.placeKey));
    await tester.pumpAndSettle();
    await settlePhone(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/ride_meet_sheet.png'));
  });
}
