import 'dart:async';

import 'package:bakhli/design/extra/pill_buttons_3d.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/face/face_gate.dart';
import 'package:bakhli/features/face/face_back_screen.dart';
import 'package:bakhli/features/face/face_gate_sheet.dart';
import 'package:bakhli/features/face/face_gate_strings.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../plan_limits/plan_limits_kit.dart';

class _Me extends SocialMeController {
  _Me(SocialMe first) : super(api: const SocialMeApi()) {
    me.value = first;
  }

  SocialMe? afterRefresh;
  int refreshes = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshQuiet() async {
    refreshes++;
    final next = afterRefresh;
    if (next != null) me.value = next;
  }

  @override
  Future<void> refreshOnShow() => refreshQuiet();
}

SocialMe _me(String status, {int? photos = 3, bool? gate}) =>
    SocialMe(faceStatus: status, photoCount: photos, faceGate: gate);

void main() {
  useBuddyRenderScale();
  late List<String> calls;

  setUp(() {
    Get.reset();
    FaceGate.debugReset();
    ItemLimitGate.debugReset();
    calls = [];
    FaceGateActions.openVerify = () async => calls.add('verify');
    FaceGateActions.openPhotos = () async => calls.add('photos');
  });

  tearDown(() {
    FaceGate.debugReset();
    FaceGateActions.debugReset();
    ItemLimitGate.debugReset();
    Get.reset();
  });

  _Me put(SocialMe m) => Get.put<SocialMeController>(_Me(m)) as _Me;

  group('state and pre-gate rule', () {
    test('state mirrors the server table', () {
      expect(FaceGate.stateOf(null), isNull);
      expect(FaceGate.stateOf(_me('Verified')), isNull);
      expect(FaceGate.stateOf(_me('Checking')), FaceGateState.underReview);
      expect(FaceGate.stateOf(_me('Review')), FaceGateState.underReview);
      expect(
        FaceGate.stateOf(_me('None', photos: 1)),
        FaceGateState.needsPhotos,
      );
      expect(
        FaceGate.stateOf(_me('Rejected', photos: 1)),
        FaceGateState.needsPhotos,
      );
      expect(FaceGate.stateOf(_me('Rejected')), FaceGateState.rejected);
      expect(FaceGate.stateOf(_me('None')), FaceGateState.notVerified);
      expect(
        FaceGate.stateOf(_me('None', photos: null)),
        FaceGateState.notVerified,
      );
    });

    test(
      'FaceVerifyRequired parses to a typed failure; an unknown state is the plain sheet',
      () {
        final f = OutingFailure.fromRefusal(
          type: 'FaceVerifyRequired',
          status: 403,
          data: {'state': 'UnderReview'},
        );
        expect(f, isA<OutingFaceVerifyRequired>());
        expect(
          (f as OutingFaceVerifyRequired).state,
          FaceGateState.underReview,
        );
        expect(
          (OutingFailure.fromRefusal(type: 'FaceVerifyRequired', status: 403)
                  as OutingFaceVerifyRequired)
              .state,
          FaceGateState.notVerified,
        );
        expect(
          (OutingFailure.fromRefusal(
                    type: 'FaceVerifyRequired',
                    status: 403,
                    data: {'state': 'x'},
                  )
                  as OutingFaceVerifyRequired)
              .state,
          FaceGateState.notVerified,
        );
        expect(OutingLimitPrompt.handles(f), isTrue);
      },
    );

    test('/social/me parses faceGate: null when absent', () {
      expect(SocialMe.fromJson(const {}).faceGate, isNull);
      expect(SocialMe.fromJson(const {'faceGate': true}).faceGate, isTrue);
      expect(SocialMe.fromJson(const {'faceGate': false}).faceGate, isFalse);
    });

    test('gate unknown or off never blocks, even when not verified', () async {
      expect(await FaceGate.ensure(FaceGateReason.createPlan), isTrue);
      put(_me('None'));
      expect(await FaceGate.ensure(FaceGateReason.createPlan), isTrue);
      Get.reset();
      put(_me('None', gate: false));
      FaceGate.learnedOn();
      expect(await FaceGate.ensure(FaceGateReason.createPlan), isTrue);
    });

    test('a verified traveller always passes', () async {
      put(_me('Verified', gate: true));
      expect(await FaceGate.ensure(FaceGateReason.join), isTrue);
    });

    test(
      'a refusal teaches the gate; noteAccepted unlearns it for an unverified user',
      () {
        put(_me('None'));
        expect(FaceGate.gateOn, isFalse);
        FaceGate.learnedOn();
        expect(FaceGate.gateOn, isTrue);
        FaceGate.noteAccepted();
        expect(FaceGate.gateOn, isFalse);
      },
    );

    test(
      'a /social/me answer with faceGate false clears what was learned',
      () async {
        FaceGate.learnedOn();
        final c = Get.put<SocialMeController>(
          SocialMeController(api: _GateApi(false)),
        );
        await c.load();
        expect(FaceGate.gateOn, isFalse);
      },
    );
  });

  group('sheets', () {
    testWidgets(
      'gate_01: verify first, Verify now opens the check, Not now stays',
      (t) async {
        put(_me('None', gate: true));
        bool? go;
        await pumpAt(
          t,
          opener(
            (c) async =>
                go = await FaceGate.ensure(FaceGateReason.createPlan, c),
          ),
        );
        await openIt(t);
        expect(find.text(FaceGateStrings.verifyTitle), findsOneWidget);
        expect(
          find.text(FaceGateStrings.verifyBody(FaceGateReason.createPlan)),
          findsOneWidget,
        );
        expect(find.byType(WhitePillButton), findsOneWidget);
        expect(find.byType(GradientPillButton), findsOneWidget);
        final primary = t.getSize(
          find.byKey(const ValueKey('plan_sheet_primary')),
        );
        final secondary = t.getSize(
          find.byKey(const ValueKey('plan_sheet_secondary')),
        );
        expect(secondary.height, closeTo(primary.height, 1));
        expect(secondary.width, closeTo(primary.width, 1));
        await t.tap(find.text(FaceGateStrings.notNow));
        await settle(t);
        expect(go, isFalse);
        expect(calls, isEmpty);

        await openIt(t);
        await t.tap(find.text(FaceGateStrings.verifyNow));
        await settle(t);
        expect(calls, ['verify']);
      },
    );

    testWidgets('every reason has its own line (gate_01, 02, 03, 06)', (
      t,
    ) async {
      put(_me('None', gate: true));
      for (final r in FaceGateReason.values) {
        await pumpAt(t, opener((c) async => await FaceGate.ensure(r, c)));
        await openIt(t);
        expect(
          find.text(FaceGateStrings.verifyBody(r)),
          findsOneWidget,
          reason: r.name,
        );
        await t.tap(find.text(FaceGateStrings.notNow));
        await settle(t);
      }
      expect(
        FaceGateStrings.verifyBody(FaceGateReason.createRide),
        contains('rides'),
      );
    });

    testWidgets(
      'gate_04: fewer than 2 photos opens Add photos, not the check',
      (t) async {
        put(_me('None', photos: 1, gate: true));
        await pumpAt(
          t,
          opener(
            (c) async => await FaceGate.ensure(FaceGateReason.createEvent, c),
          ),
        );
        await openIt(t);
        expect(find.text(FaceGateStrings.photosTitle), findsOneWidget);
        await t.tap(find.text(FaceGateStrings.addPhotos));
        await settle(t);
        expect(calls, ['photos']);
      },
    );

    testWidgets(
      'gate_05: under review has one OK button and a short wait line, nothing about the check',
      (t) async {
        put(_me('Review', gate: true));
        await pumpAt(
          t,
          opener((c) async => await FaceGate.ensure(FaceGateReason.join, c)),
        );
        await openIt(t);
        expect(find.text(FaceGateStrings.reviewTitle), findsOneWidget);
        expect(find.text(FaceGateStrings.reviewBody), findsOneWidget);
        expect(find.text(FaceGateStrings.reviewTime), findsOneWidget);
        expect(find.byType(WhitePillButton), findsNothing);
        for (final s in [
          FaceGateStrings.reviewBody,
          FaceGateStrings.verifyTitle,
          FaceGateStrings.photosBody,
        ]) {
          expect(s.toLowerCase(), isNot(contains('passed')));
          expect(s.toLowerCase(), isNot(contains('automatic')));
        }
        await t.tap(find.text(FaceGateStrings.ok));
        await settle(t);
        expect(calls, isEmpty);
      },
    );

    testWidgets('a second tap while the sheet is up is ignored', (t) async {
      put(_me('None', gate: true));
      final results = <bool>[];
      await pumpAt(
        t,
        opener((c) async {
          unawaited(FaceGate.ensure(FaceGateReason.join, c).then(results.add));
          results.add(await FaceGate.ensure(FaceGateReason.join, c));
        }),
      );
      await openIt(t);
      expect(results, [false]);
      expect(find.text(FaceGateStrings.verifyTitle), findsOneWidget);
    });

    testWidgets(
      'server refusal with the gate unknown still opens the right sheet',
      (t) async {
        put(_me('None'));
        final f = OutingFailure.fromRefusal(
          type: 'FaceVerifyRequired',
          status: 403,
          data: {'state': 'NeedsPhotos'},
        );
        await pumpAt(
          t,
          opener(
            (c) async => await FaceGate.handleRefusal(
              f,
              FaceGateReason.createRide,
              context: c,
            ),
          ),
        );
        await openIt(t);
        expect(find.text(FaceGateStrings.photosTitle), findsOneWidget);
        expect(FaceGate.gateOn, isTrue);
      },
    );
  });

  group('create gate', () {
    testWidgets(
      'ItemLimitGate.ensureCanCreate stops an unverified traveller when the gate is on, before the limit check',
      (t) async {
        put(_me('None', gate: true));
        var limitReads = 0;
        ItemLimitGate.limits = () {
          limitReads++;
          return seekerLimits();
        };
        bool? result;
        await pumpAt(
          t,
          opener(
            (c) async =>
                result = await ItemLimitGate.ensureCanCreate(ItemKind.event, c),
          ),
        );
        await openIt(t);
        expect(
          find.text(FaceGateStrings.verifyBody(FaceGateReason.createEvent)),
          findsOneWidget,
        );
        await t.tap(find.text(FaceGateStrings.notNow));
        await settle(t);
        expect(result, isFalse);
        expect(limitReads, 0);
      },
    );

    test('ensureCanCreate is untouched while the gate is off', () async {
      put(_me('None'));
      ItemLimitGate.limits = () => seekerLimits();
      expect(await ItemLimitGate.ensureCanCreate(ItemKind.plan), isTrue);
    });
  });

  group('after approval and photo change', () {
    testWidgets(
      'gate_07: the tick arriving while stopped opens the back screen once; its button returns to the action',
      (t) async {
        final me = put(_me('Review', gate: true));
        await pumpPhoneApp(t);
        FaceGatePending.reason = FaceGateReason.join;
        me.applyFaceStatus('Verified');
        await settle(t);
        expect(find.text(FaceGateStrings.verifiedTitle), findsOneWidget);
        expect(
          find.text(FaceGateStrings.verifiedButton(FaceGateReason.join)),
          findsOneWidget,
        );
        expect(FaceGatePending.reason, isNull);
        await t.tap(find.byKey(FaceBackToActionScreen.buttonKey));
        await settle(t);
        expect(find.text(FaceGateStrings.verifiedTitle), findsNothing);
      },
    );

    testWidgets(
      'gate: Verify now keeps the action for the later approval; Not now drops it',
      (t) async {
        put(_me('None', gate: true));
        var opened = 0;
        FaceGateActions.openVerify = () async => opened++;
        await pumpAt(
          t,
          opener((c) async => await FaceGate.ensure(FaceGateReason.join, c)),
        );
        await openIt(t);
        await t.tap(find.text(FaceGateStrings.verifyNow));
        await settle(t);
        expect(opened, 1);
        expect(FaceGatePending.reason, FaceGateReason.join);
        await openIt(t);
        await t.tap(find.text(FaceGateStrings.notNow));
        await settle(t);
        expect(FaceGatePending.reason, isNull);
      },
    );

    test('no screen when nothing was pending', () {
      FaceGatePending.statusChanged('Review', 'Verified');
      expect(FaceGatePending.reason, isNull);
    });

    testWidgets('re-verify prompt only when a verified user lost the tick', (
      t,
    ) async {
      final me = put(_me('Verified', gate: true));
      me.afterRefresh = _me('None', gate: true);
      await pumpAt(
        t,
        opener((c) async => await FaceGate.offerReverify(c, wasVerified: true)),
      );
      await openIt(t);
      expect(find.text(FaceGateStrings.reverifyTitle), findsOneWidget);
      expect(find.byType(WhitePillButton), findsOneWidget);
      await t.tap(find.text(FaceGateStrings.verifyNow));
      await settle(t);
      expect(calls, ['verify']);

      me.afterRefresh = _me('Verified', gate: true);
      await openIt(t);
      expect(find.text(FaceGateStrings.reverifyTitle), findsNothing);
      await t.pumpAndSettle();
      expect(
        await FaceGate.offerReverify(
          t.element(find.byKey(const ValueKey('open'))),
          wasVerified: false,
        ),
        isFalse,
      );
    });
  });
}

Future<void> pumpPhoneApp(WidgetTester t) =>
    pumpAt(t, const Scaffold(body: SizedBox()));

class _GateApi extends SocialMeApi {
  const _GateApi(this.gate);

  final bool gate;

  @override
  Future<BuddyResult<SocialMe>> me() async => BuddyOk(SocialMe(faceGate: gate));
}
