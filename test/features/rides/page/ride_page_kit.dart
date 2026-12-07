import '../../outings/page/outing_page_test_kit.dart';

/// 6:00 AM IST on Dec 12 2026 (clock of the tests: Dec 2, so the ride day is inside the 15 day window).
const String rideAt = '2026-12-12T00:30:00Z';

const Map<String, dynamic> rideMeet = {
  'name': 'Tallital Boat Club',
  'detail': 'Nainital, Uttarakhand',
  'landmark': 'In front of the boat club gate',
  'latitude': 29.38,
  'longitude': 79.46,
};

/// The owner page of a ride (frames 10 / 10b), built on the owner sample; data obeys the ride rules (one date + time).
Map<String, dynamic> ridePage({Map<String, dynamic> top = const {}, Map<String, dynamic> member = const {}, bool withMember = true}) {
  final base = pageJson('outing_page_owner.json');
  final own = {...(base['member'] as Map<String, dynamic>), 'arrange': {'show': true, 'canRequestTaxi': false}, ...member};
  return {
    ...base,
    'kind': 'ride',
    'city': {'key': 210000002, 'name': 'Mukteshwar', 'state': 'Uttarakhand'},
    'when': {'mode': 'at', 'eventAt': rideAt},
    'meetName': rideMeet['name'],
    'meet': rideMeet,
    'point': {'latitude': rideMeet['latitude'], 'longitude': rideMeet['longitude']},
    'member': withMember ? own : null,
    ...top,
  };
}
