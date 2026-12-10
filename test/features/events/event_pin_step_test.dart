import 'dart:async';
import 'dart:math' show Point;

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/events/event_pin_step.dart';
import 'package:bakhli/features/map_howto/pin_howto.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/create_strings.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/rides/create/ride_meet_step.dart';
import 'package:bakhli/features/stay/setup/stay_onboarding_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../support/real_phone.dart';
import '../outings/create/create_frames.dart';
import '../outings/create/create_test_kit.dart';
import '../outings/data/fake_outing_transport.dart';
import '../rides/create/ride_test_kit.dart';

const _districtId = '3fa85f64-5717-4562-b3fc-2c963f66afa6';

/// A square around Nainital.
const Map<String, dynamic> _square = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [79.3, 29.2],
            [79.7, 29.2],
            [79.7, 29.6],
            [79.3, 29.6],
            [79.3, 29.2],
          ]
        ],
      },
    }
  ],
};

CreateRig _rig() {
  final r = frame('E2').rig();
  r.server.when('POST', OutingPaths.districtCities, (_) => envelope({...sample('district_cities.json'), 'districtId': _districtId}));
  return r;
}

void main() {
  final asked = <String>[];

  setUp(() {
    Get.reset();
    seedCatalog();
    installRideFakeMap();
    PinHowToHost.disabled = false;
    asked.clear();
    EventPinStep.boundaryOverride = (id) async {
      asked.add(id);
      return _square;
    };
    RideMeetStep.addressOverride = (_) async => (address: 'Mall Road, Tallital, Nainital, Uttarakhand', district: 'Nainital');
  });
  tearDown(() {
    removeRideFakeMap();
    EventPinStep.boundaryOverride = null;
    RideMeetStep.addressOverride = null;
    Get.reset();
  });

  Future<OutingCreateController> open(WidgetTester tester, {Size size = const Size(360, 800)}) async {
    final r = _rig();
    final c = r.controller();
    await pumpPhone(tester, OutingCreateScreen(kind: OutingKind.event, controller: c), size: size, toastHost: true);
    await tester.pump(const Duration(milliseconds: 50));
    c.pickVenue(nainital);
    c.next();
    await tester.pump(const Duration(milliseconds: 100));
    // The pin image is drawn with real async work before the style counts as ready.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 100));
    return c;
  }

  Future<void> ok(WidgetTester tester) async {
    await tester.tap(find.text(PinHowTo.ok));
    await tester.pump();
  }

  Future<void> tapMap(WidgetTester tester, LatLng at) async {
    final map = tester.widget<MapLibreMap>(find.byType(MapLibreMap));
    map.onMapClick!(const Point(0, 0), at);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the box opens over the pin page; Back closes the box only, the next Back leaves the step', (tester) async {
    final c = await open(tester);
    expect(find.byType(EventPinStep), findsOneWidget);
    expect(find.text(PinHowTo.title), findsOneWidget);
    expect(find.text(CreateStrings.howtoEvent), findsOneWidget);
    expect(asked, [_districtId], reason: 'the boundary of the event district answer');
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(PinHowTo.title), findsNothing);
    expect(c.stepId, OutingStepId.pin);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.stepId, OutingStepId.place);
  });

  testWidgets('a tap inside the district pins and names it; outside warns and keeps the pin; Continue needs the landmark', (tester) async {
    final c = await open(tester);
    await ok(tester);
    expect(find.text(CreateStrings.eventPinHint), findsOneWidget);
    await tapMap(tester, const LatLng(29.38, 79.46));
    expect(find.text('Mall Road, Tallital, Nainital'), findsOneWidget);
    expect(find.text(CreateStrings.eventPinned), findsOneWidget);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
    await tapMap(tester, const LatLng(31.0, 77.0));
    await pumpToast(tester);
    expect(find.text(CreateStrings.pinInside('Nainital')), findsOneWidget);
    expect(c.draft.value.meetPoint!.latitude, 29.38);
    await tester.enterText(find.descendant(of: find.byKey(EventPinStep.landmarkKey), matching: find.byType(TextField)), 'Boat club gate');
    await tester.pump();
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a failed address lookup leaves no detecting card; an older failure stays silent', (tester) async {
    final lookups = <Completer<({String address, String district})>>[];
    RideMeetStep.addressOverride = (_) {
      lookups.add(Completer());
      return lookups.last.future;
    };
    final c = await open(tester);
    await ok(tester);
    await tapMap(tester, const LatLng(29.38, 79.46));
    expect(find.text(StayOnboardingStrings.detecting), findsOneWidget);
    await tapMap(tester, const LatLng(29.39, 79.47));
    lookups[0].completeError(Exception('offline'));
    await pumpToast(tester);
    expect(find.text(CreateStrings.pinVerifyFailed), findsNothing);
    expect(find.text(StayOnboardingStrings.detecting), findsOneWidget);
    lookups[1].completeError(Exception('offline'));
    await pumpToast(tester);
    expect(find.text(CreateStrings.pinVerifyFailed), findsOneWidget);
    expect(find.text(StayOnboardingStrings.detecting), findsNothing);
    expect(find.text(CreateStrings.eventPinHint), findsOneWidget);
    expect(c.draft.value.meetPoint!.latitude, 29.39);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the box fits 320x568 and OK is reachable', (tester) async {
    await open(tester, size: const Size(320, 568));
    await tester.ensureVisible(find.text(PinHowTo.ok));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await ok(tester);
    expect(find.text(PinHowTo.title), findsNothing);
  });

  testWidgets('reduce motion: a still frame with the pin', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true, size: Size(360, 800)),
        child: Scaffold(body: PinHowTo(line: 'x', tone: ListingTone.indigo, onClose: () {})),
      ),
    ));
    final s = tester.state<PinHowToState>(find.byType(PinHowTo));
    expect(s.controller.isAnimating, isFalse);
    expect(s.controller.value, PinHowTo.stillFrame);
  });
}
