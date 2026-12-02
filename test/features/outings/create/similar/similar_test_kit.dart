import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/real_phone.dart';
import '../../data/fake_outing_transport.dart';
import '../create_frames.dart';
import '../create_test_kit.dart';

export '../../data/fake_outing_transport.dart';

const simCity = OutingCity(key: 210000001, name: 'Nainital', state: 'Uttarakhand');

Map<String, dynamic> simCard(
  String id, {
  String kind = 'plan',
  String title = 'Nainital weekend',
  Map<String, dynamic>? when,
  String myState = 'none',
  String visibility = 'public',
  int seatsLeft = 3,
  int goingCount = 2,
  bool? locked,
  bool? readOnly,
  String status = 'upcoming',
}) =>
    {
      'tripId': id,
      'kind': kind,
      'title': title,
      'city': {'key': simCity.key, 'name': simCity.name, 'state': simCity.state},
      'when': when ?? (kind == 'event' ? {'mode': 'at', 'eventAt': '2026-12-07T12:30:00Z'} : {'mode': 'exact', 'startDate': '2026-12-05', 'endDate': '2026-12-07'}),
      'placeName': kind == 'event' ? 'Tallital Boat Club' : null,
      'seats': seatsLeft + goingCount,
      'seatsLeft': seatsLeft,
      'goingCount': goingCount,
      'joinGender': 'A',
      'visibility': visibility,
      'owner': {'userId': 'o-$id', 'name': 'Asha', 'initial': 'A'},
      'myState': myState,
      'status': status,
      'locked': ?locked,
      'readOnly': ?readOnly,
      'createdAt': '2026-12-01T06:15:00Z',
    };

Map<String, dynamic> simPage(List<Map<String, dynamic>> items) => envelope({'items': items, 'nextCursor': null});

Outing simOuting(String id, {String kind = 'plan', String myState = 'none', String visibility = 'public', int seatsLeft = 3, bool? locked, bool? readOnly, String status = 'upcoming'}) =>
    Outing.parse(simCard(id, kind: kind, myState: myState, visibility: visibility, seatsLeft: seatsLeft, locked: locked, readOnly: readOnly, status: status));

/// Frame 4a list (mock titles and dates).
final List<Map<String, dynamic>> mockPlans = [
  simCard('p1', title: 'Nainital weekend'),
  simCard('p2', title: 'Naini Lake and Snow View', when: {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-09'}, goingCount: 1, seatsLeft: 5),
  simCard('p3', title: 'Lake walks and Mall Road', when: {'mode': 'rough', 'months': 1, 'windowUntil': '2027-01-02'}, goingCount: 3, seatsLeft: 2),
];

final List<Map<String, dynamic>> mockEvents = [
  simCard('e1', kind: 'event', title: 'Sunset boat meetup', goingCount: 4, seatsLeft: 16),
  simCard('e2', kind: 'event', title: 'Lake clean-up walk', goingCount: 7, seatsLeft: 13),
];

OutingDraft _planAt(OutingDraft d) => d.copyWith(step: 2, city: simCity, title: 'Nainital trip', dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8), seats: 6);

final simPlanExact = CreateFrame('4a', OutingKind.plan, draft: _planAt);
final simPlanRough = CreateFrame('4b', OutingKind.plan, draft: (d) => _planAt(d).copyWith(dateMode: OutingDateMode.rough, months: 2));
final simEvent = CreateFrame(
  'E4a',
  OutingKind.event,
  draft: (d) => d.copyWith(
    step: 2,
    city: simCity,
    place: const EventPlaceDraft(name: 'Tallital Boat Club', detail: 'Boat club, Nainital', spotId: 's1', latitude: 29.380, longitude: 79.463, placeRef: 'ref'),
    title: 'Sunday lake clean-up',
    eventDate: DateTime(2026, 12, 7),
    eventMinutes: 18 * 60,
    seats: 20,
  ),
);

const Key fakePageKey = ValueKey('fake_outing_page');

/// The outing page route stands in for `/outing`; it shows the opened trip id and pops on its Back.
final List<GetPage<dynamic>> simPages = [
  GetPage(
    name: OutingRouteNames.page,
    page: () {
      final id = (Get.arguments as Map?)?[OutingRouteArgs.tripId];
      return Scaffold(key: fakePageKey, appBar: AppBar(leading: const BackButton()), body: Center(child: Text('page $id')));
    },
  ),
];

class SimRig {
  SimRig(this.rig, this.c);

  final CreateRig rig;
  final OutingCreateController c;

  FakeOutingTransport get server => rig.server;
}

/// A create flow rig whose feed answers [answer]; pumped with the fake page route.
Future<SimRig> pumpSimilar(WidgetTester tester, CreateFrame f, {Object? Function(RecordedCall c)? answer, Size size = const Size(360, 800), double textScale = 1.0}) async {
  final r = f.rig();
  if (answer != null) r.server.when('GET', OutingPaths.feed, answer);
  await tester.pumpWidget(const SizedBox.shrink());
  final c = r.controller();
  await pumpPhone(tester, OutingCreateScreen(kind: f.kind, controller: c, onMakePlan: () {}), size: size, textScale: textScale, pages: simPages);
  await tester.pump(const Duration(milliseconds: 50));
  return SimRig(r, c);
}

Iterable<RecordedCall> feedCalls(SimRig r) => r.server.calls.where((c) => c.method == 'GET' && c.path == OutingPaths.feed);
