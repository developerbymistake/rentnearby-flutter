import 'dart:ui';

import 'package:bakhli/features/face/face_challenge.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_tuning.dart';
import 'package:bakhli/features/face/integrity_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

FaceSample sample(
  int t, {
  double yaw = 0,
  double eye = 0.95,
  double ratio = 0.4,
  double brightness = 128,
  bool face = true,
  double x = 0.5,
  double y = 0.404,
  int faces = 0,
  int? id,
}) => face
    ? FaceSample(
        tMs: t,
        yaw: yaw,
        eyeOpen: eye,
        faceRatio: ratio,
        faceHeightRatio: ratio * 0.75,
        centerX: x,
        centerY: y,
        brightness: brightness,
        trackingId: id,
      )
    : FaceSample.none(t, brightness: brightness, faces: faces);

/// Two clean blinks from [t]; returns the time after.
int blinkTwice(FaceChallengeRunner r, int t) {
  for (var i = 0; i < 2; i++) {
    for (var k = 0; k < 3; k++) {
      r.update(sample(t += 50, eye: 0.1));
    }
    for (var k = 0; k < 3; k++) {
      r.update(sample(t += 50, eye: 0.95));
    }
  }
  return t;
}

/// Feeds samples every [stepMs] from [from] for [ms] and answers any capture request at once. Returns the time after.
int feed(
  FaceChallengeRunner r,
  int from,
  int ms,
  FaceSample Function(int t) make, {
  int stepMs = 50,
  List<FaceCaptureTag>? taken,
}) {
  var t = from;
  for (; t <= from + ms; t += stepMs) {
    r.update(make(t));
    final tag = r.takeRequest();
    if (tag != null) {
      taken?.add(tag);
      r.captured(t);
    }
    if (r.done) break;
  }
  return t;
}

void main() {
  test(
    'a still, good start takes the neutral picture after the hold, not before',
    () {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      final taken = <FaceCaptureTag>[];
      var t = 0;
      for (; t < FaceTuning.holdStill.inMilliseconds - 100; t += 50) {
        r.update(sample(t));
        expect(r.takeRequest(), isNull);
      }
      t = feed(r, t, 1500, (t) => sample(t), taken: taken);
      expect(taken, [FaceCaptureTag.neutral]);
      expect(r.update(sample(t + 50)).prompt, FacePrompt.blink);
    },
  );

  test('a moving head is never "still": no picture, the start waits', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    final taken = <FaceCaptureTag>[];
    feed(
      r,
      0,
      4000,
      (t) => sample(t, yaw: (t ~/ 50).isEven ? 0.0 : 9.0),
      taken: taken,
    );
    expect(taken, isEmpty);
  });

  test(
    'a passed blink step says hold still, not captured; green only when the picture is taken',
    () {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      var t = feed(r, 0, 1500, (t) => sample(t));
      expect(r.update(sample(t)).prompt, FacePrompt.blink);
      t = blinkTwice(r, t);
      var cue = r.update(sample(t += 50));
      expect(cue.state, FaceCueState.holdStill);
      expect(cue.ringGreen, isFalse);
      expect(cue.captured, 1);
      expect(r.stepTimingsMs, hasLength(1));
      expect(
        r.stepTimingsMs.single,
        inInclusiveRange(FaceTuning.minStepMs, FaceTuning.maxStepMs),
      );
      FaceCaptureTag? tag;
      while (tag == null) {
        cue = r.update(sample(t += 50));
        tag = r.takeRequest();
        expect(cue.ringGreen, isFalse);
      }
      expect(tag, FaceCaptureTag.step);
      r.captured(t);
      cue = r.cueAt(t);
      expect(cue.state, FaceCueState.captured);
      expect(cue.ringGreen, isTrue);
      expect(cue.captured, 2);
      expect(r.stepTimingsMs, hasLength(1));
    },
  );

  test('one blink is not enough', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    for (var k = 0; k < 3; k++) {
      r.update(sample(t += 50, eye: 0.1));
    }
    for (var k = 0; k < 20; k++) {
      expect(r.update(sample(t += 50, eye: 0.95)).ringGreen, isFalse);
    }
    expect(r.stepTimingsMs, isEmpty);
  });

  test(
    'the user-left turn is a positive Euler Y (unmirrored camera image) and only the asked direction passes',
    () {
      expect(FaceTuning.userLeftSign, 1);
      FaceChallengeRunner start(FaceStep step) {
        final r = FaceChallengeRunner([
          step,
          step == FaceStep.turnLeft ? FaceStep.blink : FaceStep.turnLeft,
        ]);
        feed(r, 0, 1500, (t) => sample(t));
        return r;
      }

      final left = start(FaceStep.turnLeft);
      var t = 2000;
      for (var k = 0; k < 15; k++) {
        left.update(sample(t += 50, yaw: -40));
      }
      expect(
        left.stepTimingsMs,
        isEmpty,
        reason: 'a turn to the other side does not pass',
      );
      for (var k = 0; k < 3; k++) {
        left.update(sample(t += 50, yaw: 35));
      }
      expect(left.stepTimingsMs, hasLength(1));

      final right = start(FaceStep.turnRight);
      t = 2000;
      for (var k = 0; k < 15; k++) {
        right.update(sample(t += 50, yaw: 40));
      }
      expect(right.stepTimingsMs, isEmpty);
      for (var k = 0; k < 3; k++) {
        right.update(sample(t += 50, yaw: -35));
      }
      expect(right.stepTimingsMs, hasLength(1));
    },
  );

  test('a small turn does not pass; the pass needs the full turn', () {
    final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    for (var k = 0; k < 30; k++) {
      r.update(sample(t += 50, yaw: FaceTuning.turnDegrees - 3));
    }
    expect(r.stepTimingsMs, isEmpty);
  });

  test(
    'a step finished faster than the human minimum still reports at least the minimum (server StepMinMs 300)',
    () {
      final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
      final t0 = feed(r, 0, 1500, (t) => sample(t));
      r.update(sample(t0 + 10, yaw: 40));
      r.update(sample(t0 + 600, yaw: 40));
      expect(
        r.stepTimingsMs.single,
        greaterThanOrEqualTo(FaceTuning.minStepMs),
      );
    },
  );

  test(
    'a full run: neutral, two steps, neutral end = 4 pictures and 2 timings',
    () {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      final taken = <FaceCaptureTag>[];
      var t = feed(r, 0, 1500, (t) => sample(t), taken: taken);
      for (var i = 0; i < 2; i++) {
        for (var k = 0; k < 3; k++) {
          r.update(sample(t += 50, eye: 0.1));
        }
        for (var k = 0; k < 3; k++) {
          r.update(sample(t += 50, eye: 0.95));
        }
      }
      t = feed(r, t, 2500, (t) => sample(t), taken: taken);
      expect(r.update(sample(t + 50)).prompt, FacePrompt.turnLeft);
      t = feed(r, t, 6000, (t) => sample(t, yaw: 35), taken: taken);
      t = feed(r, t, 4000, (t) => sample(t), taken: taken);
      expect(r.succeeded, isTrue);
      expect(taken, [
        FaceCaptureTag.neutral,
        FaceCaptureTag.step,
        FaceCaptureTag.step,
        FaceCaptureTag.neutral,
      ]);
      expect(r.stepTimingsMs, hasLength(2));
    },
  );

  test('no face for the whole stage ends in a timeout, never a pass', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    feed(
      r,
      0,
      FaceTuning.preStepTimeout.inMilliseconds + 500,
      (t) => sample(t, face: false),
    );
    expect(r.done, isTrue);
    expect(r.failure, FaceRunFailure.timeout);
    expect(r.succeeded, isFalse);
  });

  test(
    'a hint appears after it lasted, changes only to a cause that lasted, and goes after a short good time',
    () {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      var t = 0;
      FaceProblem? run(int ms, FaceSample Function(int t) make) {
        FaceProblem? last;
        for (final end = t + ms; t < end;) {
          last = r.update(make(t += 100)).problem;
        }
        return last;
      }

      FaceSample dark(int t) => sample(t, brightness: 20);
      FaceSample bright(int t) => sample(t, brightness: 250);
      expect(r.update(dark(t)).problem, isNull);
      expect(run(900, dark), FaceProblem.dark);
      expect(run(100, bright), FaceProblem.dark);
      expect(run(100, dark), FaceProblem.dark);
      expect(run(700, bright), FaceProblem.bright);
      expect(run(100, (t) => sample(t)), FaceProblem.bright);
      expect(run(400, (t) => sample(t)), isNull);
      expect(run(100, dark), isNull);
    },
  );

  test('each cause has its own hint, light before a missing face', () {
    FaceProblem? hint(FaceSample Function(int t) make) {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      r.update(make(0));
      return r.update(make(1000)).problem;
    }

    expect(
      hint((t) => sample(t, face: false, brightness: 20)),
      FaceProblem.dark,
    );
    expect(hint((t) => sample(t, face: false)), FaceProblem.face);
    expect(hint((t) => sample(t, face: false, faces: 2)), FaceProblem.several);
    expect(hint((t) => sample(t, ratio: 0.2)), FaceProblem.far);
    expect(hint((t) => sample(t, ratio: 0.55)), FaceProblem.close);
    expect(hint((t) => sample(t, x: 0.75)), FaceProblem.outside);
    expect(hint((t) => sample(t, y: 0.7)), FaceProblem.outside);
    expect(hint((t) => sample(t)), isNull);
  });

  test('a face outside the outline takes no picture', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    final taken = <FaceCaptureTag>[];
    feed(r, 0, 3000, (t) => sample(t, x: 0.75), taken: taken);
    expect(taken, isEmpty);
  });

  test('the outline and the face size limits fit on every screen shape', () {
    for (final view in const [
      Size(360, 640),
      Size(360, 780),
      Size(360, 860),
      Size(800, 1280),
    ]) {
      final guide = FaceGuide.of(view, minTop: 130);
      for (final aspect in [9 / 16, 2 / 3, 3 / 4]) {
        final frame = guide.frameInView(aspect);
        final min = guide.minRatio(aspect);
        final max =
            guide.rect.width * FaceTuning.maxFaceWidthFill / frame.width;
        expect(max, greaterThan(min * 1.15), reason: '$view $aspect');
        expect(min, greaterThanOrEqualTo(0.28), reason: 'server needs 0.25');
        FaceSample at(double ratio) => FaceSample(
          tMs: 0,
          faceRatio: ratio,
          faceHeightRatio: ratio * aspect,
          aspect: aspect,
          centerY: (guide.rect.center.dy - frame.top) / frame.height,
        );
        expect(guide.placement(at((min + max) / 2)), isNull);
        final inFrame = guide.inFrame(aspect);
        expect(inFrame.width, greaterThan(0.2));
        expect(inFrame.center.dx, closeTo(0.5, 0.001));
      }
    }
  });

  test('the preview is mirrored: left in the frame is right on the screen', () {
    final guide = FaceGuide.nominal;
    final face = guide.faceInView(sample(0, x: 0.3));
    expect(face.center.dx, greaterThan(guide.view.width / 2));
  });

  test('one bad head angle neither passes a turn nor breaks it', () {
    final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    for (var k = 0; k < 20; k++) {
      r.update(sample(t += 50, yaw: k % 5 == 4 ? 60 : 0));
    }
    expect(r.stepTimingsMs, isEmpty);
    var cue = r.update(sample(t += 50, yaw: 0));
    expect(cue.turnProgress, 0);
    for (var k = 0; k < 3; k++) {
      cue = r.update(sample(t += 50, yaw: FaceTuning.turnDegrees / 2));
    }
    expect(cue.turnProgress, closeTo(0.5, 0.001));
    for (var k = 0; k < 3; k++) {
      cue = r.update(sample(t += 50, yaw: 35));
    }
    expect(cue.turnProgress, 1);
    expect(cue.state, FaceCueState.holdStill);
  });

  test('the blink count is shown while blinking', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    r.update(sample(t += 50, eye: 0.1));
    expect(r.update(sample(t += 50, eye: 0.95)).blinks, 1);
  });

  test('a head that turns back before the picture is asked to turn again', () {
    final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    var cue = r.update(sample(t));
    while (cue.state != FaceCueState.holdStill) {
      cue = r.update(sample(t += 50, yaw: 35));
    }
    final frozen = cue.secondsLeft;
    final passed = t;
    while (t - passed < FaceTuning.holdTimeout.inMilliseconds + 500) {
      cue = r.update(sample(t += 100));
    }
    expect(r.done, isFalse);
    expect(cue.state, FaceCueState.doing);
    expect(cue.prompt, FacePrompt.turnLeft);
    expect(r.stepTimingsMs, isEmpty);
    expect(cue.secondsLeft, greaterThan(0));
    expect(cue.secondsLeft, lessThanOrEqualTo(frozen));
    final taken = <FaceCaptureTag>[];
    feed(r, t + 50, 1500, (t) => sample(t, yaw: 35), taken: taken);
    expect(taken, [FaceCaptureTag.step]);
    expect(r.stepTimingsMs, hasLength(1));
  });

  test(
    'after a pass the step timer stops and the hold has its own deadline',
    () {
      final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
      var t = feed(r, 0, 1500, (t) => sample(t));
      FaceCue cue = r.update(sample(t));
      while (cue.state != FaceCueState.holdStill) {
        cue = r.update(sample(t += 50, yaw: 35));
      }
      final frozen = cue.secondsLeft;
      final passed = t;
      while (!r.done) {
        cue = r.update(sample(t += 100, face: false));
        expect(cue.secondsLeft, frozen);
        expect(r.takeRequest(), isNull);
      }
      expect(r.failure, FaceRunFailure.timeout);
      expect(
        t - passed,
        inInclusiveRange(
          FaceTuning.holdTimeout.inMilliseconds,
          FaceTuning.holdTimeout.inMilliseconds + 100,
        ),
      );
    },
  );

  test('a slow failed picture does not use up the hold deadline', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = 0;
    FaceCaptureTag? tag;
    while (tag == null) {
      r.update(sample(t += 50));
      tag = r.takeRequest();
    }
    r.captureFailed();
    t +=
        FaceTuning.holdTimeout.inMilliseconds +
        FaceTuning.preStepTimeout.inMilliseconds;
    r.update(sample(t));
    expect(r.done, isFalse);
  });

  test('retried pictures cannot stretch a run past its overall limit', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = 0;
    while (r.takeRequest() == null) {
      r.update(sample(t += 50));
    }
    r.captureFailed();
    r.update(sample(FaceTuning.captureLimit.inMilliseconds + 100));
    expect(r.failure, FaceRunFailure.timeout);
  });

  test('a different tracked face starts the step again', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = feed(r, 0, 1500, (t) => sample(t, id: 1));
    r.update(sample(t += 50, eye: 0.1, id: 1));
    expect(r.update(sample(t += 50, id: 1)).blinks, 1);
    expect(r.update(sample(t += 50, id: 2)).blinks, 0);
    t = blinkTwice(r, t);
    expect(r.stepTimingsMs, hasLength(1));
    final cue = r.update(sample(t += 50, id: 3));
    expect(r.stepTimingsMs, isEmpty);
    expect(cue.state, isNot(FaceCueState.holdStill));
  });

  test('the capture limit leaves the nonce enough time for the token', () {
    final pictures = FaceTuning.pictureTimeout * 4;
    final stages = FaceTuning.preStepTimeout * 2 + FaceTuning.stepTimeout * 2;
    expect(FaceTuning.captureLimit, greaterThanOrEqualTo(stages + pictures));
    expect(
      FaceTuning.captureLimit +
          IntegrityBridge.defaultTimeout +
          FaceTuning.noSampleLimit,
      lessThanOrEqualTo(FaceTuning.nonceBudget),
    );
  });

  test('the cue counts the time left of the stage', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    r.update(sample(0));
    final cue = r.update(sample(2000));
    expect(
      cue.secondsLeft,
      (FaceTuning.preStepTimeout.inMilliseconds - 2000) ~/ 1000,
    );
    expect(
      cue.fraction,
      closeTo(1 - 2000 / FaceTuning.preStepTimeout.inMilliseconds, 0.001),
    );
  });

  test('a failed picture is retried at the next still moment', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = 0;
    FaceCaptureTag? tag;
    for (; t < 3000 && tag == null; t += 50) {
      r.update(sample(t));
      tag = r.takeRequest();
    }
    expect(tag, FaceCaptureTag.neutral);
    r.captureFailed();
    tag = null;
    for (var k = 0; k < 60 && tag == null; k++) {
      r.update(sample(t += 50));
      tag = r.takeRequest();
    }
    expect(tag, FaceCaptureTag.neutral);
  });
}
