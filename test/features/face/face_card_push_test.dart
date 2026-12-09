import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/notification_types.dart';
import 'package:bakhli/features/face/face_controller.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_profile_card.dart';
import 'package:bakhli/features/face/face_push.dart';
import 'package:bakhli/features/face/face_strings.dart';
import 'package:bakhli/features/social/a/profile/seeker_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../friends/friends_test_kit.dart';
import '../social/shared/social_test_support.dart';
import 'face_fakes.dart';

final _pages = [
  GetPage(
    name: AppRoutes.faceVerify,
    page: () => const Scaffold(body: Text('FACE PAGE')),
  ),
];

Future<void> _profile(
  WidgetTester t,
  SocialFakeServer server,
  String status,
) async {
  final me = meJson()..['faceStatus'] = status;
  await putMe(server, me: me);
  await pumpSocial(
    t,
    const SeekerProfileScreen(),
    size: const Size(392, 2400),
    pages: _pages,
  );
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  group('card view', () {
    testWidgets(
      'four states, each with its own text; only "not verified" has a chevron and a tap',
      (t) async {
        var taps = 0;
        final cases = <FaceCardState, (String, String)>{
          FaceCardState.notVerified: (
            FaceStrings.cardNotVerifiedTitle,
            FaceStrings.cardNotVerifiedLine,
          ),
          FaceCardState.review: (
            FaceStrings.cardReviewTitle,
            FaceStrings.cardReviewLine,
          ),
          FaceCardState.verified: (
            FaceStrings.cardVerifiedTitle,
            FaceStrings.cardVerifiedLine,
          ),
          FaceCardState.triesUsed: (
            FaceStrings.cardTriesTitle,
            FaceStrings.cardTriesLine,
          ),
        };
        for (final e in cases.entries) {
          await pumpSocial(
            t,
            FaceProfileCardView(
              key: UniqueKey(),
              state: e.key,
              onTap: e.key == FaceCardState.notVerified ? () => taps++ : null,
            ),
            size: const Size(392, 300),
          );
          expect(find.text(e.value.$1), findsOneWidget, reason: '${e.key}');
          expect(find.text(e.value.$2), findsOneWidget);
          expect(
            find.byKey(FaceProfileCardView.chevronKey),
            e.key == FaceCardState.notVerified ? findsOneWidget : findsNothing,
          );
          expect(
            find.byKey(FaceProfileCardView.tickKey),
            e.key == FaceCardState.verified ? findsOneWidget : findsNothing,
          );
        }
        await pumpSocial(
          t,
          FaceProfileCardView(
            key: UniqueKey(),
            state: FaceCardState.notVerified,
            onTap: () => taps++,
          ),
          size: const Size(392, 300),
        );
        await t.tap(find.byType(FaceProfileCardView));
        expect(taps, 1);
      },
    );

    testWidgets('verified shows the date when the status gave it', (t) async {
      await pumpSocial(
        t,
        FaceProfileCardView(
          state: FaceCardState.verified,
          verifiedAt: DateTime(2026, 12, 9, 12),
        ),
        size: const Size(392, 300),
      );
      expect(find.text('Verified on 9 Dec 2026'), findsOneWidget);
    });

    test('status to card state', () {
      final now = DateTime.utc(2026, 12, 10, 12);
      FaceStatusInfo info(int tries, {DateTime? next}) =>
          FaceStatusInfo(status: 'Rejected', triesLeft: tries, nextTryAt: next);
      expect(
        FaceProfileCard.stateOf('None', null, now),
        FaceCardState.notVerified,
      );
      expect(
        FaceProfileCard.stateOf('Checking', null, now),
        FaceCardState.review,
      );
      expect(
        FaceProfileCard.stateOf('Review', null, now),
        FaceCardState.review,
      );
      expect(
        FaceProfileCard.stateOf('Verified', null, now),
        FaceCardState.verified,
      );
      expect(
        FaceProfileCard.stateOf('Rejected', null, now),
        FaceCardState.notVerified,
        reason: 'tries unknown yet: the card still opens the flow',
      );
      expect(
        FaceProfileCard.stateOf('Rejected', info(2), now),
        FaceCardState.notVerified,
      );
      expect(
        FaceProfileCard.stateOf('Rejected', info(0), now),
        FaceCardState.triesUsed,
      );
      expect(
        FaceProfileCard.stateOf(
          'Rejected',
          info(0, next: now.add(const Duration(hours: 3))),
          now,
        ),
        FaceCardState.triesUsed,
      );
      expect(
        FaceProfileCard.stateOf(
          'Rejected',
          info(0, next: now.subtract(const Duration(minutes: 1))),
          now,
        ),
        FaceCardState.notVerified,
        reason: 'tries reset: tappable again',
      );
    });

    test('forget clears the cached status of the last account', () async {
      final c = FaceCardController(api: FakeFaceApi());
      c.info.value = const FaceStatusInfo(status: 'Verified');
      c.forget();
      expect(c.info.value, isNull);
    });
  });

  group('card on the Profile tab', () {
    testWidgets(
      'a new user: the card is there, asks nothing of the face route, and a tap opens /face-verify',
      (t) async {
        final server = installServer();
        await _profile(t, server, 'None');
        expect(find.byKey(FaceProfileCard.cardKey), findsOneWidget);
        expect(find.text(FaceStrings.cardNotVerifiedTitle), findsOneWidget);
        expect(server.calls('GET', '/face/status'), isEmpty);
        await t.ensureVisible(find.byType(FaceProfileCardView));
        await t.pump();
        await t.tap(find.byType(FaceProfileCardView));
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        expect(find.text('FACE PAGE'), findsOneWidget);
      },
    );

    testWidgets('under review and checking: no tap, no status call', (t) async {
      final server = installServer();
      await _profile(t, server, 'Review');
      expect(find.text(FaceStrings.cardReviewTitle), findsOneWidget);
      expect(find.byKey(FaceProfileCardView.chevronKey), findsNothing);
      expect(server.calls('GET', '/face/status'), isEmpty);
    });

    testWidgets('verified reads the date once from the status and shows it', (
      t,
    ) async {
      final server = installServer();
      server.on('GET', '/face/status', {
        'status': 'Verified',
        'verifiedAt': DateTime(2026, 12, 9, 12).toUtc().toIso8601String(),
        'triesLeft': 3,
        'photoCount': 2,
      });
      await _profile(t, server, 'Verified');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(FaceStrings.cardVerifiedTitle), findsOneWidget);
      expect(find.text('Verified on 9 Dec 2026'), findsOneWidget);
      expect(server.calls('GET', '/face/status'), hasLength(1));
    });

    testWidgets(
      'verified while the status route is switched off keeps the card, with the plain line',
      (t) async {
        final server = installServer();
        server.refuse('GET', '/face/status', status: 503, type: 'FaceDisabled');
        await _profile(t, server, 'Verified');
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text(FaceStrings.cardVerifiedTitle), findsOneWidget);
        expect(find.text(FaceStrings.cardVerifiedLine), findsOneWidget);
      },
    );

    testWidgets(
      'rejected with no tries left shows the tries card; with tries left it still opens the flow',
      (t) async {
        var server = installServer();
        server.on('GET', '/face/status', {
          'status': 'Rejected',
          'triesLeft': 0,
          'photoCount': 2,
        });
        await _profile(t, server, 'Rejected');
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text(FaceStrings.cardTriesTitle), findsOneWidget);
        expect(find.byKey(FaceProfileCardView.chevronKey), findsNothing);
        Get.reset();
        server = installServer();
        server.on('GET', '/face/status', {
          'status': 'Rejected',
          'triesLeft': 2,
          'photoCount': 2,
        });
        await _profile(t, server, 'Rejected');
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text(FaceStrings.cardNotVerifiedTitle), findsOneWidget);
        expect(find.byKey(FaceProfileCardView.chevronKey), findsOneWidget);
      },
    );

    testWidgets('a status change from a push changes the card at once', (
      t,
    ) async {
      final server = installServer();
      await _profile(t, server, 'None');
      server.on('GET', '/social/me', (meJson()..['faceStatus'] = 'Review'));
      FacePush.onPush(NotificationTypeKeys.faceUnderReviewWire);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(FaceStrings.cardReviewTitle), findsOneWidget);
    });
  });

  group('push', () {
    test(
      'every wire value and hub type of CONTRACT_B 0.7 maps to the status it leaves',
      () {
        final table = <String, String>{
          'face_verified': 'Verified',
          'FaceVerified': 'Verified',
          'face_under_review': 'Review',
          'FaceUnderReview': 'Review',
          'face_not_passed': 'Rejected',
          'FaceNotPassed': 'Rejected',
          'face_rejected': 'Rejected',
          'FaceRejected': 'Rejected',
          'face_retake': 'None',
          'FaceRetake': 'None',
        };
        for (final e in table.entries) {
          expect(FacePush.statusFor(e.key), e.value, reason: e.key);
          expect(FacePush.handles(e.key), isTrue);
        }
        for (final other in [
          'face_review_waiting',
          'broadcast',
          'chat_message',
          null,
          '',
        ]) {
          expect(FacePush.handles(other), isFalse, reason: '$other');
        }
      },
    );

    test('a push with nobody listening does nothing and never throws', () {
      FacePush.onPush('face_verified');
      FacePush.onPush(null);
      FacePush.onPush('broadcast');
    });

    test('a push wakes an open flow', () async {
      final r = Rig()..api.lastStatus = StatusAnswer.of('Review');
      Get.put<FaceController>(r.controller);
      await r.controller.open();
      expect(r.phase, FacePhase.review);
      r.api.lastStatus = StatusAnswer.verified();
      FacePush.onPush('face_verified');
      await pumpEventQueue();
      expect(r.phase, FacePhase.verified);
    });

    test('the five notification types are the server wire values', () {
      expect(NotificationTypeKeys.faceNotPassedWire, 'face_not_passed');
      expect(NotificationTypeKeys.faceUnderReviewWire, 'face_under_review');
      expect(NotificationTypeKeys.faceVerifiedWire, 'face_verified');
      expect(NotificationTypeKeys.faceRejectedWire, 'face_rejected');
      expect(NotificationTypeKeys.faceRetakeWire, 'face_retake');
      for (final t in [
        NotificationTypeKeys.faceNotPassed,
        NotificationTypeKeys.faceUnderReview,
        NotificationTypeKeys.faceVerified,
        NotificationTypeKeys.faceRejected,
        NotificationTypeKeys.faceRetake,
      ]) {
        expect(NotificationTypeKeys.toWire(t), startsWith('face_'));
      }
    });
  });
}
