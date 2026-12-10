import 'package:bakhli/features/map_howto/pin_howto.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/rides/create/ride_meet_step.dart';
import 'package:bakhli/models/place_result_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../outings/create/create_test_kit.dart';

/// Map platform of the meet step tests: no native view; records the pin symbols and camera moves.
class RideFakeMap extends MapLibrePlatform {
  static final maps = <RideFakeMap>[];

  final camera = <List<dynamic>>[];
  final images = <String>[];
  bool _created = false;

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Widget buildView(Map<String, dynamic> creationParams, OnPlatformViewCreatedCallback onPlatformViewCreated, Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers) {
    if (!_created) {
      _created = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        onPlatformViewCreated(0);
        await Future<void>.delayed(Duration.zero);
        onMapStyleLoadedPlatform(null);
      });
    }
    return const SizedBox.expand();
  }

  @override
  Future<bool?> animateCamera(CameraUpdate cameraUpdate, {Duration? duration}) async {
    camera.add(cameraUpdate.toJson() as List<dynamic>);
    return true;
  }

  @override
  Future<void> addImage(String name, Uint8List bytes, [bool sdf = false]) async => images.add(name);

  final sources = <String, Map<String, dynamic>>{};

  @override
  Future<void> addGeoJsonSource(String sourceId, Map<String, dynamic> geojson, {String? promoteId}) async => sources[sourceId] = geojson;

  @override
  Future<void> setGeoJsonSource(String sourceId, Map<String, dynamic> geojson) async => sources[sourceId] = geojson;

  List<LatLng> get pins => [
        for (final s in sources.values)
          for (final f in (s['features'] as List? ?? const []))
            if ((f as Map)['properties']?['iconImage'] == RideMeetStep.pinImage)
              LatLng((f['geometry']['coordinates'][1] as num).toDouble(), (f['geometry']['coordinates'][0] as num).toDouble()),
      ];

  @override
  // ignore: must_call_super
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

MapLibrePlatform Function()? _realMap;

void installRideFakeMap() {
  PinHowToHost.disabled = true;
  _realMap ??= MapLibrePlatform.createInstance;
  RideFakeMap.maps.clear();
  MapLibrePlatform.createInstance = () {
    final m = RideFakeMap();
    RideFakeMap.maps.add(m);
    return m;
  };
  RideMeetStep.userPointOverride = () => const LatLng(29.3919, 79.4542);
}

void removeRideFakeMap() {
  PinHowToHost.disabled = false;
  final real = _realMap;
  if (real != null) MapLibrePlatform.createInstance = real;
  RideMeetStep.userPointOverride = null;
}

PlaceResult boatClub() => PlaceResult(
      name: 'Tallital Boat Club',
      subtitle: 'Boat rental · Nainital, Uttarakhand',
      latLng: const LatLng(29.38, 79.46),
      osmValue: 'boat_rental',
      district: 'Nainital',
      state: 'Uttarakhand',
    );

const nainitalCity = OutingCity(key: 210000001, name: 'Nainital', state: 'Uttarakhand');

/// The ride draft of each mock frame: step 0 meet_b ... step 5 frame 8.
OutingDraft rideDraft(OutingDraft d, int step) => d.copyWith(
      step: step,
      meetPlace: 'Tallital Boat Club',
      meetArea: 'Nainital',
      meetState: 'Uttarakhand',
      meetPoint: const GeoPoint(latitude: 29.38, longitude: 79.46),
      meetLandmark: 'In front of the boat club gate',
      city: step > 1 ? nainitalCity : null,
      title: step > 1 ? 'Nainital trip' : '',
      eventDate: step > 1 ? DateTime(2026, 12, 7) : null,
      eventMinutes: step > 1 ? 18 * 60 : null,
      seats: 11,
    );

class RideFrame {
  const RideFrame(this.id, this.step, {this.gender = 'Male', this.plus = false, this.empty = false});

  final String id;
  final int step;
  final String? gender;
  final bool plus;
  final bool empty;

  CreateRig rig() {
    final r = CreateRig(OutingKind.ride, facts: FakeFacts(gender: gender, plus: plus));
    r.box.data['${r.user}:ride'] = {
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'draft': (empty
              ? OutingDraft.fresh(OutingKind.ride, clientTripId: 'ffffffff-ffff-4fff-8fff-ffffffffffff')
              : rideDraft(OutingDraft.fresh(OutingKind.ride, clientTripId: 'ffffffff-ffff-4fff-8fff-ffffffffffff'), step))
          .toStore(),
    };
    return r;
  }

  Widget screen([CreateRig? r]) => OutingCreateScreen(kind: OutingKind.ride, controller: (r ?? rig()).controller());
}

/// Mock frames of `ride_future_mock.html` in force for the create flow (SPEC section 6).
const List<RideFrame> rideFrames = [
  RideFrame('meet_empty', 0, empty: true),
  RideFrame('meet_b', 0),
  RideFrame('1', 1),
  RideFrame('when', 2),
  RideFrame('who', 3),
  RideFrame('7', 4),
  RideFrame('8', 5),
];

RideFrame rideFrame(String id) => rideFrames.firstWhere((f) => f.id == id);

/// A ride controller through every step up to About.
Future<OutingCreateController> rideThroughAbout(CreateRig rig) async {
  final c = await rig.ready();
  c.pickMeetPlace(name: 'Tallital Boat Club', district: 'Nainital', state: 'Uttarakhand', point: const GeoPoint(latitude: 29.38, longitude: 79.46));
  c.landmarkText.text = 'In front of the boat club gate';
  c.next();
  c.pickCity(nainital);
  c.next();
  c.setEventDate(DateTime(2026, 12, 7));
  c.next();
  c.next();
  c.next();
  return c;
}
