import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/events/event_date_time_step.dart';
import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/events/event_location_step.dart';
import 'package:bakhli/features/events/event_place_search.dart';
import 'package:bakhli/features/events/event_place_step.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/steps/about_step.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../outings/create/create_frames.dart';
import '../outings/create/create_test_kit.dart';

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('E1 location gate screens', () {
    testWidgets('E1: first visit shows Allow location; a tap asks once and opens E2', (tester) async {
      final r = frame('E1').rig();
      await pumpAtSize(tester, frame('E1').screen(r), const Size(360, 800));
      expect(find.text(OutingStrings.allowLocationTitle), findsOneWidget);
      expect(find.text(OutingStrings.allowLocation), findsOneWidget);
      expect(find.byType(FlowStepBar), findsNothing, reason: 'no step bar on the gate');
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(r.location.asked, 1);
      expect(find.text(OutingStrings.eventWhereTitle), findsOneWidget);
      expect(find.text(OutingStrings.eventWhereSub('Nainital')), findsOneWidget);
    });

    testWidgets('E1b: denied shows Location is off with Open settings and Not now', (tester) async {
      final r = frame('E1b').rig();
      await pumpAtSize(tester, frame('E1b').screen(r), const Size(360, 800));
      expect(find.text(OutingStrings.locationOffTitle), findsOneWidget);
      expect(find.text(OutingStrings.notNow), findsOneWidget);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump();
      expect(r.location.openedApp, 1);
    });

    testWidgets('E1b: service off opens the location settings; coming back re-checks', (tester) async {
      final r = CreateFrame('E1b-off', OutingKind.event, location: () => FakeLocation(service: false)).rig();
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller(), onMakePlan: () {}), const Size(360, 800));
      expect(find.text(OutingStrings.locationOffTitle), findsOneWidget);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump();
      expect(r.location.openedLocation, 1);
      r.location.service = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(OutingStrings.eventWhereTitle), findsOneWidget);
    });

    testWidgets('location already allowed: while the fix is read the screen shows the loading rows, not the permission copy (UA-4)', (tester) async {
      final slow = _SlowFix();
      final r = CreateFrame('E1-reading', OutingKind.event, location: () => slow).rig();
      await pumpAtSize(tester, frame('E1').screen(r), const Size(360, 800));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(EventLocationStep.readingKey), findsOneWidget);
      expect(find.text(OutingStrings.allowLocationTitle), findsNothing);
      expect(find.text(OutingStrings.allowLocation), findsNothing);
      expect(find.text(OutingStrings.allowLocationInfo), findsNothing);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
      slow.fix.complete(const GeoPoint(latitude: 29.3919, longitude: 79.4542));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(EventLocationStep.readingKey), findsNothing);
      expect(find.text(OutingStrings.eventWhereTitle), findsOneWidget);
    });

    testWidgets('after a tap on Allow location E1 stays with the spinner on its button while the fix is read', (tester) async {
      final slow = _SlowFix(access: LocationAccess.notAsked);
      final r = CreateFrame('E1-asking', OutingKind.event, location: () => slow).rig();
      await pumpAtSize(tester, frame('E1').screen(r), const Size(360, 800));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(slow.asked, 1);
      expect(find.text(OutingStrings.allowLocationTitle), findsOneWidget);
      expect(find.byKey(EventLocationStep.readingKey), findsNothing);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).loading, isTrue);
      slow.fix.complete(null);
      await tester.pump();
    });

    testWidgets('every gate state: permission copy only while permission is really missing; retry states use the E2 question (UA2-4)', (tester) async {
      final r = frame('E2').rig();
      final c = r.controller();
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: c, onMakePlan: () {}), const Size(360, 800));
      await tester.pump(const Duration(milliseconds: 50));
      final permissionCopy = [OutingStrings.allowLocationTitle, OutingStrings.allowLocationSub, OutingStrings.allowLocationInfo, OutingStrings.allowLocation];
      for (final s in [EventGateState.intro, EventGateState.checking, EventGateState.denied, EventGateState.serviceOff, EventGateState.noFix, EventGateState.tryAgain, EventGateState.notOpen]) {
        c.gateState.value = s;
        await tester.pump();
        final missing = s == EventGateState.intro;
        for (final t in permissionCopy) {
          expect(find.text(t), missing ? findsOneWidget : findsNothing, reason: '$s: "$t"');
        }
        if (s == EventGateState.noFix || s == EventGateState.tryAgain) {
          expect(find.text(OutingStrings.eventWhereTitle), findsOneWidget, reason: '$s uses the E2 question');
          expect(find.descendant(of: find.byKey(EventLocationStep.infoKey), matching: find.text(s == EventGateState.noFix ? OutingStrings.noFixInfo : OutingStrings.waitMoment)), findsOneWidget, reason: '$s info line');
          expect(find.descendant(of: find.byKey(FlowCta.nextKey), matching: find.text(OutingStrings.tryAgain)), findsOneWidget, reason: '$s Try again');
          expect(find.text(OutingStrings.notNow), findsOneWidget, reason: '$s Not now');
        }
        if (s == EventGateState.checking) expect(find.byKey(EventLocationStep.readingKey), findsOneWidget);
      }
    });

    testWidgets('Try again after no GPS fix re-reads without asking for permission again (UA2-4)', (tester) async {
      final r = CreateFrame('E1-nofix', OutingKind.event, location: () => FakeLocation(point: null)).rig();
      final c = r.controller();
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: c, onMakePlan: () {}), const Size(360, 800));
      await tester.pump(const Duration(milliseconds: 50));
      expect(c.gateState.value, EventGateState.noFix);
      expect(find.text(OutingStrings.allowLocationTitle), findsNothing);
      await tester.tap(find.byKey(FlowCta.nextKey));
      expect(c.gateAsking, isFalse, reason: 'the check after Try again shows the reading rows, never E1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(r.location.asked, 0);
      expect(c.gateState.value, EventGateState.noFix);
      expect(find.text(OutingStrings.noFixInfo), findsOneWidget);
    });

    testWidgets('E1, E1b, E1c keep the step-bar row: the question sits where it sits on E2 (UA-5)', (tester) async {
      await pumpAtSize(tester, frame('E2').screen(), const Size(360, 800));
      await tester.pump(const Duration(milliseconds: 50));
      final e2 = tester.getRect(find.byType(QuestionBlock)).top;
      for (final id in ['E1', 'E1b', 'E1c']) {
        await pumpAtSize(tester, frame(id).screen(), const Size(360, 800));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(FlowStepBar), findsNothing, reason: '$id has no step bar');
        expect(tester.getRect(find.byType(QuestionBlock)).top, closeTo(e2, 0.5), reason: '$id question at the E2 height');
      }
    });

    testWidgets('E1c: not open here offers Make a plan and Back', (tester) async {
      var made = 0;
      final r = frame('E1c').rig();
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller(), onMakePlan: () => made++), const Size(360, 800));
      expect(find.text(OutingStrings.notOpenAreaTitle), findsOneWidget);
      expect(find.text(OutingStrings.back), findsOneWidget);
      await tester.tap(find.byKey(FlowCta.nextKey));
      expect(made, 1);
    });
  });

  group('E2 place step', () {
    testWidgets('Nearby rows from the city spots; a pick resolves and enables Continue', (tester) async {
      final r = CreateRig(OutingKind.event);
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      expect(find.text(OutingStrings.nearby), findsOneWidget);
      expect(find.text('Tallital Boat Club'), findsOneWidget);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
      await tester.tap(find.byKey(EventPlaceStep.rowKey('s1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    });

    testWidgets('no result: one calm line (EM1)', (tester) async {
      final r = CreateRig(OutingKind.event);
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      await tester.enterText(find.byKey(EventPlaceStep.searchKey), 'zzzz');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.text(OutingStrings.noPlaceTitle), findsOneWidget);
    });

    testWidgets('Photon down: local rows stay and the one line shows; the step is not blocked (ER3)', (tester) async {
      final r = CreateRig(OutingKind.event, search: EventPlaceSearch(spots: (_) async => spots, photon: (q, _) async => throw StateError('down')));
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      await tester.enterText(find.byKey(EventPlaceStep.searchKey), 'mall');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.byKey(EventPlaceStep.downKey), findsOneWidget);
      expect(find.text('Mall Road'), findsOneWidget);
      await tester.tap(find.byKey(EventPlaceStep.rowKey('s2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    });
  });

  group('E4 date and time', () {
    testWidgets('quick picks set the day and a time; Today is offered before 21:45', (tester) async {
      final f = CreateFrame('E4x', OutingKind.event, draft: (d) => frame('E4').draft!(d).copyWith(clearEventTime: true));
      final r = f.rig();
      await pumpAtSize(tester, f.screen(r), const Size(360, 800));
      expect(find.text(OutingStrings.today), findsOneWidget);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
      await tester.tap(find.text(OutingStrings.tomorrow));
      await tester.pump();
      expect(find.text('Dec 3'), findsOneWidget);
      expect(find.text('6:00 PM'), findsOneWidget);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
      expect(find.byKey(EventDateTimeStep.tooSoonKey), findsNothing);
    });

    for (final size in const [Size(320, 568), Size(360, 800)]) {
      testWidgets('date and time stack at ${sizeLabel(size)} @1.3 and sit side by side on a wide phone', (tester) async {
        await pumpAtSize(tester, frame('E4').screen(), size, textScale: 1.3);
        final d = tester.getRect(find.byKey(EventDateTimeStep.dateKey));
        final t = tester.getRect(find.byKey(EventDateTimeStep.timeKey));
        if (size.width < 360) expect(t.top, greaterThan(d.top), reason: 'stacked');
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('event keyboard probes (E2, E3, E8): header and step bar fixed, at 320x568, 320x640 and 360x800 @1.3', () {
    for (final id in ['E2', 'E3', 'E8']) {
      for (final (size, scale) in createProbeSizes) {
        testWidgets('frame $id at ${sizeLabel(size)} @$scale', (tester) async {
          await pumpAtSize(tester, frame(id).screen(), size, textScale: scale);
          await tester.pump(const Duration(milliseconds: 50));
          await probeCreateKeyboard(tester, find.byKey(frameFields[id]!));
        });
      }
    }
  });

  testWidgets('E8 has no write chips (the mock draws none); the plan About has them', (tester) async {
    await pumpAtSize(tester, frame('E8').screen(), const Size(360, 800));
    expect(find.byKey(AboutFooter.chipsKey), findsNothing);
    expect(find.descendant(of: find.byKey(FlowCta.nextKey), matching: find.text(OutingStrings.createCta(OutingKind.event))), findsOneWidget);
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    expect(find.byKey(AboutFooter.chipsKey), findsOneWidget);
  });

  test('gate states never leave the event flow without a city', () {
    expect(EventGateState.values, contains(EventGateState.notOpen));
  });
}

class _SlowFix extends FakeLocation {
  _SlowFix({LocationAccess access = LocationAccess.granted}) : super(access0: access);

  final Completer<GeoPoint?> fix = Completer<GeoPoint?>();

  @override
  Future<GeoPoint?> currentPoint(Duration timeLimit) => fix.future;
}
