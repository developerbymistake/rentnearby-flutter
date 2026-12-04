import 'package:bakhli/features/explore/next_up/next_up_models.dart';
import 'package:bakhli/features/explore/next_up/next_up_repository.dart';

import '../home/explore_home_kit.dart';

export '../home/explore_home_kit.dart';

const String nextUpPath = NextUpRepository.path;

const String ownerPlanId = '11111111-1111-4111-8111-111111111111';
const String memberEventId = '33333333-3333-4333-8333-333333333333';
const String runningPlanId = '44444444-4444-4444-8444-444444444444';
const String endedPlanId = '55555555-5555-4555-8555-555555555555';
const String requestId = '22222222-2222-4222-8222-222222222222';

Map<String, dynamic> nextUpSample() => exploreSample('next_up.json');

/// The IST day of the sample, as a UTC clock at midday.
DateTime nextUpNow() => DateTime.utc(2026, 11, 27, 6);

Map<String, dynamic> feedJson(List<Map<String, dynamic>> items, {String asOf = '2026-11-27'}) => {'asOf': asOf, 'items': items};

/// One item as the server sends it: only the fields that apply.
Map<String, dynamic> itemJson({
  String tripId = ownerPlanId,
  String kind = 'plan',
  String role = 'owner',
  String phase = 'upcoming',
  String title = 'Nainital with friends',
  int? daysLeft,
  int goingCount = 3,
  Map<String, dynamic> more = const {},
}) =>
    {
      'tripId': tripId,
      'kind': kind,
      'role': role,
      'phase': phase,
      'title': title,
      'cityName': 'Nainital',
      'latitude': 29.38,
      'longitude': 79.45,
      'startDate': '2026-12-12',
      'endDate': kind == 'event' ? '2026-12-12' : '2026-12-14',
      if (kind == 'event') 'eventAt': '2026-12-12T12:30:00Z',
      if (phase == 'upcoming') 'daysLeft': daysLeft ?? 15,
      if (phase == 'running' && kind == 'plan') ...{'dayNumber': 1, 'totalDays': 3},
      'goingCount': goingCount,
      ...more,
    };

NextUpItem itemOf(Map<String, dynamic> j) => NextUpItem.tryParse(j)!;

Map<String, dynamic> part(String state, {String? source, String? name, String? enquiryId, String? request}) =>
    {'state': state, 'source': ?source, 'name': ?name, 'enquiryId': ?enquiryId, 'requestId': ?request};

Map<String, dynamic> money(String state, {int amount = 450, int people = 1, String? name, bool frozen = false}) =>
    {'state': state, 'amount': amount, 'people': people, 'name': ?name, 'frozen': frozen, 'canAdd': false};
