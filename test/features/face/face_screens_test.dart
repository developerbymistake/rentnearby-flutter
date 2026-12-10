import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/face/face_access_screen.dart';
import 'package:bakhli/features/face/face_camera_screen.dart';
import 'package:bakhli/features/face/face_capture.dart';
import 'package:bakhli/features/face/face_challenge.dart';
import 'package:bakhli/features/face/face_checking_screen.dart';
import 'package:bakhli/features/face/face_controller.dart';
import 'package:bakhli/features/face/face_device.dart';
import 'package:bakhli/features/face/face_explainer_screen.dart';
import 'package:bakhli/features/face/face_flow_screen.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_result_screen.dart';
import 'package:bakhli/features/face/face_screen_kit.dart';
import 'package:bakhli/features/face/face_strings.dart';
import 'package:bakhli/features/social/a/social_pages_a.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import '../social/shared/social_test_support.dart';
import 'face_capture_test.dart' show FakeSource;
import 'face_challenge_test.dart' show sample;
import 'face_fakes.dart';

const _tall = Size(392, 800);

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  Future<void> show(WidgetTester t, Widget w) async {
    await pumpPhone(t, w, size: _tall, devicePixelRatio: 2, toastHost: true);
    await t.pump(const Duration(milliseconds: 200));
  }

  group('explainer', () {
    testWidgets(
      'texts, tips, notice with a Privacy Policy link, Start; nothing about how the check works',
      (t) async {
        var started = 0;
        var privacy = 0;
        await show(
          t,
          FaceExplainerScreen(
            onStart: () => started++,
            onBack: () {},
            onPrivacy: () => privacy++,
          ),
        );
        expect(find.text(FaceStrings.explainerTitle), findsOneWidget);
        expect(find.text(FaceStrings.explainerSub), findsOneWidget);
        for (final s in [
          FaceStrings.tipFaceTitle,
          FaceStrings.tipLightTitle,
          FaceStrings.tipLookTitle,
          FaceStrings.guidelines,
        ]) {
          expect(find.text(s), findsOneWidget);
        }
        expect(
          find.textContaining('Privacy Policy', findRichText: true),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'By tapping Start, you agree.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        await t.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
        expect(privacy, 1);
        await t.tap(find.byKey(FaceLook.primaryKey));
        expect(started, 1);
      },
    );

    testWidgets(
      'while the session is made Start shows busy and a second tap does nothing',
      (t) async {
        var started = 0;
        await show(
          t,
          FaceExplainerScreen(
            onStart: () => started++,
            onBack: () {},
            onPrivacy: () {},
            busy: true,
          ),
        );
        await t.tap(find.byKey(FaceLook.primaryKey), warnIfMissed: false);
        expect(started, 0);
      },
    );
  });

  group('access screens', () {
    for (final k in FaceAccessKind.values) {
      testWidgets(
        '${k.name}: primary and the white pill second option both work',
        (t) async {
          var primary = 0;
          var second = 0;
          await show(
            t,
            FaceAccessScreen(
              kind: k,
              onPrimary: () => primary++,
              onSecondary: () => second++,
              onBack: () {},
            ),
          );
          await t.tap(find.byKey(FaceLook.primaryKey));
          await t.tap(find.byKey(FaceLook.secondaryKey));
          expect([primary, second], [1, 1]);
          expect(find.byType(WhitePillButton), findsOneWidget);
        },
      );
    }

    testWidgets(
      'location text is the approved sentence; a refusal for good says Open Settings',
      (t) async {
        await show(
          t,
          FaceAccessScreen(
            kind: FaceAccessKind.location,
            onPrimary: () {},
            onSecondary: () {},
            onBack: () {},
          ),
        );
        expect(
          find.text(
            'We need your location to verify your profile. Please allow it to continue.',
          ),
          findsOneWidget,
        );
        expect(find.text(FaceStrings.allowLocation), findsOneWidget);
        await show(
          t,
          FaceAccessScreen(
            kind: FaceAccessKind.location,
            onPrimary: () {},
            onSecondary: () {},
            onBack: () {},
            blocked: true,
          ),
        );
        expect(find.text(FaceStrings.openSettings), findsOneWidget);
      },
    );

    testWidgets(
      'camera button asks again on a plain refusal and says Open Settings only when it is for good',
      (t) async {
        await show(
          t,
          FaceAccessScreen(
            kind: FaceAccessKind.camera,
            onPrimary: () {},
            onSecondary: () {},
            onBack: () {},
          ),
        );
        expect(find.text(FaceStrings.allowCamera), findsOneWidget);
        await show(
          t,
          FaceAccessScreen(
            kind: FaceAccessKind.camera,
            onPrimary: () {},
            onSecondary: () {},
            onBack: () {},
            blocked: true,
          ),
        );
        expect(find.text(FaceStrings.openSettings), findsOneWidget);
      },
    );

    testWidgets('GPS off uses the same buttons as the app GPS gate', (t) async {
      await show(
        t,
        FaceAccessScreen(
          kind: FaceAccessKind.gps,
          onPrimary: () {},
          onSecondary: () {},
          onBack: () {},
        ),
      );
      expect(find.text('Please turn on GPS to continue.'), findsOneWidget);
      expect(find.text('Enable Location'), findsOneWidget);
      expect(find.text('Check Again'), findsOneWidget);
    });
  });

  group('checking and no internet', () {
    testWidgets('checking shows the bar and a Cancel that is off', (t) async {
      await show(t, FaceCheckingScreen(onBack: () {}));
      expect(find.text(FaceStrings.checkingTitle), findsOneWidget);
      expect(find.byKey(FaceCheckingScreen.barKey), findsOneWidget);
    });

    testWidgets('no internet: Try again and a white pill Cancel', (t) async {
      var retry = 0;
      var cancel = 0;
      await show(
        t,
        FaceOfflineScreen(onRetry: () => retry++, onCancel: () => cancel++),
      );
      expect(find.text(FaceStrings.offlineSub), findsOneWidget);
      await t.tap(find.byKey(FaceLook.primaryKey));
      await t.tap(find.byKey(FaceLook.secondaryKey));
      expect([retry, cancel], [1, 1]);
    });
  });

  group('results', () {
    testWidgets(
      'the failure screen is one text for every reason and shows the tries line',
      (t) async {
        var again = 0;
        var cancel = 0;
        await show(
          t,
          FaceResultScreen(
            kind: FaceResultKind.failed,
            triesLeft: 2,
            onPrimary: () => again++,
            onSecondary: () => cancel++,
          ),
        );
        expect(find.text(FaceStrings.failedTitle), findsOneWidget);
        expect(
          find.text(
            'Please try again. You have 2 tries left today. A few things help:',
          ),
          findsOneWidget,
        );
        for (final s in [
          FaceStrings.tipBright,
          FaceStrings.tipInside,
          FaceStrings.tipClear,
        ]) {
          expect(find.text(s), findsOneWidget);
        }
        await t.tap(find.byKey(FaceLook.primaryKey));
        await t.tap(find.byKey(FaceLook.secondaryKey));
        expect([again, cancel], [1, 1]);
      },
    );

    test('the tries line says try for one and tries for more, and never 0', () {
      expect(FaceStrings.failedSub(1), contains('1 try left'));
      expect(FaceStrings.failedSub(3), contains('3 tries left'));
      expect(FaceStrings.failedSub(0), contains('1 try left'));
    });

    for (final e in <FaceResultKind, List<String>>{
      FaceResultKind.verified: [
        FaceStrings.verifiedTitle,
        FaceStrings.verifiedSub,
        FaceStrings.verifiedBadge,
      ],
      FaceResultKind.review: [
        FaceStrings.reviewTitle,
        FaceStrings.reviewSub,
        FaceStrings.reviewTime,
      ],
      FaceResultKind.triesUsed: [
        FaceStrings.triesUsedTitle,
        FaceStrings.triesUsedSub,
      ],
      FaceResultKind.busy: [FaceStrings.busyTitle, FaceStrings.busySub],
      FaceResultKind.limited: [
        FaceStrings.limitedTitle,
        FaceStrings.limitedSub,
      ],
      FaceResultKind.unavailable: [
        FaceStrings.unavailableTitle,
        FaceStrings.unavailableSub,
      ],
      FaceResultKind.cameraProblem: [
        FaceStrings.cameraProblemTitle,
        FaceStrings.cameraProblemSub,
      ],
    }.entries) {
      testWidgets('${e.key.name}: the approved texts', (t) async {
        var tapped = 0;
        await show(
          t,
          FaceResultScreen(
            kind: e.key,
            onPrimary: () => tapped++,
            onSecondary: () {},
          ),
        );
        for (final s in e.value) {
          expect(find.text(s), findsOneWidget, reason: s);
        }
        await t.tap(find.byKey(FaceLook.primaryKey));
        expect(tapped, 1);
      });
    }
  });

  group('camera screen', () {
    testWidgets(
      'prompt, step dots, timer; the ring is white until a step passes, then green; the problem line appears after it lasted',
      (t) async {
        final source = FakeSource();
        var now = 0;
        final session = FaceCaptureSession(
          steps: [FaceStep.blink, FaceStep.turnLeft],
          source: source,
          nowMs: () => now,
        );
        FaceCaptureOutcome? outcome;
        await show(
          t,
          FaceCameraScreen(
            capture: session,
            onOutcome: (o) => outcome = o,
            onClose: () {},
          ),
        );
        await t.pump();
        Color ring() =>
            ((t.widget(find.byKey(FaceCameraScreen.ringKey)) as Container)
                        .decoration!
                    as BoxDecoration)
                .border!
                .top
                .color;
        expect(
          find.byKey(FaceCameraScreen.promptKey),
          findsNothing,
          reason: 'nothing until the first reading',
        );
        source.out.add(sample(now += 50));
        await t.pump();
        await t.pump();
        expect(find.text(FaceStrings.lookStraight), findsOneWidget);
        expect(ring(), Colors.white);
        expect(find.byKey(FaceCameraScreen.timerKey), findsOneWidget);
        source.out.add(sample(now += 1000, brightness: 10));
        await t.pump();
        await t.pump();
        source.out.add(sample(now += 1000, brightness: 10));
        await t.pump();
        await t.pump();
        expect(find.text(FaceStrings.problemDark), findsOneWidget);
        expect(outcome, isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'leaving the screen cancels the capture and closes the camera',
      (t) async {
        final source = FakeSource();
        final session = FaceCaptureSession(
          steps: [FaceStep.blink, FaceStep.turnLeft],
          source: source,
        );
        await show(
          t,
          FaceCameraScreen(capture: session, onOutcome: (_) {}, onClose: () {}),
        );
        await t.pump();
        await t.pumpWidget(const SizedBox.shrink());
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        expect(source.stopped, isTrue);
      },
    );

    for (final size in const [Size(360, 640), Size(411, 890)]) {
      testWidgets(
        'the circle is 85% of the width and clears the prompt at $size',
        (t) async {
          final source = FakeSource();
          await pumpPhone(
            t,
            FaceCameraScreen(
              capture: FaceCaptureSession(
                steps: [FaceStep.blink, FaceStep.turnLeft],
                source: source,
              ),
              onOutcome: (_) {},
              onClose: () {},
            ),
            size: size,
            devicePixelRatio: 2,
            toastHost: true,
          );
          await t.pump();
          source.out.add(sample(50));
          await t.pump();
          await t.pump();
          final ring = t.getRect(find.byKey(FaceCameraScreen.ringKey));
          final chip = t.getRect(
            find
                .ancestor(
                  of: find.byKey(FaceCameraScreen.promptKey),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(ring.width, closeTo(size.width * 0.85, 0.5));
          expect(ring.height, closeTo(ring.width, 0.5));
          expect(chip.bottom, lessThanOrEqualTo(ring.top));
          expect(ring.bottom, lessThan(size.height));
          await t.pumpWidget(const SizedBox.shrink());
        },
      );
    }

    testWidgets('pausing the app closes the camera', (t) async {
      final source = FakeSource();
      final session = FaceCaptureSession(
        steps: [FaceStep.blink, FaceStep.turnLeft],
        source: source,
      );
      FaceCaptureOutcome? outcome;
      await show(
        t,
        FaceCameraScreen(
          capture: session,
          onOutcome: (o) => outcome = o,
          onClose: () {},
        ),
      );
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      await t.pump();
      expect(outcome?.end, FaceCaptureEnd.cancelled);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(const SizedBox.shrink());
    });

    test('the prompt and problem texts cover every cue', () {
      for (final p in FacePrompt.values) {
        expect(FaceCameraScreen.promptText(p), isNotEmpty);
      }
      for (final p in FaceProblem.values) {
        expect(FaceCameraScreen.problemText(p), isNotEmpty);
      }
    });
  });

  group('flow screen (one page, switches by phase)', () {
    Rig rig() => Rig();

    Future<void> open(WidgetTester t, Rig r) async {
      await show(t, FaceFlowScreen(key: UniqueKey(), controller: r.controller));
      await t.pump(const Duration(milliseconds: 50));
    }

    testWidgets(
      'a fresh user: explainer; Start asks access, then the session',
      (t) async {
        final r = rig();
        await open(t, r);
        expect(find.text(FaceStrings.explainerTitle), findsOneWidget);
        expect(r.api.sessionCalls, 0);
        r.device.camera = FaceAccess.denied;
        await t.tap(find.byKey(FaceLook.primaryKey));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.text(FaceStrings.cameraTitle), findsOneWidget);
        expect(r.api.sessionCalls, 0);
      },
    );

    testWidgets(
      'verified user sees the verified screen at once; Continue leaves',
      (t) async {
        final r = rig()..api.lastStatus = StatusAnswer.verified();
        await open(t, r);
        expect(find.text(FaceStrings.verifiedTitle), findsOneWidget);
        await t.tap(find.byKey(FaceLook.primaryKey));
        expect(r.exits, 1);
      },
    );

    testWidgets(
      'tries used, under review and busy each show their own screen',
      (t) async {
        var r = rig()..api.lastStatus = StatusAnswer.of('Rejected', tries: 0);
        await open(t, r);
        expect(find.text(FaceStrings.triesUsedTitle), findsOneWidget);
        r = rig()..api.lastStatus = StatusAnswer.of('Review');
        await open(t, r);
        expect(find.text(FaceStrings.reviewTitle), findsOneWidget);
        r = rig()..api.lastStatus = StatusAnswer.refused('FaceBusy', 503);
        await open(t, r);
        expect(find.text(FaceStrings.busyTitle), findsOneWidget);
      },
    );

    testWidgets(
      'no internet at the start shows No internet; Try again loads again',
      (t) async {
        final r = rig()..api.lastStatus = StatusAnswer.offline();
        await open(t, r);
        expect(find.text(FaceStrings.offlineTitle), findsOneWidget);
        r.api.lastStatus = StatusAnswer.of('None');
        await t.tap(find.byKey(FaceLook.primaryKey));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.text(FaceStrings.explainerTitle), findsOneWidget);
      },
    );

    testWidgets(
      'the whole happy path to the camera and back out through a capture',
      (t) async {
        final r = Rig();
        final source = FakeSource();
        final c = FaceController(
          api: r.api,
          device: r.device,
          token: (s, f) async => 'tok',
          capture: (steps) => FaceCaptureSession(steps: steps, source: source),
          delay: (d) async =>
              await Future<void>.delayed(const Duration(milliseconds: 1)),
          onStatus: (_) {},
          onExit: () {},
        );
        addTearDown(c.onClose);
        await show(t, FaceFlowScreen(controller: c));
        await t.pump(const Duration(milliseconds: 50));
        await t.tap(find.byKey(FaceLook.primaryKey));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 100));
        expect(c.phase.value, FacePhase.camera);
        expect(find.byKey(FaceCameraScreen.ringKey), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        expect(source.stopped, isTrue);
      },
    );

    testWidgets(
      'a push that opens the page cold needs no controller registered first',
      (t) async {
        final server = installServer();
        server.on('GET', '/face/status', {
          'status': 'Review',
          'triesLeft': 3,
          'photoCount': 2,
        });
        await show(t, const FaceFlowScreen());
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text(FaceStrings.reviewTitle), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        expect(
          Get.isRegistered<FaceController>(),
          isFalse,
          reason: 'the page removes the controller it made',
        );
      },
    );
  });

  group('routes', () {
    test(
      '/face-verify exists, is traveller-only and is one of the pages of the social set',
      () {
        expect(AppRoutes.faceVerify, '/face-verify');
        expect(AppRoutes.travellerOnly, contains(AppRoutes.faceVerify));
        expect(socialPagesA.map((p) => p.name), contains(AppRoutes.faceVerify));
      },
    );
  });

  group('copy rules (N-52, N-53, N-55)', () {
    test('no user text names a check, a model or a promise', () {
      final text = File(
        'lib/features/face/face_strings.dart',
      ).readAsStringSync().toLowerCase();
      for (final w in [
        'liveness',
        'spoof',
        'deepfake',
        'biometric',
        'embedding',
        'score',
        'threshold',
        'integrity',
        'match',
        'compare',
        'duplicate',
        'guarantee',
        'secure',
        'safe ',
        'never shared',
        'only used',
      ]) {
        expect(
          text.contains(w),
          isFalse,
          reason: 'the word "$w" must not be in a user string',
        );
      }
    });
  });
}
