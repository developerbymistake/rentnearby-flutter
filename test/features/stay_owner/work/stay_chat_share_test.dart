import 'package:bakhli/features/stay/enquiries/stay_enquiry_actions.dart';
import 'package:bakhli/features/trip/models/trip_enquiry_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../journeys/fake_api.dart' show FakeRoute, installFakeApi;
import 'stay_work_fixtures.dart';

TripEnquiryModel _confirmed({String? phone = '9876543210'}) => TripEnquiryModel.fromJson(enquiryJson(
      id: 'e4',
      name: 'Rohit Verma',
      status: 'ConfirmedByBoth',
      display: 'confirmedByBoth',
      checkIn: '2026-11-27',
      checkOut: '2026-11-29',
      adults: 2,
      phone: phone,
      expiresIn: null,
      acceptedOffer: offerJson(id: 'acc', perNight: 3600),
      agreedTotal: 7200,
      confirmedAt: iso(DateTime(2026, 11, 21, 9)),
    ));

void main() {
  tearDown(tearDownWork);

  testWidgets('o_st_40 share posts share-details, no chat message, no chat opens', (t) async {
    setUpEnquiries(const {});
    final api = installFakeApi([
      FakeRoute.value('POST', '/trips/enquiries/{id}/share-details', enquiryJson(id: 'e4', name: 'Rohit Verma', status: 'ConfirmedByBoth', display: 'confirmedByBoth')),
    ]);
    final ok = await t.runAsync(() => StayEnquiryActions.sendShareCard(_confirmed()));
    expect(ok, isTrue);
    expect(api.calls('POST', '/trips/enquiries/e4/share-details'), hasLength(1));
    expect(api.seen.where((o) => o.path.startsWith('/chat/')), isEmpty);
    expect(Get.currentRoute, isNot(contains('chat')));
  });
}
