import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/face/face_capture.dart';
import 'package:bakhli/features/face/face_controller.dart';
import 'package:bakhli/features/face/face_device.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_tuning.dart';
import 'package:flutter_test/flutter_test.dart';

import 'face_fakes.dart';

Future<void> settle() => pumpEventQueue(times: 200);

void main() {
  group('open (status first)', () {
    test(
      'a fresh user lands on the explainer and the Profile status is told',
      () async {
        final r = Rig();
        await r.controller.open();
        expect(r.phase, FacePhase.explainer);
        expect(r.statuses, ['None']);
        expect(r.controller.triesLeft.value, 3);
      },
    );

    test(
      'verified, under review and tries used show their screen at once',
      () async {
        var r = Rig()..api.lastStatus = BuddyOk(statusOf('Verified'));
        await r.controller.open();
        expect(r.phase, FacePhase.verified);
        r = Rig()..api.lastStatus = BuddyOk(statusOf('Review'));
        await r.controller.open();
        expect(r.phase, FacePhase.review);
        r = Rig()..api.lastStatus = BuddyOk(statusOf('Rejected', tries: 0));
        await r.controller.open();
        expect(r.phase, FacePhase.triesUsed);
      },
    );

    test('Checking keeps polling the status until the team answers', () async {
      final r = Rig();
      r.api.statuses
        ..add(BuddyOk(statusOf('Checking')))
        ..add(BuddyOk(statusOf('Checking')))
        ..add(BuddyOk(statusOf('Review')));
      await r.controller.open();
      expect(r.phase, FacePhase.checking);
      await settle();
      expect(r.phase, FacePhase.review);
      expect(r.statuses.last, 'Review');
    });

    test(
      'no internet shows the No internet screen and Try again loads again',
      () async {
        final r = Rig()..api.lastStatus = const BuddyOffline();
        await r.controller.open();
        expect(r.phase, FacePhase.offline);
        r.api.lastStatus = BuddyOk(statusOf('None'));
        await r.controller.tryAgain();
        expect(r.phase, FacePhase.explainer);
      },
    );

    test('a switched-off or busy server is one generic busy screen', () async {
      for (final fail in [
        refused<FaceStatusInfo>('FaceDisabled', 503),
        refused<FaceStatusInfo>('FaceBusy', 503),
        const BuddyFailed<FaceStatusInfo>(message: 'x', statusCode: 502),
      ]) {
        final r = Rig()..api.lastStatus = fail;
        await r.controller.open();
        expect(r.phase, FacePhase.busy, reason: '$fail');
      }
    });
  });

  group('start (access, then the session, before the camera)', () {
    test(
      'location refused, GPS off, camera refused each show their own screen and ask nothing of the server',
      () async {
        var r = Rig()..device.location = FaceAccess.denied;
        await r.controller.start();
        expect(r.phase, FacePhase.locationNeeded);
        r = Rig()..device.gps = false;
        await r.controller.start();
        expect(r.phase, FacePhase.gpsOff);
        r = Rig()..device.camera = FaceAccess.blocked;
        await r.controller.start();
        expect(r.phase, FacePhase.cameraNeeded);
        expect(r.api.sessionCalls, 0);
      },
    );

    test('permissions are asked only when Start is tapped', () async {
      final r = Rig();
      await r.controller.open();
      expect(r.device.asked, isEmpty);
      await r.controller.start();
      expect(r.device.asked, [true]);
    });

    test('a double tap on Start asks and opens the session once', () async {
      final r = Rig();
      await Future.wait([r.controller.start(), r.controller.start()]);
      expect(r.device.asked.length, 1);
      expect(r.api.sessionCalls, 1);
    });

    test(
      'coming back to the front re-checks without opening a system dialog',
      () async {
        final r = Rig()..device.camera = FaceAccess.denied;
        await r.controller.start();
        expect(r.phase, FacePhase.cameraNeeded);
        expect(r.controller.accessBlocked.value, isFalse);
        r.device.asked.clear();
        r.controller.onResumed();
        await settle();
        expect(r.device.asked, everyElement(isFalse));
        expect(r.phase, FacePhase.cameraNeeded);
      },
    );

    test(
      'a refusal for good is flagged so the button can say Open Settings',
      () async {
        final r = Rig()..device.location = FaceAccess.blocked;
        await r.controller.start();
        expect(r.controller.accessBlocked.value, isTrue);
      },
    );

    test(
      'Allow location opens Settings when the refusal is for good, else asks again',
      () async {
        final r = Rig()..device.location = FaceAccess.blocked;
        await r.controller.start();
        await r.controller.allowLocation();
        expect(r.device.settingsOpened, 1);
        r.device.location = FaceAccess.granted;
        await r.controller.allowLocation();
        expect(r.phase, FacePhase.camera);
      },
    );

    test('coming back from Settings re-checks the access by itself', () async {
      final r = Rig()..device.gps = false;
      await r.controller.start();
      expect(r.phase, FacePhase.gpsOff);
      r.device.gps = true;
      r.controller.onResumed();
      await settle();
      expect(r.phase, FacePhase.camera);
    });

    test(
      'the session is made with the install id and gives the steps; the camera opens only then',
      () async {
        final r = Rig();
        await r.controller.start();
        expect(r.api.deviceIds, ['device-1']);
        expect(r.phase, FacePhase.camera);
        expect(r.controller.session!.steps, [
          FaceStep.blink,
          FaceStep.turnLeft,
        ]);
      },
    );

    test(
      'every session answer maps to a generic screen: nothing is filmed on a refusal',
      () async {
        final cases = <BuddyResult<FaceSession>, FacePhase>{
          refused('FaceBusy', 503): FacePhase.busy,
          refused('FaceDisabled', 503): FacePhase.busy,
          refused('TooManyRequests', 429): FacePhase.busy,
          refused('FaceTriesExhausted', 429): FacePhase.triesUsed,
          const BuddyOffline(): FacePhase.offline,
          const BuddyFailed(message: 'boom', statusCode: 500): FacePhase.busy,
          refused('FaceFramesInvalid', 400): FacePhase.failed,
        };
        for (final e in cases.entries) {
          final r = Rig()..api.session = e.key;
          await r.controller.start();
          expect(r.phase, e.value, reason: '${e.key}');
        }
      },
    );

    test(
      'PhotosRequired and ProfileRequired send the user to Your photos',
      () async {
        for (final type in ['PhotosRequired', 'ProfileRequired']) {
          final r = Rig()..api.session = refused(type, 400);
          await r.controller.start();
          expect(r.photosOpened, 1, reason: type);
        }
      },
    );

    test(
      'already verified and attempt active re-read the status instead of filming',
      () async {
        var r = Rig()
          ..api.session = refused('FaceAlreadyVerified', 409)
          ..api.lastStatus = BuddyOk(statusOf('Verified'));
        await r.controller.start();
        await settle();
        expect(r.phase, FacePhase.verified);
        r = Rig()
          ..api.session = refused('FaceAttemptActive', 409)
          ..api.lastStatus = BuddyOk(statusOf('Review'));
        await r.controller.start();
        await settle();
        expect(r.phase, FacePhase.review);
      },
    );

    test(
      'offline at the session: Try again repeats the session, not the explainer',
      () async {
        final r = Rig()..api.session = const BuddyOffline();
        await r.controller.start();
        expect(r.phase, FacePhase.offline);
        r.api.session = const BuddyOk(fakeSession);
        await r.controller.tryAgain();
        expect(r.phase, FacePhase.camera);
        expect(r.api.sessionCalls, 2);
      },
    );
  });

  group('capture to upload', () {
    Future<Rig> atCamera({Rig? rig}) async {
      final r = rig ?? Rig();
      await r.controller.start();
      expect(r.phase, FacePhase.camera);
      return r;
    }

    test(
      'the upload carries the key, the frames in order and a complete meta part (CONTRACT_B 0.4)',
      () async {
        final r = await atCamera();
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        final up = r.api.uploads.single;
        expect(up.sessionId, 'sid-1');
        expect(up.idempotencyKey, 'sid-1:1');
        expect([for (final f in up.frames) f.last], [1, 2, 3, 4]);
        expect(up.meta['nonce'], 'nonce-1');
        expect(
          up.meta['deviceId'],
          r.api.deviceIds.single,
          reason: 'same id as at /sessions',
        );
        expect(up.meta['integrityToken'], 'token-for-seed-1');
        expect(up.meta['lens'], 'front');
        expect(up.meta['orientation'], isA<String>());
        expect(
          (up.meta['orientation'] as String).length,
          lessThanOrEqualTo(20),
        );
        expect(up.meta['stepTimingsMs'], [1800, 2400]);
        expect(up.meta['location'], {
          'lat': 30.3,
          'lon': 78.0,
          'accuracy': 12.0,
          'mock': false,
        });
        expect((up.meta['landmarks'] as List), hasLength(4));
        expect(r.phase, FacePhase.checking);
      },
    );

    test(
      'without landmarks the meta part has no landmarks key at all',
      () async {
        final r = await atCamera();
        await r.controller.onCaptured(
          FaceCaptureOutcome(
            FaceCaptureEnd.done,
            fakeCapture(landmarks: false),
          ),
        );
        expect(r.api.uploads.single.meta.containsKey('landmarks'), isFalse);
      },
    );

    test('a mock-location flag is carried, never hidden', () async {
      final r = await atCamera();
      r.device.position = const FaceFix(
        lat: 30.3,
        lon: 78.0,
        accuracy: 8,
        mock: true,
      );
      await r.controller.onCaptured(
        FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
      );
      expect((r.api.uploads.single.meta['location'] as Map)['mock'], true);
    });

    test(
      'the integrity token is asked for the exact frames that are sent',
      () async {
        String? seed;
        int? count;
        final r = await atCamera(
          rig: Rig(
            token: (s, frames) async {
              seed = s;
              count = frames.length;
              return 'tok';
            },
          ),
        );
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(seed, 'seed-1');
        expect(count, 4);
      },
    );

    test(
      'no integrity token or no position: the generic screen or the location screen, nothing is uploaded',
      () async {
        var r = await atCamera(rig: Rig(token: (_, _) async => null));
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.failed);
        expect(r.api.uploads, isEmpty);
        r = await atCamera();
        r.device.position = null;
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.locationNeeded);
        r = await atCamera();
        r.device.position = null;
        r.device.gps = false;
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.gpsOff);
        expect(r.api.uploads, isEmpty);
      },
    );

    test(
      'a capture that ended without pictures goes to the generic failure and sends nothing',
      () async {
        for (final end in [FaceCaptureEnd.timeout, FaceCaptureEnd.tooLarge]) {
          final r = await atCamera();
          await r.controller.onCaptured(FaceCaptureOutcome(end));
          expect(r.phase, FacePhase.failed, reason: '$end');
          expect(r.api.uploads, isEmpty);
        }
      },
    );

    test(
      'a camera that cannot open shows the camera screen, not the failure screen, and sends nothing',
      () async {
        final r = await atCamera();
        await r.controller.onCaptured(
          const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed),
        );
        expect(r.phase, FacePhase.cameraNeeded);
        expect(r.api.uploads, isEmpty);
      },
    );

    test(
      'closing the camera because the app was paused returns to the explainer',
      () async {
        final r = await atCamera();
        await r.controller.onCaptured(
          const FaceCaptureOutcome(FaceCaptureEnd.cancelled),
        );
        expect(r.phase, FacePhase.explainer);
      },
    );

    test('an old nonce is not sent: the phone counts its own clock', () async {
      final r = await atCamera(rig: Rig(nonceBudget: Duration.zero));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await r.controller.onCaptured(
        FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
      );
      expect(r.phase, FacePhase.failed);
      expect(r.api.uploads, isEmpty);
    });

    test(
      'No internet at the upload keeps the capture; Try again sends the SAME key and the SAME bytes',
      () async {
        final r = await atCamera();
        r.api.sends.add(const BuddyOffline());
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.offline);
        expect(r.controller.heldUpload, isNotNull);
        await r.controller.tryAgain();
        expect(r.api.uploads, hasLength(2));
        expect(
          r.api.uploads[1].idempotencyKey,
          r.api.uploads[0].idempotencyKey,
        );
        expect(
          identical(r.api.uploads[1].frames, r.api.uploads[0].frames),
          isTrue,
        );
        expect(r.phase, FacePhase.checking);
        expect(r.controller.heldUpload, isNull);
      },
    );

    test(
      'a busy answer to the upload keeps the capture; Try again resends the SAME key without filming again',
      () async {
        final r = await atCamera();
        r.api.sends.add(refused('FaceBusy', 503));
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.busy);
        expect(r.controller.heldUpload, isNotNull);
        await r.controller.tryAgain();
        expect(r.api.uploads, hasLength(2));
        expect(
          r.api.uploads[1].idempotencyKey,
          r.api.uploads[0].idempotencyKey,
        );
        expect(r.phase, FacePhase.checking);
      },
    );

    test(
      'a capture older than the nonce budget is dropped before the upload',
      () async {
        final r = await atCamera(
          rig: Rig(nonceBudget: const Duration(milliseconds: 30)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.failed);
        expect(r.api.uploads, isEmpty);
      },
    );

    test(
      'a lost answer is retried with the same key even after the nonce budget; the server then answers or refuses',
      () async {
        final r = await atCamera(
          rig: Rig(nonceBudget: const Duration(milliseconds: 60)),
        );
        r.api.sends.add(const BuddyOffline());
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.offline);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        r.api.sends.add(refused('FaceSessionExpired', 409));
        await r.controller.tryAgain();
        expect(r.api.uploads, hasLength(2));
        expect(
          r.api.uploads[1].idempotencyKey,
          r.api.uploads[0].idempotencyKey,
        );
        expect(r.phase, FacePhase.failed);
      },
    );

    test(
      'upload answers: every refusal is one generic screen, a 400 or 409 is never auto-retried',
      () async {
        final cases = <BuddyResult<String>, FacePhase>{
          refused('FaceFramesInvalid', 400): FacePhase.failed,
          refused('FaceSessionExpired', 409): FacePhase.failed,
          refused('FaceLocationMissing', 400): FacePhase.locationNeeded,
          refused('FaceTriesExhausted', 429): FacePhase.triesUsed,
          refused('TooManyRequests', 429): FacePhase.busy,
          refused('FaceBusy', 503): FacePhase.busy,
          refused('FaceDisabled', 503): FacePhase.busy,
          refused('', 413): FacePhase.failed,
          const BuddyFailed(message: 'x', statusCode: 500): FacePhase.busy,
        };
        for (final e in cases.entries) {
          final r = await atCamera();
          r.api.sends.add(e.key);
          await r.controller.onCaptured(
            FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
          );
          expect(r.phase, e.value, reason: '${e.key}');
          expect(
            r.api.uploads,
            hasLength(1),
            reason: 'no automatic second request',
          );
        }
      },
    );

    test(
      'Try again after a failed check starts over with a new session',
      () async {
        final r = await atCamera();
        r.api.sends.add(refused('FaceFramesInvalid', 400));
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        expect(r.phase, FacePhase.failed);
        await r.controller.tryAgain();
        expect(r.phase, FacePhase.camera);
        expect(r.api.sessionCalls, 2);
      },
    );
  });

  group('result', () {
    Future<Rig> checking() async {
      final r = Rig();
      await r.controller.start();
      await r.controller.onCaptured(
        FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
      );
      return r;
    }

    test(
      'Checking polls fast, then slow: the delays follow the tuning',
      () async {
        final r = await checking();
        r.api.lastCheck = const BuddyOk(
          FaceCheckInfo(state: FaceUserState.checking, triesLeft: 2),
        );
        await settle();
        expect(r.phase, FacePhase.checking);
        expect(r.delays.take(FaceTuning.pollFast.length), FaceTuning.pollFast);
        expect(r.delays[FaceTuning.pollFast.length], FaceTuning.pollSlow);
        r.controller.onClose();
      },
    );

    test(
      'the poll stops after its window and waits for the push; coming back to the app starts it again',
      () async {
        final r = Rig(pollWindow: const Duration(milliseconds: 5));
        await r.controller.start();
        await r.controller.onCaptured(
          FaceCaptureOutcome(FaceCaptureEnd.done, fakeCapture()),
        );
        r.api.lastCheck = const BuddyOk(
          FaceCheckInfo(state: FaceUserState.checking, triesLeft: 2),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await settle();
        expect(r.phase, FacePhase.checking);
        final calls = r.api.checkCalls;
        await settle();
        expect(r.api.checkCalls, calls, reason: 'no polling after the window');
        r.api.lastStatus = BuddyOk(statusOf('Review'));
        r.controller.onResumed();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await settle();
        expect(r.phase, FacePhase.review);
      },
    );

    test(
      'the final states map to one screen each and tell the Profile status',
      () async {
        final table = <FaceUserState, (FacePhase, String)>{
          FaceUserState.review: (FacePhase.review, 'Review'),
          FaceUserState.verified: (FacePhase.verified, 'Verified'),
          FaceUserState.notPassed: (FacePhase.failed, 'Rejected'),
          FaceUserState.tryAgain: (FacePhase.failed, 'None'),
        };
        for (final e in table.entries) {
          final r = await checking();
          r.api.checks.add(BuddyOk(FaceCheckInfo(state: e.key, triesLeft: 2)));
          await settle();
          expect(r.phase, e.value.$1, reason: '${e.key}');
          expect(r.statuses.last, e.value.$2);
          expect(r.controller.triesLeft.value, 2);
        }
      },
    );

    test(
      'a failed check with no tries left shows the tries-used screen',
      () async {
        final r = await checking();
        r.api.checks.add(
          const BuddyOk(
            FaceCheckInfo(state: FaceUserState.notPassed, triesLeft: 0),
          ),
        );
        await settle();
        expect(r.phase, FacePhase.triesUsed);
      },
    );

    test(
      'a check the server no longer knows falls back to the status',
      () async {
        final r = await checking();
        r.api.checks.add(refused('NotFound', 404));
        r.api.lastStatus = BuddyOk(statusOf('Rejected', tries: 2));
        await settle();
        expect(r.phase, FacePhase.failed);
      },
    );

    test('a poll that fails keeps waiting; it never shows an error', () async {
      final r = await checking();
      r.api.checks.add(const BuddyOffline());
      r.api.checks.add(refused('FaceBusy', 503));
      r.api.checks.add(
        const BuddyOk(FaceCheckInfo(state: FaceUserState.review, triesLeft: 2)),
      );
      await settle();
      expect(r.phase, FacePhase.review);
    });

    test('a push moves the open screen at once', () async {
      final r = await checking();
      r.api.lastCheck = const BuddyOk(
        FaceCheckInfo(state: FaceUserState.checking, triesLeft: 2),
      );
      r.api.lastStatus = BuddyOk(statusOf('Verified'));
      await r.controller.onPush();
      expect(r.phase, FacePhase.verified);
      r.controller.onClose();
    });

    test('a push while nothing is waiting changes nothing', () async {
      final r = Rig()..api.lastStatus = BuddyOk(statusOf('Verified'));
      await r.controller.open();
      r.api.lastStatus = BuddyOk(statusOf('None'));
      await r.controller.onPush();
      expect(r.phase, FacePhase.verified);
    });
  });

  test('exit calls the exit seam', () async {
    final r = Rig();
    r.controller.exit();
    expect(r.exits, 1);
  });
}
