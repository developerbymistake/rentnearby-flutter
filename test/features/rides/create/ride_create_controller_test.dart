import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/create/similar/similar_rules.dart';
import 'package:bakhli/features/outings/create/who_rule.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/rides/create/ride_meet_rules.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../outings/create/create_test_kit.dart';
import '../../outings/data/fake_outing_transport.dart';
import 'ride_test_kit.dart';

const _boat = GeoPoint(latitude: 29.38, longitude: 79.46);

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('ride steps (DECISIONS create flow, OWNER_POINTS 10-19)', () {
    test('seven steps: meet, destination, name, date+time+riders, who, visibility, about; no gate, no Roughly/Exact', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      expect(c.steps, [
        OutingStepId.meet,
        OutingStepId.city,
        OutingStepId.name,
        OutingStepId.dateTime,
        OutingStepId.who,
        OutingStepId.visibility,
        OutingStepId.about,
      ]);
      expect(c.steps, isNot(contains(OutingStepId.when)));
      expect(c.steps, isNot(contains(OutingStepId.size)));
      expect(c.steps, isNot(contains(OutingStepId.place)));
      expect(c.draft.value.seats, 11, reason: 'riders default to the most, as an event');
      expect(c.draft.value.visibility, OutingVisibility.public, reason: 'Public preselected');
    });

    test('meet: Continue needs a pinned or searched place in India and a landmark of 3+ letters without a phone number', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      expect(c.canContinue(OutingStepId.meet), isFalse);
      expect(c.pickMeetPlace(name: 'Times Square', point: const GeoPoint(latitude: 40.75, longitude: -73.98)), isFalse, reason: 'outside India');
      expect(c.pickMeetPlace(name: 'Tallital Boat Club', district: 'Nainital', state: 'Uttarakhand', point: _boat), isTrue);
      expect(c.draft.value.meetName, 'Tallital Boat Club, Nainital');
      expect(c.draft.value.meetDetail, 'Nainital district');
      expect(c.canContinue(OutingStepId.meet), isFalse, reason: 'landmark is required');
      c.landmarkText.text = 'ab';
      expect(c.canContinue(OutingStepId.meet), isFalse);
      c.landmarkText.text = 'Call 98765 43210 at gate';
      expect(c.canContinue(OutingStepId.meet), isFalse, reason: 'no phone numbers');
      c.landmarkText.text = 'In front of the boat club gate';
      expect(c.canContinue(OutingStepId.meet), isTrue);
      expect(c.dropMeetPin(const GeoPoint(latitude: 51.5, longitude: -0.12)), isFalse);
      c.commitText();
      c.clearMeetPlace();
      expect(c.draft.value.hasMeetPlace, isFalse);
      expect(c.canContinue(OutingStepId.meet), isFalse);
      expect(c.draft.value.meetLandmark, 'In front of the boat club gate', reason: 'clearing the place keeps the typed landmark');
    });

    test('a map tap pins anywhere in India without a search, and the address of the pin names it', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      expect(c.dropMeetPin(_boat), isTrue);
      expect(c.draft.value.meetPoint, _boat.having());
      expect(c.draft.value.hasMeetPlace, isFalse, reason: 'until the address answers');
      c.nameMeetPin(_boat, address: 'Boat Club Road, Tallital, Nainital, Uttarakhand, India', district: 'Nainital');
      expect(c.draft.value.meetName, 'Boat Club Road, Tallital, Nainital');
      const delhi = GeoPoint(latitude: 28.61, longitude: 77.21);
      expect(c.dropMeetPin(delhi), isTrue, reason: 'no distance limit');
      c.nameMeetPin(_boat, address: 'Old answer', district: 'Nainital');
      expect(c.draft.value.hasMeetPlace, isFalse, reason: 'an answer for an older pin is ignored');
      c.nameMeetPin(delhi, address: 'Rajpath, New Delhi', district: 'New Delhi');
      expect(c.draft.value.meetName, 'Rajpath, New Delhi');
      final back = OutingDraft.fromStore(c.draft.value.toStore(), OutingKind.ride)!;
      expect(back.meetPoint, delhi.having());
    });

    test('a place far from every district is fine (no district gate at create)', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      expect(c.pickMeetPlace(name: 'Marina Beach', district: 'Chennai', state: 'Tamil Nadu', point: const GeoPoint(latitude: 13.05, longitude: 80.28)), isTrue);
      c.landmarkText.text = 'Lighthouse gate';
      expect(c.canContinue(OutingStepId.meet), isTrue);
      expect(c.gateState.value.name, 'ready', reason: 'a ride never runs the event location gate');
    });

    test('the destination is an Atlas city or a spot of it (plan city step), the name is suggested from it', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      c.pickMeetPlace(name: 'Tallital Boat Club', district: 'Nainital', point: _boat);
      c.landmarkText.text = 'Boat club gate';
      c.next();
      expect(c.stepId, OutingStepId.city);
      c.pickCity(chopta);
      expect(c.canContinue(OutingStepId.city), isFalse, reason: 'a not-ready city cannot be picked');
      c.pickSpot(nainital, const OutingSpot(spotId: 's-1', name: 'Naina Peak'));
      expect(c.draft.value.spot!.spotId, 's-1');
      c.next();
      expect(c.nameText.text, 'Nainital trip', reason: 'ride frame 2 suggests the plan name');
    });

    test('date, time and riders on one step; too soon is refused; the About uses ONE date and the start time', () async {
      final c = await CreateRig(OutingKind.ride).ready();
      c.goTo(OutingStepId.dateTime);
      expect(c.canContinue(OutingStepId.dateTime), isFalse);
      c.setEventDate(DateTime(2026, 12, 2));
      expect(c.setEventMinutes(10 * 60 + 5), isFalse, reason: '15 minutes lead');
      expect(c.canContinue(OutingStepId.dateTime), isFalse);
      c.setEventDate(DateTime(2026, 12, 7));
      expect(c.draft.value.eventMinutes, 10 * 60 + 5);
      c.setEventMinutes(6 * 60);
      c.setSeats(8);
      expect(c.canContinue(OutingStepId.dateTime), isTrue);
      c.pickCity(nainital);
      c.goTo(OutingStepId.about);
      expect(c.aboutText.text, "Going to Nainital, Dec 7, 6:00 AM. 8 seats for friends. Open to anyone. Let's share the ride and the costs.");
      expect(c.aboutText.text, isNot(contains('–')), reason: 'never a date range');
    });

    test('submit sends the ride contract body (create_ride_request.json shape) once and clears the draft', () async {
      final rig = CreateRig(OutingKind.ride);
      final c = await rideThroughAbout(rig);
      final r = await c.submit();
      expect(r, isA<OutingCreated>());
      final post = rig.server.calls.where((x) => x.method == 'POST' && x.path == OutingPaths.trips).single;
      final body = post.body!;
      expect(body['kind'], 'ride');
      expect(body['cityKey'], nainital.cityKey);
      expect(body['seats'], 11);
      expect(body['visibility'], 'public');
      expect(body['joinGender'], 'A');
      expect(DateTime.parse(body['eventAt'] as String).toUtc(), DateTime.utc(2026, 12, 7, 12, 30));
      expect(body['eventAt'], endsWith('+05:30'));
      expect(body['meet'], {
        'name': 'Tallital Boat Club, Nainital',
        'detail': 'Nainital district',
        'landmark': 'In front of the boat club gate',
        'latitude': 29.38,
        'longitude': 79.46,
      });
      for (final k in ['when', 'devicePoint', 'placeRef', 'isPublic']) {
        expect(body.containsKey(k), isFalse, reason: k);
      }
      final contract = sample('create_ride_request.json');
      expect(body.keys.toSet().difference(contract.keys.toSet()), isEmpty, reason: 'only contract members');
      expect(await rig.drafts.read(OutingKind.ride), isNull);
    });

    test('RideLimitReached keeps the draft; the retry reuses the same clientTripId (free limit 1, as events)', () async {
      final rig = CreateRig(OutingKind.ride);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 409, 'RideLimitReached', sample('error_RideLimitReached.json')['data']));
      final c = await rideThroughAbout(rig);
      final r = await c.submit() as OutingCreateRefused;
      expect(r.failure, isA<OutingLimitReached>());
      expect((r.failure as OutingLimitReached).data.kind, ItemKind.ride);
      expect(c.stepId, OutingStepId.about);
      rig.server.when('POST', OutingPaths.trips, (_) => envelope(sample('outing_page_owner.json')));
      await c.submit();
      final ids = rig.server.calls.where((x) => x.path == OutingPaths.trips).map((x) => x.body!['clientTripId']).toSet();
      expect(ids, hasLength(1));
    });

    test('a man can never pick Women only, even with Plus; the server refusal goes back to Who with Anyone', () async {
      final man = await CreateRig(OutingKind.ride, facts: FakeFacts(gender: 'Male', plus: true)).ready();
      expect(man.pickWho(JoinGender.women), WhoTap.menCannotWomen);
      expect(man.draft.value.joinGender, JoinGender.anyone);

      final rig = CreateRig(OutingKind.ride, facts: FakeFacts(gender: null));
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 403, 'GenderRuleRefused', sample('error_GenderRuleRefused.json')['data']));
      final c = await rideThroughAbout(rig);
      c.goTo(OutingStepId.who);
      c.pickWho(JoinGender.women);
      c.goTo(OutingStepId.about);
      final r = await c.submit() as OutingCreateRefused;
      expect(r.failure, isA<OutingGenderRefused>());
      expect(r.wanted, JoinGender.women);
      expect(c.stepId, OutingStepId.who);
      expect(c.draft.value.joinGender, JoinGender.anyone);
    });

    test('server field refusals land on the right step', () async {
      final rig = CreateRig(OutingKind.ride);
      final c = await rideThroughAbout(rig);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'TextNotAllowed', {'field': 'meetLandmark', 'reason': 'contact'}));
      await c.submit();
      expect(c.stepId, OutingStepId.meet);
      expect(c.fieldError.value, OutingStepId.meet, reason: 'the line shows under the landmark');
      c.landmarkText.text = 'Boat club main gate';
      expect(c.fieldError.value, isNull);

      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'InvalidPlan', {'field': 'meet'}));
      c.goTo(OutingStepId.about);
      await c.submit();
      expect(c.stepId, OutingStepId.meet);
      expect(c.draft.value.hasMeetPlace, isFalse, reason: 'the searched place is picked again');

      c.pickMeetPlace(name: 'Tallital Boat Club', district: 'Nainital', point: _boat);
      for (final (field, step) in const [('eventAt', OutingStepId.dateTime), ('seats', OutingStepId.dateTime), ('cityKey', OutingStepId.city)]) {
        rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'InvalidPlan', {'field': field}));
        c.goTo(OutingStepId.about);
        await c.submit();
        expect(c.stepId, step, reason: field);
        c.pickCity(nainital);
      }
    });

    testWidgets('offline submit keeps the draft and the id', (tester) async {
      final rig = CreateRig(OutingKind.ride);
      rig.server.when('POST', OutingPaths.trips,
          (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trips), type: DioExceptionType.connectionError));
      late OutingCreateController c;
      await tester.runAsync(() async => c = await rideThroughAbout(rig));
      final f = c.submit();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final r = await f;
      expect((r as OutingCreateRefused).failure, isA<OutingOffline>());
      expect(c.stepId, OutingStepId.about);
      expect(c.draft.value.hasMeetPlace, isTrue);
    });

    test('the draft survives a restart: meeting point, landmark, destination and step', () async {
      final rig = CreateRig(OutingKind.ride);
      final c1 = await rideThroughAbout(rig);
      final id = c1.draft.value.clientTripId;
      Get.delete<OutingCreateController>(tag: 'rig:${identityHashCode(rig)}');
      final c2 = Get.put(rig.controller(), tag: 'second');
      for (var i = 0; i < 20 && !c2.ready.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(c2.draft.value.clientTripId, id);
      expect(c2.draft.value.meetName, 'Tallital Boat Club, Nainital');
      expect(c2.draft.value.meetPoint, isNotNull);
      expect(c2.landmarkText.text, 'In front of the boat club gate');
      expect(c2.draft.value.city!.key, nainital.cityKey);
      expect(c2.stepId, OutingStepId.about);
    });

    test('a stored draft with a broken or foreign meeting point opens at the meet step', () async {
      final rig = CreateRig(OutingKind.ride);
      final d = rideDraft(OutingDraft.fresh(OutingKind.ride), 5).toStore()..['meetPoint'] = {'latitude': 51.5, 'longitude': -0.12};
      await rig.drafts.save(OutingKind.ride, d);
      final c = await rig.ready();
      expect(c.draft.value.hasMeetPlace, isFalse);
      expect(c.stepId, OutingStepId.meet);
      expect(c.draft.value.city!.key, nainitalCity.key, reason: 'later answers stay');
    });

    test('an event or plan draft never carries meeting point fields', () {
      final e = OutingDraft.fresh(OutingKind.event).toStore();
      expect(e.keys.where((k) => k.startsWith('meet')), isEmpty);
      final plan = OutingDraft.fromStore({...OutingDraft.fresh(OutingKind.plan).toStore(), 'meetPlace': 'X', 'meetPoint': {'latitude': 29.0, 'longitude': 79.0}}, OutingKind.plan)!;
      expect(plan.hasMeetPlace, isFalse);
    });

    test('similar check: a ride looks at its one day in the destination city, same kind only', () {
      final d = rideDraft(OutingDraft.fresh(OutingKind.ride), 4);
      final q = SimilarRules.queryOf(d, DateTime(2026, 12, 2, 10))!;
      expect(q.kind, OutingKind.ride);
      expect(q.cityKey, nainitalCity.key);
      expect(q.from, DateTime(2026, 12, 7));
      expect(q.to, DateTime(2026, 12, 7));
    });
  });

  group('RideMeetRules', () {
    test('India box, name with district, lengths', () {
      expect(RideMeetRules.inIndia(const GeoPoint(latitude: 8.08, longitude: 77.55)), isTrue);
      expect(RideMeetRules.inIndia(const GeoPoint(latitude: 34.16, longitude: 77.58)), isTrue);
      expect(RideMeetRules.inIndia(const GeoPoint(latitude: 5.9, longitude: 80)), isFalse);
      expect(RideMeetRules.nameOf('Nainital Bus Stand', 'Nainital'), 'Nainital Bus Stand');
      expect(RideMeetRules.nameOf('  Clock   Tower ', null), 'Clock Tower');
      expect(RideMeetRules.nameOf('x' * 130, 'Nainital').length, 120);
      expect(RideMeetRules.landmarkValid('  ab '), isFalse);
      expect(RideMeetRules.landmarkValid('Gate'), isTrue);
      expect(RideMeetRules.landmarkValid('y' * 121), isFalse);
    });
  });
}

extension on GeoPoint {
  Matcher having() => isA<GeoPoint>().having((p) => p.latitude, 'lat', latitude).having((p) => p.longitude, 'lng', longitude);
}
