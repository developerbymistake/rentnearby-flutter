import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/create/who_rule.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../data/fake_outing_transport.dart';
import 'create_test_kit.dart';

Future<OutingCreateController> planThroughAbout(CreateRig rig) async {
  final c = await rig.ready();
  c.pickCity(nainital);
  c.next();
  c.setRange(DateTime(2026, 12, 6), DateTime(2026, 12, 8));
  c.next();
  c.next();
  c.setVisibility(OutingVisibility.public);
  c.next();
  return c;
}

void pinEvent(OutingCreateController c) {
  c.pickMeetPlace(name: 'Mall Road, Tallital, Nainital', district: 'Nainital', point: const GeoPoint(latitude: 29.2183, longitude: 79.513));
  c.landmarkText.text = 'In front of the boat club gate';
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('plan flow', () {
    test('five steps in the mock order; Continue needs each answer', () async {
      final c = await CreateRig(OutingKind.plan).ready();
      expect(c.steps, [OutingStepId.city, OutingStepId.when, OutingStepId.who, OutingStepId.visibility, OutingStepId.about]);
      expect(c.canContinue(OutingStepId.city), isFalse);
      c.next();
      expect(c.step.value, 0, reason: 'no city, no next');
      c.pickCity(chopta);
      expect(c.canContinue(OutingStepId.city), isFalse, reason: 'a not-ready city cannot be picked');
      c.pickCity(nainital);
      c.next();
      expect(c.stepId, OutingStepId.when);
      expect(c.canContinue(OutingStepId.when), isFalse, reason: 'exact dates only');
      c.setRange(DateTime(2026, 12, 6), DateTime(2026, 12, 14));
      expect(c.canContinue(OutingStepId.when), isFalse, reason: 'more than 5 nights');
      c.setRange(DateTime(2026, 12, 6), DateTime(2026, 12, 8));
      expect(c.draft.value.seats, 6);
      c.setSeats(60);
      expect(c.draft.value.seats, 6, reason: '1..11 only');
      c.setSeats(9);
      c.next();
      expect(c.stepId, OutingStepId.who);
      c.next();
      expect(c.stepId, OutingStepId.visibility);
      expect(c.draft.value.visibility, OutingVisibility.public, reason: 'Public is preselected');
      expect(c.canContinue(OutingStepId.visibility), isTrue);
      c.setVisibility(OutingVisibility.friends);
      c.next();
      expect(c.stepId, OutingStepId.about);
      expect(c.nameText.text, 'Nainital trip', reason: 'suggested name');
      expect(c.aboutText.text, "Going to Nainital, Dec 6 – Dec 8. 9 seats for friends. Open to anyone. Let's share the ride and the costs.");
      c.nameText.text = 'ab';
      expect(c.canContinue(OutingStepId.about), isFalse, reason: 'name too short');
      c.nameText.text = 'Nainital with friends';
      c.aboutText.text = '   ';
      expect(c.canContinue(OutingStepId.about), isFalse, reason: 'About is required');
      c.aboutText.text = 'Lake and momos';
      expect(c.canContinue(OutingStepId.about), isTrue);
    });

    test('back walks the steps and returns false on the first one', () async {
      final c = await CreateRig(OutingKind.plan).ready();
      expect(c.back(), isFalse);
      c.pickCity(nainital);
      c.next();
      expect(c.back(), isTrue);
      expect(c.step.value, 0);
    });

    test('the About is regenerated from the answers until the user edits it', () async {
      final c = await planThroughAbout(CreateRig(OutingKind.plan));
      expect(c.aboutText.text, startsWith('Going to Nainital, Dec 6 – Dec 8.'));
      c.back();
      c.back();
      c.pickWho(JoinGender.men);
      c.goTo(OutingStepId.about);
      expect(c.aboutText.text, contains('Men only'));
      c.aboutText.text = 'My own words';
      c.commitText();
      c.goTo(OutingStepId.who);
      c.pickWho(JoinGender.anyone);
      c.goTo(OutingStepId.about);
      expect(c.aboutText.text, 'My own words');
    });

    test('text reaches the draft after 500 ms idle, not per keystroke', () async {
      final c = await CreateRig(OutingKind.plan).ready();
      c.pickCity(nainital);
      c.next();
      c.setRange(DateTime(2026, 12, 6), DateTime(2026, 12, 8));
      c.goTo(OutingStepId.about);
      c.nameText.text = 'Hills';
      expect(c.draft.value.title, 'Nainital trip');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(c.draft.value.title, 'Hills');
      expect(c.draft.value.titleEdited, isTrue);
    });

    test('submit sends the contract body once and clears the stored draft', () async {
      final rig = CreateRig(OutingKind.plan);
      final c = await planThroughAbout(rig);
      final r = await c.submit();
      expect(r, isA<OutingCreated>());
      final post = rig.server.calls.where((x) => x.method == 'POST' && x.path == OutingPaths.trips).single;
      expect(post.body!['kind'], 'plan');
      expect(post.body!['cityKey'], nainital.cityKey);
      expect(post.body!['when'], {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-08'});
      expect(post.body!['visibility'], 'public');
      expect(post.body!['joinGender'], 'A');
      expect(post.body!['clientTripId'], c.draft.value.clientTripId);
      expect(post.body!.containsKey('isPublic'), isFalse);
      expect(await rig.drafts.read(OutingKind.plan), isNull);
    });

    test('a limit refusal keeps the draft and the retry reuses the same clientTripId', () async {
      final rig = CreateRig(OutingKind.plan);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 409, 'PlanLimitReached', sample('error_PlanLimitReached.json')['data']));
      final c = await planThroughAbout(rig);
      final r = await c.submit();
      expect(r, isA<OutingCreateRefused>());
      expect((r as OutingCreateRefused).failure, isA<OutingLimitReached>());
      expect(c.stepId, OutingStepId.about);
      rig.server.when('POST', OutingPaths.trips, (_) => envelope(sample('outing_page_owner.json')));
      await c.submit();
      final ids = rig.server.calls.where((x) => x.path == OutingPaths.trips).map((x) => x.body!['clientTripId']).toSet();
      expect(ids, hasLength(1));
    });

    test('PlusRequired at submit -> Who step with Anyone and the Plus line', () async {
      final rig = CreateRig(OutingKind.plan, facts: FakeFacts(gender: 'Female', plus: true));
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 403, 'PlusRequired', sample('error_PlusRequired.json')['data']));
      final c = await planThroughAbout(rig);
      c.goTo(OutingStepId.who);
      expect(c.pickWho(JoinGender.women), WhoTap.selected);
      c.goTo(OutingStepId.about);
      await c.submit();
      expect(c.stepId, OutingStepId.who);
      expect(c.draft.value.joinGender, JoinGender.anyone);
      expect(c.plusPrompt.value, isTrue);
    });

    test('GenderRuleRefused -> Who step with Anyone; InvalidPlan {field} -> that step', () async {
      final rig = CreateRig(OutingKind.plan, facts: FakeFacts(gender: null));
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 403, 'GenderRuleRefused', sample('error_GenderRuleRefused.json')['data']));
      final c = await planThroughAbout(rig);
      c.goTo(OutingStepId.who);
      c.pickWho(JoinGender.women);
      c.goTo(OutingStepId.about);
      final r = await c.submit() as OutingCreateRefused;
      expect(r.wanted, JoinGender.women);
      expect(c.stepId, OutingStepId.who);
      expect(c.draft.value.joinGender, JoinGender.anyone);

      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'InvalidPlan', {'field': 'title'}));
      c.goTo(OutingStepId.about);
      await c.submit();
      expect(c.stepId, OutingStepId.about);

      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'TextNotAllowed', {'field': 'about', 'reason': 'contact'}));
      c.goTo(OutingStepId.about);
      await c.submit();
      expect(c.stepId, OutingStepId.about);
      expect(c.fieldError.value, OutingStepId.about);
      c.aboutText.text = 'clean';
      expect(c.fieldError.value, isNull, reason: 'typing clears the server line');

      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'TextNotAllowed', {'field': 'title', 'reason': 'contact'}));
      await c.submit();
      expect(c.stepId, OutingStepId.about);
      expect(c.fieldError.value, OutingStepId.name, reason: 'the line sits under the name field');
    });

    testWidgets('offline submit keeps the draft and the id (retries ride out the network backoff)', (tester) async {
      final rig = CreateRig(OutingKind.plan);
      rig.server.when('POST', OutingPaths.trips,
          (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trips), type: DioExceptionType.connectionError));
      late OutingCreateController c;
      await tester.runAsync(() async => c = await planThroughAbout(rig));
      final f = c.submit();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final r = await f;
      expect((r as OutingCreateRefused).failure, isA<OutingOffline>());
      expect(c.stepId, OutingStepId.about);
      expect(c.draft.value.visibility, OutingVisibility.public);
    });

    test('the draft survives a restart: same id, same answers, same step', () async {
      final rig = CreateRig(OutingKind.plan);
      final c1 = await planThroughAbout(rig);
      final id = c1.draft.value.clientTripId;
      Get.delete<OutingCreateController>(tag: 'rig:${identityHashCode(rig)}');
      final c2 = Get.put(rig.controller(), tag: 'second');
      for (var i = 0; i < 20 && !c2.ready.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(c2.draft.value.clientTripId, id);
      expect(c2.draft.value.city!.key, nainital.cityKey);
      expect(c2.stepId, OutingStepId.about);
    });

    test('a restored step whose earlier answer is gone opens at that earlier step', () async {
      final rig = CreateRig(OutingKind.plan);
      final d = OutingDraft.fresh(OutingKind.plan).copyWith(step: 3, title: 'Nainital trip', visibility: OutingVisibility.public);
      await rig.drafts.save(OutingKind.plan, d.toStore());
      final c = await rig.ready();
      expect(c.stepId, OutingStepId.city, reason: 'no city yet');
      expect(c.draft.value.visibility, OutingVisibility.public, reason: 'the later answers stay');
    });

    test('Who: a man tapping Women keeps Anyone; Women unlocks in place when Plus arrives', () async {
      final facts = FakeFacts(gender: 'Female', plus: false);
      final c = await CreateRig(OutingKind.plan, facts: facts).ready();
      expect(c.pickWho(JoinGender.women), WhoTap.needsPlus);
      expect(c.draft.value.joinGender, JoinGender.anyone);
      expect(c.pickWho(JoinGender.men), WhoTap.womenCannotMen);
      facts.plusRx.value = true;
      facts.stateRx.value = PlanCardState.plus;
      expect(c.pickWho(JoinGender.women), WhoTap.selected);
      expect(c.draft.value.joinGender, JoinGender.women);
      facts.plusRx.value = false;
      c.reconcileWho();
      expect(c.draft.value.joinGender, JoinGender.anyone, reason: 'a lost key never leaves an illegal choice');
      final man = await CreateRig(OutingKind.plan, facts: FakeFacts(gender: 'Male', plus: true)).ready();
      expect(man.pickWho(JoinGender.women), WhoTap.menCannotWomen);
    });
  });

  group('event flow', () {
    test('location gate first, then place, pin, date and time ... (RC-3 order)', () async {
      final rig = CreateRig(OutingKind.event);
      final c = await rig.ready();
      expect(c.gateState.value, EventGateState.ready);
      expect(c.city, isNull, reason: 'the gate never picks the city');
      expect(c.area.district, 'Nainital');
      expect(c.area.items.map((e) => e.name), ['Nainital', 'Haldwani']);
      expect(rig.savedEventCities, hasLength(1));
      expect(c.steps, [OutingStepId.place, OutingStepId.pin, OutingStepId.dateTime, OutingStepId.who, OutingStepId.visibility, OutingStepId.about]);
    });

    test('a first visit waits on the intro; Allow lists the district cities', () async {
      final rig = CreateRig(OutingKind.event, location: FakeLocation(access0: LocationAccess.notAsked));
      final c = await rig.ready();
      expect(c.gateState.value, EventGateState.intro);
      await c.runGate(ask: true);
      expect(c.gateState.value, EventGateState.ready);
    });

    test('not open here and try again', () async {
      final c = await CreateRig(OutingKind.event, server: fakeServer(district: false)).ready();
      expect(c.gateState.value, EventGateState.notOpen);
    });

    test('a city without spots can be the venue; submit sends eventAt with offset, its cityKey and the device point', () async {
      final rig = CreateRig(OutingKind.event);
      final c = await rig.ready();
      expect(c.canContinue(OutingStepId.place), isFalse);
      c.pickVenue(haldwani);
      expect(c.canContinue(OutingStepId.place), isTrue);
      c.next();
      expect(c.stepId, OutingStepId.pin);
      expect(c.canContinue(OutingStepId.pin), isFalse);
      pinEvent(c);
      c.next();
      expect(c.stepId, OutingStepId.dateTime);
      c.setEventDate(DateTime(2026, 12, 7));
      expect(c.draft.value.eventMinutes, 18 * 60);
      c.next();
      c.next();
      c.next();
      c.setVisibility(OutingVisibility.private);
      c.next();
      expect(c.aboutText.text, isEmpty);
      c.nameText.text = 'Sunday lake clean-up';
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(c.aboutText.text, 'Sunday lake clean-up on Dec 7 at 6:00 PM, Haldwani. 11 places. Open to anyone.');
      expect(await c.submit(), isA<OutingCreated>());
      final body = rig.server.calls.lastWhere((x) => x.path == OutingPaths.trips).body!;
      expect(body['kind'], 'event');
      expect(body['seats'], 11);
      expect(body['visibility'], 'private');
      expect(body['cityKey'], haldwani.cityKey);
      expect(body.containsKey('placeRef'), isFalse);
      expect(DateTime.parse(body['eventAt'] as String).toUtc(), DateTime.utc(2026, 12, 7, 12, 30));
      expect(body['devicePoint'], {'latitude': 29.3919, 'longitude': 79.4542});
      expect(body['meet'], {
        'name': 'Mall Road, Tallital, Nainital',
        'detail': 'Nainital district',
        'landmark': 'In front of the boat club gate',
        'latitude': 29.2183,
        'longitude': 79.513,
      });
    });

    test('another city drops the pin and the landmark; the same city keeps them', () async {
      final c = await CreateRig(OutingKind.event).ready();
      c.pickVenue(nainital);
      pinEvent(c);
      c.commitText();
      c.pickVenue(nainital);
      expect(c.draft.value.meetPoint, isNotNull);
      c.pickVenue(haldwani);
      expect(c.draft.value.meetPoint, isNull);
      expect(c.draft.value.meetLandmark, isEmpty);
      expect(c.landmarkText.text, isEmpty);
    });

    test('an event draft keeps its pin; a server refusal on meet goes to the pin step and drops the pin', () async {
      final rig = CreateRig(OutingKind.event);
      final c = await rig.ready();
      c.pickVenue(nainital);
      pinEvent(c);
      c.commitText();
      final stored = OutingDraft.fromStore(c.draft.value.toStore(), OutingKind.event)!;
      expect((stored.meetName, stored.meetLandmark), ('Mall Road, Tallital, Nainital', 'In front of the boat club gate'));
      c.setEventDate(DateTime(2026, 12, 7));
      c.nameText.text = 'Sunday lake clean-up';
      c.goTo(OutingStepId.about);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'InvalidPlan', {'field': 'meet'}));
      await c.submit();
      expect(c.stepId, OutingStepId.pin);
      expect(c.draft.value.meetPoint, isNull);
      expect(c.landmarkText.text, 'In front of the boat club gate');
    });

    test('an old rough draft opens as exact dates: Continue waits for them', () async {
      final rig = CreateRig(OutingKind.plan);
      final old = OutingDraft.fresh(OutingKind.plan).copyWith(step: 4, city: const OutingCity(key: 210000001, name: 'Nainital'), title: 'Nainital trip').toStore()
        ..['dateMode'] = 'rough';
      await rig.drafts.save(OutingKind.plan, old);
      final c = await rig.ready();
      expect(c.draft.value.dateMode, OutingDateMode.exact);
      expect(c.stepId, OutingStepId.when);
      expect(c.canContinue(OutingStepId.when), isFalse);
    });

    test('PlaceOutsideCity at create clears the city and goes back to E2', () async {
      final rig = CreateRig(OutingKind.event);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 422, 'PlaceOutsideCity'));
      final c = await rig.ready();
      c.pickVenue(nainital);
      c.next();
      pinEvent(c);
      c.next();
      c.setEventDate(DateTime(2026, 12, 7));
      c.next();
      c.next();
      c.next();
      c.setVisibility(OutingVisibility.private);
      c.next();
      c.nameText.text = 'Sunday lake clean-up';
      final r = await c.submit();
      expect((r as OutingCreateRefused).failure, isA<OutingPlaceRefused>());
      expect(c.stepId, OutingStepId.place);
      expect(c.draft.value.city, isNull);
      expect(c.canContinue(OutingStepId.place), isFalse);
    });

    test('a too-soon time is refused by canContinue', () async {
      final rig = CreateRig(OutingKind.event);
      final c = await rig.ready();
      c.setEventDate(DateTime(2026, 12, 2));
      expect(c.setEventMinutes(10 * 60 + 5), isFalse);
      expect(c.canContinue(OutingStepId.dateTime), isFalse);
      expect(c.setEventMinutes(11 * 60), isTrue);
      expect(c.canContinue(OutingStepId.dateTime), isTrue);
    });
  });
}
