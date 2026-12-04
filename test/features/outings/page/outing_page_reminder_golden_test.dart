import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/sections/add_to_trip_card.dart';
import 'package:bakhli/features/outings/page/sections/created_by_card.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart' show settlePhone;
import '../../social/shared/social_test_support.dart' show initSocialTestStorage;
import 'outing_page_test_kit.dart';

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

  Future<void> frame(WidgetTester tester, String name, String sample, Map<String, dynamic> member, {Map<String, dynamic> top = const {}, required Key at, Size size = const Size(392, 780), double textScale = 1.0}) async {
    final base = pageJson(sample, top);
    final own = (base['member'] as Map<String, dynamic>?) ?? const {'chatRoomId': 'r1', 'placesCount': 0, 'placesVersion': 0, 'hidden': false};
    t.when('GET', OutingPaths.trip(tripId), (_) => envelope({...base, 'member': {...own, ...member}}));
    t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
    await pumpAtSize(tester, const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap), size, textScale: textScale);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.scrollUntilVisible(find.byKey(at), 200, scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first);
    await Scrollable.ensureVisible(tester.element(find.byKey(at)), alignment: 0.5);
    await tester.pump();
    // The row art is decoded off the test clock.
    await settlePhone(tester);
    expect(tester.takeException(), isNull, reason: name);
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$name.png'));
  }

  const show = {'arrange': {'show': true}};
  Map<String, dynamic> money(String state, int amount, int people, String? name) =>
      {'money': {'state': state, 'amount': amount, 'people': people, 'name': ?name, 'frozen': false, 'canAdd': false}};

  testWidgets('A owner add card', (tester) => frame(tester, 'triprem_owner_add', 'outing_page_owner.json', {'arrange': {'show': true, 'canRequestTaxi': true}}, at: AddToTripCard.taxiKey));
  testWidgets('B member add card', (tester) => frame(tester, 'triprem_member_add', 'outing_page_member.json', show, at: AddToTripCard.taxiKey));
  testWidgets('B member running', (tester) => frame(tester, 'triprem_member_live', 'outing_page_member.json', show, top: {'status': 'live'}, at: ExpensesEntryCard.cardKey));
  testWidgets('E owe', (tester) => frame(tester, 'triprem_ended_owe', 'outing_page_completed_member.json', money('owe', 450, 1, 'Aman'), at: ExpensesEntryCard.cardKey));
  testWidgets('E owed', (tester) => frame(tester, 'triprem_ended_get', 'outing_page_completed_member.json', money('owed', 900, 2, null), at: ExpensesEntryCard.cardKey));
  testWidgets('E waiting', (tester) => frame(tester, 'triprem_ended_waiting', 'outing_page_completed_member.json', money('waiting', 0, 0, null), at: ExpensesEntryCard.cardKey));
  testWidgets('E settled', (tester) => frame(tester, 'triprem_ended_done', 'outing_page_completed_member.json', money('settled', 0, 0, null), at: ExpensesEntryCard.cardKey));

  const eventMember = {'myState': 'member', 'viewer': {'role': 'member'}};
  testWidgets('C event owner add card', (tester) => frame(tester, 'triprem_event_owner_add', 'outing_page_event_visitor.json', {'arrange': {'show': true, 'canRequestTaxi': true}}, top: {'myState': 'owner', 'viewer': {'role': 'owner'}}, at: AddToTripCard.taxiKey));
  testWidgets('C2 event member add card', (tester) => frame(tester, 'triprem_event_member_add', 'outing_page_event_visitor.json', show, top: eventMember, at: AddToTripCard.taxiKey));

  for (final v in const [(Size(320, 640), 1.0, '320'), (Size(392, 780), 1.3, 't13')]) {
    testWidgets('B member add card ${v.$3}', (tester) => frame(tester, 'triprem_member_add_${v.$3}', 'outing_page_member.json', show, at: AddToTripCard.taxiKey, size: v.$1, textScale: v.$2));
    testWidgets('E waiting ${v.$3}', (tester) => frame(tester, 'triprem_ended_waiting_${v.$3}', 'outing_page_completed_member.json', money('waiting', 0, 0, null), at: ExpensesEntryCard.cardKey, size: v.$1, textScale: v.$2));
    testWidgets('E owe ${v.$3}', (tester) => frame(tester, 'triprem_ended_owe_${v.$3}', 'outing_page_completed_member.json', money('owe', 450, 1, 'Aman'), at: ExpensesEntryCard.cardKey, size: v.$1, textScale: v.$2));
  }
}
