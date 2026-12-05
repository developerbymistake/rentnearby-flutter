import 'dart:convert';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_draft_store.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/keyboard_probe.dart';
import '../../../support/page_keyboard_probe.dart';
import '../data/fake_outing_transport.dart';

/// Keyboard probe sizes of the create flow: the smallest phone and 320x640 at text 1.3, and a common phone (UA-7).
const List<(Size, double)> createProbeSizes = [(Size(320, 568), 1.3), (Size(320, 640), 1.3), (Size(360, 800), 1.3)];

/// The per-frame keyboard probe with BOTH fixed headers of a create page: the header row and the [FlowStepBar].
Future<void> probeCreateKeyboard(WidgetTester tester, Finder field) async {
  final header = find.byKey(FlowHeader.backKey);
  final stepBar = find.byType(FlowStepBar);
  expect(header, findsOneWidget);
  expect(stepBar, findsOneWidget);
  await probePageKeyboardFrames(tester, header: header, stepBar: stepBar, cta: find.byKey(FlowCta.nextKey), field: field, inset: probeInset);
}

/// Shared fakes of the create-flow tests (no network, no storage, a fixed clock).
const nainital = TripCityModel(
  cityKey: 210000001,
  name: 'Nainital',
  stateName: 'Uttarakhand',
  latitude: 29.39,
  longitude: 79.45,
  spotCount: 22,
  isPopularDestination: true,
);
const jaipur = TripCityModel(cityKey: 210000002, name: 'Jaipur', stateName: 'Rajasthan', latitude: 26.9, longitude: 75.8, isPopularDestination: true);
const manali = TripCityModel(cityKey: 210000003, name: 'Manali', stateName: 'Himachal Pradesh', latitude: 32.2, longitude: 77.2, isPopularDestination: true);
const chopta = TripCityModel(cityKey: 210000004, name: 'Chopta', stateName: 'Uttarakhand', latitude: 30.4, longitude: 79.2, status: TripCityStatus.notReady);

const haldwani = TripCityModel(
  cityKey: 210000009,
  name: 'Haldwani',
  districtName: 'Nainital',
  stateName: 'Uttarakhand',
  latitude: 29.22,
  longitude: 79.51,
  status: TripCityStatus.notReady,
);

void seedCatalog() {
  TripCityCatalog.to.seedForTest(const [nainital, jaipur, manali, chopta]);
  PlaceIndexStore.instance = spotIndex();
}

/// A place index with no network and no disk: rows `[name, cityKey, category, spotId?]`.
PlaceIndexStore spotIndex([List<List<Object?>> spots = const []]) => PlaceIndexStore(
      box: MemoryOutingBox(),
      fetch: (_) async => PlaceIndexAnswer(status: 200, bytes: utf8.encode(jsonEncode({'version': 'v1', 'spots': spots})), etag: '"v1"'),
    );

/// Wednesday 2 Dec 2026, 10:00 IST.
final DateTime fixedNow = DateTime.utc(2026, 12, 2, 4, 30);

class FakeFacts implements CreateFacts {
  FakeFacts({String? gender = 'Male', bool plus = false, PlanCardState state = PlanCardState.free, DateTime? now, this.canUpgrade = true, bool pending = false, bool paused = false})
      : genderRx = Rxn<String>(gender),
        plusRx = plus.obs,
        stateRx = state.obs,
        pendingRx = pending.obs,
        pausedRx = paused.obs,
        clock = now ?? fixedNow;

  final Rxn<String> genderRx;
  final RxBool plusRx;
  final Rx<PlanCardState> stateRx;
  final RxBool pendingRx;
  final RxBool pausedRx;
  DateTime clock;

  @override
  bool get purchasePending => pendingRx.value;

  @override
  bool get paused => pausedRx.value;

  @override
  bool canUpgrade;

  @override
  String? get gender => genderRx.value;

  @override
  bool get hasWomenOnly => plusRx.value;

  @override
  PlanCardState get planState => stateRx.value;

  @override
  DateTime now() => clock;
}

class FakeLocation implements DeviceLocation {
  FakeLocation({this.access0 = LocationAccess.granted, this.afterAsk = LocationAccess.granted, this.service = true, this.point = const GeoPoint(latitude: 29.3919, longitude: 79.4542)});

  LocationAccess access0;
  LocationAccess afterAsk;
  bool service;
  GeoPoint? point;
  int asked = 0;
  int openedApp = 0;
  int openedLocation = 0;

  @override
  Future<LocationAccess> access() async => access0;

  @override
  Future<LocationAccess> requestAccess() async {
    asked++;
    access0 = afterAsk;
    return afterAsk;
  }

  @override
  Future<bool> serviceEnabled() async => service;

  @override
  Future<GeoPoint?> currentPoint(Duration timeLimit) async => point;

  @override
  Future<void> openAppSettings() async => openedApp++;

  @override
  Future<void> openLocationSettings() async => openedLocation++;
}

/// [district] false = the phone is in no district with a city.
FakeOutingTransport fakeServer({bool district = true}) {
  final t = FakeOutingTransport();
  t.when('POST', OutingPaths.districtCities, (_) => envelope(district ? sample('district_cities.json') : {'items': <Object>[]}));
  t.when('POST', OutingPaths.trips, (_) => envelope(sample('outing_page_owner.json')));
  return t;
}

class CreateRig {
  CreateRig(this.kind, {FakeFacts? facts, FakeOutingTransport? server, FakeLocation? location, this.user = 'u1'})
      : facts = facts ?? FakeFacts(),
        server = server ?? fakeServer(),
        location = location ?? FakeLocation(),
        box = MemoryOutingBox() {
    repo = OutingRepository(transport: this.server, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => user));
    drafts = OutingDraftStore(box: box, currentUser: () => user);
  }

  final OutingKind kind;
  final FakeFacts facts;
  final FakeOutingTransport server;
  final FakeLocation location;
  final MemoryOutingBox box;
  final String user;
  late final OutingRepository repo;
  late final OutingDraftStore drafts;
  final List<GeoPoint> savedEventCities = [];

  OutingCreateController controller() => OutingCreateController(
        kind: kind,
        repository: repo,
        drafts: drafts,
        facts: facts,
        gate: EventLocationGate(device: location, district: repo.districtCities),
        saveEventCity: (p) async => savedEventCities.add(p),
      );

  /// A controller registered in GetX (onInit runs), restored and, for events, through the gate.
  Future<OutingCreateController> ready() async {
    final c = Get.put(controller(), tag: 'rig:${identityHashCode(this)}');
    for (var i = 0; i < 50 && (!c.ready.value || c.gateState.value == EventGateState.checking); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    return c;
  }
}
