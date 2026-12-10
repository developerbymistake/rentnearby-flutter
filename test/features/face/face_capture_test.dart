import 'dart:async';
import 'dart:typed_data';

import 'package:bakhli/features/face/face_capture.dart';
import 'package:bakhli/features/face/face_challenge.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_tuning.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'face_challenge_test.dart' show sample;

const FacePose pose = FacePose(
  nose: [0.5, 0.5, -0.2],
  left: [0, 0.5, 0],
  right: [1, 0.5, 0],
);

class FakeSource implements FaceFrameSource {
  FakeSource({this.startOk = true, this.pictureBytes = 1000});

  final bool startOk;
  final int pictureBytes;
  final StreamController<FaceSample> out =
      StreamController<FaceSample>.broadcast();
  int pictures = 0;
  int failPictures = 0;
  int? noMeshAt;
  bool stopped = false;
  int previews = 0;

  /// While set, a picture is not returned until it completes.
  Completer<void>? hold;

  @override
  Future<bool> start() async => startOk;

  @override
  Stream<FaceSample> get samples => out.stream;

  @override
  Future<FacePicture?> takePicture() async {
    pictures++;
    await hold?.future;
    if (failPictures > 0) {
      failPictures--;
      return null;
    }
    return FacePicture(
      bytes: Uint8List(pictureBytes)..[0] = pictures,
      pose: pictures == noMeshAt ? null : pose,
    );
  }

  @override
  Widget buildPreview() {
    previews++;
    return const SizedBox.shrink();
  }

  @override
  Future<void> stop() async => stopped = true;
}

class MeteredSource extends FakeSource implements FaceRegionMeter {
  Rect? region;

  @override
  set meterRegion(Rect value) => region = value;
}

class Rig {
  Rig({
    bool startOk = true,
    int pictureBytes = 1000,
    List<FaceStep>? steps,
    Duration? noSampleLimit,
  }) : source = FakeSource(startOk: startOk, pictureBytes: pictureBytes) {
    session = FaceCaptureSession(
      steps: steps ?? [FaceStep.blink, FaceStep.turnLeft],
      source: source,
      nowMs: () => now,
      noSampleLimit: noSampleLimit,
    );
    outcome = session.run();
  }

  final FakeSource source;
  late final FaceCaptureSession session;
  late final Future<FaceCaptureOutcome> outcome;
  int now = 0;

  Future<void> emit(
    FaceSample Function(int t) make,
    int ms, {
    int stepMs = 50,
  }) async {
    final end = now + ms;
    while (now < end) {
      now += stepMs;
      source.out.add(make(now));
      await pumpEventQueue();
    }
  }

  Future<void> blinkTwice() async {
    for (var i = 0; i < 2; i++) {
      await emit((t) => sample(t, eye: 0.1), 150);
      await emit((t) => sample(t, eye: 0.95), 150);
    }
  }
}

void main() {
  test(
    'a full capture gives 4 pictures in order, 2 timings and the landmarks of every picture',
    () async {
      final rig = Rig();
      await pumpEventQueue();
      await rig.emit((t) => sample(t), 1500);
      await rig.blinkTwice();
      await rig.emit((t) => sample(t), 2500);
      await rig.emit((t) => sample(t, yaw: 35), 3000);
      await rig.emit((t) => sample(t), 3000);
      final o = await rig.outcome.timeout(const Duration(seconds: 5));
      expect(o.end, FaceCaptureEnd.done);
      final c = o.capture!;
      expect(c.frames, hasLength(4));
      expect(
        [for (final f in c.frames) f[0]],
        [1, 2, 3, 4],
        reason: 'capture order is kept',
      );
      expect(c.stepTimingsMs, hasLength(2));
      expect(c.landmarks, hasLength(4));
      expect(c.landmarks!.first.keys, containsAll(['nose', 'left', 'right']));
      expect(
        c.frames.length,
        inInclusiveRange(FaceTuning.minFrames, FaceTuning.maxFrames),
      );
      await rig.session.dispose();
      expect(rig.source.stopped, isTrue);
    },
  );

  test('landmarks are left out when one sent picture has no mesh', () async {
    final rig = Rig();
    rig.source.noMeshAt = 2;
    await pumpEventQueue();
    await rig.emit((t) => sample(t), 1500);
    await rig.blinkTwice();
    await rig.emit((t) => sample(t), 2500);
    await rig.emit((t) => sample(t, yaw: 35), 3000);
    await rig.emit((t) => sample(t), 3000);
    final o = await rig.outcome.timeout(const Duration(seconds: 5));
    expect(o.end, FaceCaptureEnd.done);
    expect(
      o.capture!.landmarks,
      isNull,
      reason: 'the server pairs landmarks with frames; none is skipped by it',
    );
    expect(o.capture!.frames, hasLength(4));
  });

  test('no step passes: timeout, nothing is sent', () async {
    final rig = Rig();
    await pumpEventQueue();
    await rig.emit(
      (t) => sample(t, face: false),
      FaceTuning.preStepTimeout.inMilliseconds + 500,
      stepMs: 100,
    );
    final o = await rig.outcome.timeout(const Duration(seconds: 5));
    expect(o.end, FaceCaptureEnd.timeout);
    expect(o.capture, isNull);
  });

  test('a camera that cannot open ends as cameraFailed', () async {
    final rig = Rig(startOk: false);
    final o = await rig.outcome.timeout(const Duration(seconds: 5));
    expect(o.end, FaceCaptureEnd.cameraFailed);
  });

  test(
    'pictures that cannot be taken three times end as cameraFailed; one failure is retried',
    () async {
      final rig = Rig();
      rig.source.failPictures = 1;
      await pumpEventQueue();
      await rig.emit((t) => sample(t), 3000);
      expect(rig.source.pictures, greaterThanOrEqualTo(2));
      final bad = Rig();
      bad.source.failPictures = 99;
      await pumpEventQueue();
      await bad.emit((t) => sample(t), 8000);
      final o = await bad.outcome.timeout(const Duration(seconds: 5));
      expect(o.end, FaceCaptureEnd.cameraFailed);
    },
  );

  test('captured is told only once the picture really came back', () async {
    final rig = Rig();
    final seen = <FaceCue>[];
    await pumpEventQueue();
    rig.session.cue.addListener(() => seen.add(rig.session.cue.value!));
    await rig.emit((t) => sample(t), 1500);
    final green = seen.indexWhere((c) => c.ringGreen);
    expect(green, greaterThan(0));
    expect(seen[green - 1].state, FaceCueState.holdStill);
    expect(seen[green - 1].captured, 0);
    expect(seen[green].captured, 1);
    expect(rig.source.pictures, 1);
    await rig.session.dispose();
  });

  test(
    'the outline the screen draws reaches the checks and the light reading',
    () async {
      final source = MeteredSource();
      var now = 0;
      final session = FaceCaptureSession(
        steps: [FaceStep.blink, FaceStep.turnLeft],
        source: source,
        nowMs: () => now,
      );
      unawaited(session.run());
      await pumpEventQueue();
      final low = FaceGuide.of(const Size(360, 780), minTop: 300);
      session.setGuide(low);
      for (final y in [0.404, 0.404]) {
        now += 1000;
        source.out.add(sample(now, y: y));
        await pumpEventQueue();
      }
      expect(source.region, low.inFrame(0.75));
      expect(session.cue.value!.problem, FaceProblem.outside);
      await session.dispose();
    },
  );

  test('cancel ends at once and further readings are ignored', () async {
    final rig = Rig();
    await pumpEventQueue();
    rig.session.cancel();
    final o = await rig.outcome;
    expect(o.end, FaceCaptureEnd.cancelled);
    await rig.emit((t) => sample(t), 1000);
    expect(rig.source.pictures, 0);
    await rig.session.dispose();
  });

  test('the cue follows the readings', () async {
    final rig = Rig();
    await pumpEventQueue();
    expect(rig.session.cue.value, isNull);
    await rig.emit((t) => sample(t), 100);
    expect(rig.session.cue.value!.prompt, FacePrompt.lookStraight);
    await rig.session.dispose();
  });

  group('a camera that goes quiet', () {
    test('no reading ever arrives: the camera is reported as failed', () async {
      final r = Rig(noSampleLimit: const Duration(milliseconds: 80));
      expect(
        (await r.outcome.timeout(const Duration(seconds: 3))).end,
        FaceCaptureEnd.cameraFailed,
      );
      await r.session.dispose();
    });

    test(
      'the stream stops after some readings: the camera is reported as failed',
      () async {
        final r = Rig(noSampleLimit: const Duration(milliseconds: 80));
        await r.emit((t) => sample(t), 100);
        expect(
          (await r.outcome.timeout(const Duration(seconds: 3))).end,
          FaceCaptureEnd.cameraFailed,
        );
        await r.session.dispose();
      },
    );

    test('a quiet stream during a slow picture does not end the run', () async {
      final r = Rig(noSampleLimit: const Duration(milliseconds: 80));
      final hold = r.source.hold = Completer<void>();
      await r.emit((t) => sample(t), 1500);
      expect(r.source.pictures, 1);
      var ended = false;
      unawaited(r.outcome.then((_) => ended = true));
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(ended, isFalse);
      hold.complete();
      await r.session.dispose();
    });

    test('cancelled while the camera is still opening stays cancelled', () async {
      final r = Rig(noSampleLimit: const Duration(milliseconds: 80));
      r.session.cancel();
      expect((await r.outcome).end, FaceCaptureEnd.cancelled);
      await r.session.dispose();
    });

    test('the stream closes: the camera is reported as failed', () async {
      final r = Rig();
      await pumpEventQueue();
      await r.source.out.close();
      expect(
        (await r.outcome.timeout(const Duration(seconds: 3))).end,
        FaceCaptureEnd.cameraFailed,
      );
      await r.session.dispose();
    });
  });

  group('frame budget', () {
    FacePicture frame(int bytes) => FacePicture(bytes: Uint8List(bytes));

    test('inside the budget nothing is dropped', () {
      expect(
        FaceFramePicker.fit([frame(100), frame(100), frame(100), frame(100)]),
        hasLength(4),
      );
    });

    test(
      'over 1 MiB the last pictures go first, never below 3, the first stays',
      () {
        final big = FaceTuning.totalBytesMax ~/ 3 - 10;
        final kept = FaceFramePicker.fit([
          frame(big),
          frame(big),
          frame(big),
          frame(big),
          frame(big),
        ])!;
        expect(kept, hasLength(3));
        expect(kept.first.bytes.length, big);
      },
    );

    test(
      'still too big at 3 pictures: null (the phone then shows the generic screen, nothing is sent)',
      () {
        expect(
          FaceFramePicker.fit([
            frame(FaceTuning.totalBytesMax),
            frame(10),
            frame(10),
          ]),
          isNull,
        );
      },
    );

    test('fewer than 3 pictures is never sent', () {
      expect(FaceFramePicker.fit([frame(10), frame(10)]), isNull);
    });

    test('more than 5 pictures are cut to 5', () {
      expect(
        FaceFramePicker.fit([for (var i = 0; i < 7; i++) frame(10)]),
        hasLength(5),
      );
    });
  });
}
