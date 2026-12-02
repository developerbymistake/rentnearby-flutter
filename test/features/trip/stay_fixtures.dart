import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/trip/controllers/trip_enquiry_controller.dart';
import 'package:bakhli/features/trip/controllers/trip_supply_controller.dart';
import 'package:bakhli/features/trip/data/trip_enquiry_repository.dart';
import 'package:bakhli/features/trip/models/trip_enquiry_model.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../outings/data/fake_outing_transport.dart';

const String stayTripId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

Map<String, dynamic> ownerPage([Map<String, dynamic> change = const {}]) => {
      ...jsonDecode(File('test/contract_samples/outings/outing_page_owner.json').readAsStringSync()) as Map<String, dynamic>,
      ...change,
    };

Map<String, dynamic> stayRow(String id, String name, double lat, double lng, {int price = 1800, String type = 'Homestay'}) => {
      'id': id,
      'name': name,
      'stayTypeName': type,
      'latitude': lat,
      'longitude': lng,
      'minPricePerNight': price,
      'distanceKm': 1.2,
      'isActive': true,
      'cityName': 'Nainital',
    };

final List<Map<String, dynamic>> twoStays = [
  stayRow('s1', 'Lake View Homestay', 29.3870, 79.4590),
  stayRow('s2', 'Hotel Naini Palace', 29.3990, 79.4700, price: 2400, type: 'Hotel'),
];

class FakeTripEnquiries extends TripEnquiryRepository {
  FakeTripEnquiries({this.rows = const []});

  final List<TripEnquiryModel> rows;
  final List<Map<String, Object?>> created = [];

  @override
  Future<MyEnquiryPage> mine({required String bucket, String? cursor, bool counts = true, int pageSize = 20}) async =>
      MyEnquiryPage(items: bucket == 'waiting' ? rows : const [], hasMore: false);

  @override
  Future<TripEnquiryBatch> create(String tripId,
      {required DateTime checkIn, required DateTime checkOut, required List<String> stayIds, String? clientRequestId, String stepKey = TripEnquiryRepository.stayStepKey}) async {
    created.add({'tripId': tripId, 'checkIn': checkIn, 'checkOut': checkOut, 'stayIds': stayIds, 'clientRequestId': clientRequestId});
    return const TripEnquiryBatch(items: [], skipped: [], veryShortNotice: false);
  }
}

/// Owner page (Dec 12 - Dec 14, 2 adults) and its places; stays from [stays]; today Dec 2 IST.
FakeOutingTransport setUpStayWorld({List<Map<String, dynamic>>? stays, Map<String, dynamic> page = const {}, bool places = true, FakeTripEnquiries? enquiries}) {
  Get.testMode = true;
  addTearDown(Get.reset);
  TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  addTearDown(TripClock.resetClock);
  final t = FakeOutingTransport()
    ..when('GET', '/trips/$stayTripId', (_) => envelope(ownerPage(page)))
    ..when('GET', '/trips/$stayTripId/places', (_) => envelope(places ? sample('outing_places.json') : {'version': 0, 'items': <Object>[]}));
  OutingRepository.instance = OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'u1'));
  TripSupplyController.fetchNearby = (_) async => {
        'data': {'items': stays ?? twoStays},
      };
  Get.put(TripEnquiryController(repo: enquiries ?? FakeTripEnquiries()), permanent: true);
  Get.put(TripSupplyController(), permanent: true);
  return t;
}
