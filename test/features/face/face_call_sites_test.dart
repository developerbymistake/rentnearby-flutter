import 'dart:io';

import 'package:bakhli/features/face/face_gate.dart';
import 'package:bakhli/features/face/face_gate_sheet.dart';
import 'package:bakhli/features/face/face_gate_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/join_cta.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../outings/requests/join_cta_test.dart' show page, pageCard, pageViewer;
import '../outings/requests/requests_test_kit.dart';

// APP-50 / APP-51 / APP-52: the REAL call sites honour the gate. face_gate_test proves FaceGate.ensure through an opener widget; these
// prove that join_cta, the Trips tiles and the create screen still call it (deleting the call turns a test red).
class _Me extends SocialMeController {
  _Me(SocialMe first) : super(api: const SocialMeApi()) {
    me.value = first;
  }

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshQuiet() async {}

  @override
  Future<void> refreshOnShow() async {}
}

String _src(String path) => File(path).readAsStringSync();

void main() {
  late RequestsKit kit;

  setUp(() {
    Get.reset();
    FaceGate.debugReset();
    FaceGateActions.debugReset();
    ItemLimitGate.debugReset();
    OutingLimitPrompt.debugReset();
    kit = RequestsKit();
    kit.t.when(
      'POST',
      OutingPaths.joinRequests(tripId),
      (_) => envelope(sample('join_result_requested.json')),
    );
  });

  tearDown(() {
    FaceGate.debugReset();
    FaceGateActions.debugReset();
    ItemLimitGate.debugReset();
    OutingLimitPrompt.debugReset();
    Get.reset();
  });

  Future<void> tapJoin(WidgetTester t) async {
    await pumpRequests(
      t,
      page(
        pageCard('outing_page_visitor.json'),
        viewer: pageViewer('outing_page_visitor.json'),
      ),
    );
    await t.tap(find.byKey(JoinCta.buttonKey));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
  }

  group('join tap (APP-52)', () {
    testWidgets(
      'gate on and not verified: the verify sheet opens and nothing is posted',
      (t) async {
        Get.put<SocialMeController>(
          _Me(
            const SocialMe(faceStatus: 'None', photoCount: 3, faceGate: true),
          ),
        );
        await tapJoin(t);
        expect(find.text(FaceGateStrings.verifyTitle), findsOneWidget);
        expect(
          find.text(FaceGateStrings.verifyBody(FaceGateReason.join)),
          findsOneWidget,
        );
        expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)), isEmpty);
        expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
      },
    );

    testWidgets(
      'gate on and fewer than 2 photos: the Add photos sheet, nothing posted',
      (t) async {
        Get.put<SocialMeController>(
          _Me(
            const SocialMe(faceStatus: 'None', photoCount: 1, faceGate: true),
          ),
        );
        await tapJoin(t);
        expect(find.text(FaceGateStrings.photosTitle), findsOneWidget);
        expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)), isEmpty);
      },
    );

    testWidgets('gate on and under review: the waiting sheet, nothing posted', (
      t,
    ) async {
      Get.put<SocialMeController>(
        _Me(
          const SocialMe(faceStatus: 'Review', photoCount: 3, faceGate: true),
        ),
      );
      await tapJoin(t);
      expect(find.text(FaceGateStrings.reviewTitle), findsOneWidget);
      expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)), isEmpty);
    });

    testWidgets(
      'gate on and verified: the request is posted once and no sheet opens',
      (t) async {
        Get.put<SocialMeController>(
          _Me(
            const SocialMe(
              faceStatus: 'Verified',
              photoCount: 3,
              faceGate: true,
            ),
          ),
        );
        await tapJoin(t);
        expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)).length, 1);
        expect(find.byType(FaceGateSheet), findsNothing);
        await drainToasts(t);
      },
    );

    testWidgets(
      'gate off: an unverified traveller is never stopped by the app',
      (t) async {
        Get.put<SocialMeController>(
          _Me(
            const SocialMe(faceStatus: 'None', photoCount: 3, faceGate: false),
          ),
        );
        await tapJoin(t);
        expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)).length, 1);
        expect(find.text(FaceGateStrings.verifyTitle), findsNothing);
        await drainToasts(t);
      },
    );

    testWidgets(
      'gate unknown and the server refuses 403 FaceVerifyRequired: the right sheet opens and the button stays',
      (t) async {
        Get.put<SocialMeController>(
          _Me(const SocialMe(faceStatus: 'None', photoCount: 3)),
        );
        kit.t.when(
          'POST',
          OutingPaths.joinRequests(tripId),
          (c) => throw refusal(c.path, 403, 'FaceVerifyRequired', {
            'state': 'UnderReview',
          }),
        );
        await tapJoin(t);
        expect(kit.callsTo('POST', OutingPaths.joinRequests(tripId)).length, 1);
        expect(find.text(FaceGateStrings.reviewTitle), findsOneWidget);
        expect(FaceGate.gateOn, isTrue);
        await t.tap(find.text(FaceGateStrings.ok));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text(OutingStrings.requestToJoin), findsOneWidget);
      },
    );
  });

  group('call sites keep the gate in the right order (source pins)', () {
    test(
      'join_cta asks the gate before it posts, and a refusal goes to the limit prompt',
      () {
        final s = _src('lib/features/outings/requests/join_cta.dart');
        final send = s.substring(s.indexOf('Future<void> _send()'));
        expect(
          send.indexOf('FaceGate.ensure(FaceGateReason.join'),
          greaterThan(0),
        );
        expect(
          send.indexOf('FaceGate.ensure(FaceGateReason.join'),
          lessThan(send.indexOf('_join.send(')),
        );
        expect(s, contains('OutingLimitPrompt.show('));
      },
    );

    test(
      'the Trips tab gates the four outing tiles and leaves Stays and Taxi alone',
      () {
        final s = _src('lib/features/trip/screens/trips_discovery_screen.dart');
        final map = s.substring(
          s.indexOf('_gateReason('),
          s.indexOf('Future<void> _open('),
        );
        for (final pair in const {
          'plansHub': 'createPlan',
          'eventsHub': 'createEvent',
          'ridesHub': 'createRide',
          'feed': 'join',
        }.entries) {
          expect(
            map,
            contains(
              'OutingRouteNames.${pair.key} => FaceGateReason.${pair.value}',
            ),
          );
        }
        expect(map, isNot(contains('stayBrowse')));
        expect(map, isNot(contains('taxiBrowse')));
        final open = s.substring(s.indexOf('Future<void> _open('));
        expect(
          open.indexOf('FaceGate.ensure('),
          lessThan(open.indexOf('OutingNav.openHub(')),
        );
      },
    );

    test(
      'the create screen turns a FaceVerifyRequired refusal into the gate sheet for its own kind and teaches a success',
      () {
        final s = _src('lib/features/outings/create/outing_create_screen.dart');
        expect(s, contains('case OutingFaceVerifyRequired():'));
        expect(
          s,
          contains('FaceGate.handleRefusal(f, FaceGateReason.create(kind)'),
        );
        expect(s, contains('FaceGate.noteAccepted()'));
      },
    );

    test('the item gate asks the face gate before the limit check', () {
      final s = _src('lib/features/plan_limits/item_limit_gate.dart');
      expect(s, contains('FaceGate.ensure('));
    });
  });
}
