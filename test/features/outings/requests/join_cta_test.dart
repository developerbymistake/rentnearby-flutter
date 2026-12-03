import 'package:bakhli/design/tokens/design_scale.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/join_cta.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/outings/controllers/outing_page_controller.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/requests/requests_strings.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../social/c/plus_fakes.dart';
import '../page/outing_page_test_kit.dart' show FakeHub, fakeMap, pageJson;
import 'requests_test_kit.dart';
import '../../social/shared/social_test_support.dart' show initSocialTestStorage;

/// The page area the button floats over (frame `.fabw`, bottom 22).
Widget page(Outing o, {OutingViewer? viewer, VoidCallback? onChanged}) => Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFF5F6FD))),
          Positioned(
            left: 0,
            right: 0,
            bottom: DS.s(22),
            child: Center(child: JoinCta(outing: o, viewer: viewer, onChanged: onChanged ?? () {})),
          ),
        ],
      ),
    );

Outing pageCard(String sample) => Outing.parse(sampleOf(sample));
OutingViewer pageViewer(String sample) => OutingViewer.fromJson(Map<String, dynamic>.from(sampleOf(sample)['viewer'] as Map));
Map<String, dynamic> sampleOf(String name) => sample(name);

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
  });

  tearDown(() {
    OutingLimitPrompt.debugReset();
    Get.reset();
  });

  group('JoinCtaRules (J2a-J2g, 11c, 11d, V4)', () {
    test('owner, member and an ended outing show no button', () {
      expect(JoinCtaRules.of(pageCard('outing_page_owner.json'), pageViewer('outing_page_owner.json')), JoinCtaState.hidden);
      expect(JoinCtaRules.of(pageCard('outing_page_member.json'), pageViewer('outing_page_member.json')), JoinCtaState.hidden);
      expect(JoinCtaRules.of(outingWith({'status': 'completed'}), null), JoinCtaState.hidden);
    });

    testWidgets('on a scrolled page the button turns round and back', (t) async {
      final collapsed = ValueNotifier<bool>(false);
      addTearDown(collapsed.dispose);
      await pumpRequests(
        t,
        Scaffold(
          body: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 22,
              child: JoinCtaCollapse(
                collapsed: collapsed,
                child: JoinCta(outing: pageCard('outing_page_visitor.json'), viewer: pageViewer('outing_page_visitor.json'), onChanged: () {}),
              ),
            ),
          ]),
        ),
      );
      expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
      collapsed.value = true;
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(OutingStrings.requestToJoin), findsNothing);
      expect(find.byIcon(Icons.person_add_alt_1_rounded), findsOneWidget);
      collapsed.value = false;
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
    });

    Widget scrolled(String sample, {Outing? o, OutingViewer? v}) {
      final collapsed = ValueNotifier<bool>(true);
      addTearDown(collapsed.dispose);
      return Scaffold(
        body: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 22,
            child: JoinCtaCollapse(collapsed: collapsed, child: JoinCta(outing: o ?? pageCard(sample), viewer: v ?? pageViewer(sample), onChanged: () {})),
          ),
        ]),
      );
    }

    testWidgets('round pending button keeps the Cancel request menu', (t) async {
      await pumpRequests(t, scrolled('outing_page_visitor_requested.json'));
      expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
      await t.tap(find.byKey(JoinCta.buttonKey));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(OutingStrings.cancelRequest), findsOneWidget);
    });

    testWidgets('round button of a full outing is a lock', (t) async {
      await pumpRequests(t, scrolled('outing_page_visitor_not_open.json'));
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text(OutingStrings.full), findsNothing);
    });

    test('visitor of an open public outing: Request to join (J2a)', () {
      expect(JoinCtaRules.of(pageCard('outing_page_visitor.json'), pageViewer('outing_page_visitor.json')), JoinCtaState.request);
    });

    test('request sent: Request pending (J2b)', () {
      expect(JoinCtaRules.of(pageCard('outing_page_visitor_requested.json'), pageViewer('outing_page_visitor_requested.json')), JoinCtaState.pending);
    });

    test('gender mismatch: Cannot join (J2c); no gender set: the Edit profile line', () {
      final v = viewerOf({'role': 'visitor', 'notOpenReason': 'gender'});
      final o = outingWith({'joinGender': 'F', 'myState': 'notOpen'});
      expect(JoinCtaRules.of(o, v, viewerGender: 'male'), JoinCtaState.cannotGender);
      expect(JoinCtaRules.of(o, v, viewerGender: ''), JoinCtaState.noGender);
      expect(JoinCtaRules.of(outingWith({'joinGender': 'F'}), null, viewerGender: 'male'), JoinCtaState.cannotGender);
    });

    test('profile not loaded yet (gender unknown): the gender line, never the add-gender line (UIB2-11)', () {
      final v = viewerOf({'role': 'visitor', 'notOpenReason': 'gender'});
      final o = outingWith({'joinGender': 'F', 'myState': 'notOpen'});
      expect(JoinCtaRules.of(o, v), JoinCtaState.cannotGender);
      expect(JoinCtaRules.of(outingWith({'joinGender': 'F'}), null), JoinCtaState.cannotGender);
      expect(JoinCtaRules.of(outingWith({'joinGender': 'F'}), viewerOf({'role': 'visitor', 'canRequest': true})), JoinCtaState.request,
          reason: 'the server said the viewer may ask: an unknown local gender never blocks');
    });

    test('Full (J2d), Not taking requests (J2e), Ask again later (J2f), closed, cannot rejoin', () {
      expect(JoinCtaRules.of(pageCard('outing_page_visitor_not_open.json'), pageViewer('outing_page_visitor_not_open.json')), JoinCtaState.full);
      expect(JoinCtaRules.of(outingWith({'myState': 'notOpen'}), viewerOf({'role': 'visitor', 'notOpenReason': 'requestsFull'})), JoinCtaState.requestsFull);
      expect(JoinCtaRules.of(pageCard('outing_page_visitor_ask_again.json'), pageViewer('outing_page_visitor_ask_again.json')), JoinCtaState.askAgain);
      expect(JoinCtaRules.of(outingWith({'myState': 'notOpen'}), viewerOf({'role': 'visitor', 'notOpenReason': 'closed'})), JoinCtaState.closed);
      expect(JoinCtaRules.of(outingWith({'myState': 'notOpen'}), viewerOf({'role': 'visitor', 'notOpenReason': 'cannotRejoin'})), JoinCtaState.cannotRejoin);
    });

    test('friend on a Friends outing: Join, one tap (J2g, RC-4)', () {
      expect(JoinCtaRules.of(pageCard('friends_outing_page.json'), pageViewer('friends_outing_page.json')), JoinCtaState.join);
    });

    test('invitee: Accept invite bar (V4)', () {
      expect(JoinCtaRules.of(pageCard('outing_page_invitee.json'), pageViewer('outing_page_invitee.json')), JoinCtaState.invited);
    });

    test('a read-only outing takes no request (L4)', () {
      expect(JoinCtaRules.of(outingWith({'readOnly': true}), viewerOf({'role': 'visitor', 'canRequest': true})), JoinCtaState.readOnly);
    });

    test('refusals move the button to the new state', () {
      expect(JoinCtaRules.fromFailure(const OutingJoinNotOpen(OutingErrorTypes.tripFull, 409)), JoinCtaState.full);
      expect(JoinCtaRules.fromFailure(const OutingJoinNotOpen(OutingErrorTypes.alreadyRequested, 409)), JoinCtaState.pending);
      expect(JoinCtaRules.fromFailure(const OutingJoinNotOpen(OutingErrorTypes.askAgainLater, 409)), JoinCtaState.askAgain);
      expect(JoinCtaRules.fromFailure(const OutingRateLimited(OutingErrorTypes.tooManyRequests, 429, retryAfter: Duration(seconds: 2))), isNull);
    });

    test('days until ask again round up', () {
      final now = DateTime.utc(2026, 12, 2, 6);
      expect(JoinCtaRules.daysUntil(DateTime.utc(2026, 12, 5, 7), now), 4);
      expect(JoinCtaRules.daysUntil(DateTime.utc(2026, 12, 2, 20), now), 1);
    });
  });

  group('one tap', () {
    testWidgets('nothing is posted before the tap; the tap posts note null once, 202 shows Request pending (11c -> 11d)', (t) async {
      var changed = 0;
      kit.t.when('POST', OutingPaths.joinRequests(tripId), (_) => envelope(sample('join_result_requested.json')));
      await pumpRequests(t, page(pageCard('outing_page_visitor.json'), viewer: pageViewer('outing_page_visitor.json'), onChanged: () => changed++));
      expect(kit.t.calls, isEmpty);
      expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
      await t.tap(find.byKey(JoinCta.buttonKey));
      await pumpToast(t);
      final calls = kit.callsTo('POST', OutingPaths.joinRequests(tripId));
      expect(calls.length, 1);
      expect(calls.single.body!['note'], isNull);
      expect(calls.single.body!['clientRequestId'], isA<String>());
      expect(find.text(OutingStrings.requestPending), findsOneWidget);
      expect(find.text(OutingStrings.ownerWillAnswer), findsOneWidget);
      expect(find.text(OutingStrings.requestSent), findsOneWidget);
      expect(changed, 1);
      await drainToasts(t);
    });

    testWidgets('friend Join: 200 joined, no request row, the button goes away (J2g)', (t) async {
      kit.t.when('POST', OutingPaths.joinRequests(tripId), (_) => envelope(sample('join_result_joined.json')));
      await pumpRequests(t, page(pageCard('friends_outing_page.json'), viewer: pageViewer('friends_outing_page.json')));
      expect(find.text(OutingStrings.join), findsOneWidget);
      expect(find.textContaining('is your friend'), findsOneWidget);
      await t.tap(find.byKey(JoinCta.buttonKey));
      await pumpToast(t);
      expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)).length, 1);
      expect(find.byKey(JoinCta.buttonKey), findsNothing);
      expect(find.text(OutingStrings.youJoined(OutingKind.plan)), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('JoinRequestLimit opens L10 through the seam and the button does not change (RC-15)', (t) async {
      kit.t.when('POST', OutingPaths.joinRequests(tripId), (c) => throw refusal(c.path, 429, 'JoinRequestLimit', {'open': 3, 'max': 3, 'canUpgrade': true}));
      await pumpRequests(t, page(pageCard('outing_page_visitor.json'), viewer: pageViewer('outing_page_visitor.json')));
      await t.tap(find.byKey(JoinCta.buttonKey));
      await t.pump(const Duration(milliseconds: 300));
      expect(kit.prompted.single, isA<OutingJoinLimit>());
      expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
    });

    testWidgets('TripFull on send turns the button into Full', (t) async {
      kit.t.when('POST', OutingPaths.joinRequests(tripId), (c) => throw refusal(c.path, 409, 'TripFull'));
      await pumpRequests(t, page(pageCard('outing_page_visitor.json'), viewer: pageViewer('outing_page_visitor.json')));
      await t.tap(find.byKey(JoinCta.buttonKey));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(OutingStrings.full), findsOneWidget);
      expect(find.text(OutingStrings.noSeatsLeft(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('pending: tap opens Cancel request; cancel deletes the request', (t) async {
      kit.t.when('DELETE', OutingPaths.myJoinRequest(tripId), (_) => envelope(null));
      await pumpRequests(t, page(pageCard('outing_page_visitor_requested.json'), viewer: pageViewer('outing_page_visitor_requested.json')));
      await t.tap(find.text(OutingStrings.requestPending));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(OutingStrings.cancelRequest));
      await pumpToast(t);
      expect(kit.callsTo('DELETE', OutingPaths.myJoinRequest(tripId)).length, 1);
      expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('invitee Accept calls the invite accept route (V4)', (t) async {
      kit.t.when('POST', OutingPaths.acceptInvite('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'), (_) => envelope(null));
      await pumpRequests(t, page(pageCard('outing_page_invitee.json'), viewer: pageViewer('outing_page_invitee.json')));
      expect(find.textContaining('invited you to this plan'), findsOneWidget);
      await t.tap(find.byKey(JoinCta.acceptInviteKey));
      await pumpToast(t);
      expect(kit.callsTo('POST', OutingPaths.acceptInvite('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee')).length, 1);
      await drainToasts(t);
    });
  });

  group('viewer gender comes from the loaded profile only (UIB2-11)', () {
    final women = outingWith({'joinGender': 'F', 'myState': 'notOpen'});
    final refused = viewerOf({'role': 'visitor', 'notOpenReason': 'gender'});

    testWidgets('SocialMeController absent (a push before it loaded): the gender line, not "Add your gender"', (t) async {
      expect(Get.isRegistered<SocialMeController>(), isFalse);
      await pumpRequests(t, page(women, viewer: refused));
      expect(find.text(OutingStrings.genderOnly(OutingKind.plan, JoinGender.women)), findsOneWidget);
      expect(find.textContaining(RequestsStrings.addGenderToJoin(OutingKind.plan)), findsNothing);
      expect(find.byKey(JoinCta.editProfileKey), findsNothing);
    });

    testWidgets('controller registered but /social/me not answered yet: the gender line; a loaded gender keeps it', (t) async {
      final me = Get.put<SocialMeController>(_FixedMe());
      await pumpRequests(t, page(women, viewer: refused));
      expect(find.textContaining(RequestsStrings.addGenderToJoin(OutingKind.plan)), findsNothing);
      expect(find.text(OutingStrings.genderOnly(OutingKind.plan, JoinGender.women)), findsOneWidget);
      me.me.value = _FixedMe.withGender('male');
      await t.pump();
      expect(find.text(OutingStrings.genderOnly(OutingKind.plan, JoinGender.women)), findsOneWidget);
    });

    testWidgets('loaded profile with no gender: the add-gender line with Edit profile', (t) async {
      final me = Get.put<SocialMeController>(_FixedMe());
      await pumpRequests(t, page(women, viewer: refused));
      me.me.value = _FixedMe.withGender('');
      await t.pump();
      expect(find.byKey(JoinCta.editProfileKey), findsOneWidget);
      expect(find.textContaining(RequestsStrings.addGenderToJoin(OutingKind.plan)), findsOneWidget);
    });
  });

  group('ST1 every state at 7 sizes x text 1.0 / 1.3', () {
    final states = <String, (Outing, OutingViewer?)>{
      'request': (pageCard('outing_page_visitor.json'), pageViewer('outing_page_visitor.json')),
      'pending': (pageCard('outing_page_visitor_requested.json'), pageViewer('outing_page_visitor_requested.json')),
      'gender': (outingWith({'joinGender': 'F', 'myState': 'notOpen'}), viewerOf({'role': 'visitor', 'notOpenReason': 'gender'})),
      'full': (pageCard('outing_page_visitor_not_open.json'), pageViewer('outing_page_visitor_not_open.json')),
      'askAgain': (pageCard('outing_page_visitor_ask_again.json'), pageViewer('outing_page_visitor_ask_again.json')),
      'join': (pageCard('friends_outing_page.json'), pageViewer('friends_outing_page.json')),
      'invited': (pageCard('outing_page_invitee.json'), pageViewer('outing_page_invitee.json')),
    };
    for (final e in states.entries) {
      testSevenSizes('JoinCta ${e.key}', () => page(e.value.$1, viewer: e.value.$2));
    }
  });

  group('goldens on the outing page (CTA position, overlap and bottom inset)', () {
    setUpAll(initSocialTestStorage);

    final frames = <String, Map<String, dynamic> Function()>{
      '11c': () => pageJson('outing_page_visitor.json'),
      'J2a': () => pageJson('outing_page_visitor.json'),
      'J2b': () => pageJson('outing_page_visitor_requested.json'),
      'J2c': () => pageJson('outing_page_visitor.json', {
            'joinGender': 'F',
            'myState': 'notOpen',
            'viewer': {'role': 'visitor', 'notOpenReason': 'gender'},
          }),
      'J2d': () => pageJson('outing_page_visitor_not_open.json'),
      'J2e': () => pageJson('outing_page_visitor.json', {
            'myState': 'notOpen',
            'viewer': {'role': 'visitor', 'notOpenReason': 'requestsFull'},
          }),
      'J2f': () => pageJson('outing_page_visitor_ask_again.json'),
      'J2g': () => pageJson('friends_outing_page.json'),
      'V4': () => pageJson('outing_page_invitee.json'),
    };

    setUp(() {
      TripClock.clockUtc = () => goldenNow;
      Get.put<SocialMeController>(_FixedMe(viewerGender: 'male'));
    });

    tearDown(() {
      TripClock.resetClock();
      SocialLive.forgetTrip(tripId);
    });

    Widget onPage() => OutingPageScreen(
          tripId: tripId,
          mapBuilder: fakeMap,
          createController: () => OutingPageController(tripId: tripId, repository: kit.reads, hub: FakeHub()),
        );

    Future<void> pumpPage(WidgetTester t, Map<String, dynamic> json) async {
      kit.t.when('GET', OutingPaths.trip(tripId), (_) => envelope(json));
      await pumpRequests(t, onPage());
      await precacheArt(t);
    }

    for (final f in frames.entries) {
      testWidgets('frame ${f.key}', (t) async {
        await pumpPage(t, f.value());
        expect(find.byKey(OutingPageScreen.ctaKey), findsOneWidget);
        await expectLater(find.byType(OutingPageScreen), matchesGoldenFile(golden(f.key)));
      });
    }

    testWidgets('J2c fixture: a man on a women-only plan sees the gender line, never the add-gender line', (t) async {
      await pumpPage(t, frames['J2c']!());
      expect(find.text(OutingStrings.genderOnly(OutingKind.plan, JoinGender.women)), findsOneWidget);
      expect(find.textContaining(RequestsStrings.addGenderToJoin(OutingKind.plan)), findsNothing);
    });

    testWidgets('frame 11d (toast and pending)', (t) async {
      kit.t.when('POST', OutingPaths.joinRequests(tripId), (_) => envelope(sample('join_result_requested.json')));
      await pumpPage(t, pageJson('outing_page_visitor.json'));
      kit.t.when('GET', OutingPaths.trip(tripId), (_) => envelope(pageJson('outing_page_visitor_requested.json')));
      await t.tap(find.byKey(JoinCta.buttonKey));
      await pumpToast(t);
      expect(find.text(OutingStrings.requestPending), findsOneWidget);
      expect(find.text(OutingStrings.requestSent), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden('11d')));
      await drainToasts(t);
    });
  });
}

final DateTime goldenNow = DateTime.utc(2026, 12, 2, 6);

/// A `/social/me` that never calls the network; no [viewerGender] = not loaded yet.
class _FixedMe extends FakeSocialMeController {
  _FixedMe({String? viewerGender}) : super(viewerGender == null ? const SocialMe() : withGender(viewerGender)) {
    if (viewerGender == null) me.value = null;
  }

  static SocialMe withGender(String g) => SocialMe(profile: MyProfile.fromJson({'userId': 'user-1', 'name': 'Aman', 'initial': 'A', 'gender': g}));

  @override
  DateTime serverNow([DateTime? deviceNow]) => goldenNow;
}
