import 'package:bakhli/features/face/face_challenge.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_tuning.dart';
import 'package:flutter_test/flutter_test.dart';

FacePose pose(double yaw) => FacePose(
  nose: [0.5 + yaw * 0.5, 0.5, -0.05],
  left: const [0.25, 0.5, 0.0],
  right: const [0.75, 0.5, 0.0],
);

FaceSample sample(
  int t, {
  double yaw = 0,
  double ear = 0.30,
  double ratio = 0.5,
  double brightness = 128,
  bool face = true,
}) => face
    ? FaceSample(
        tMs: t,
        pose: pose(yaw),
        ear: ear,
        faceRatio: ratio,
        brightness: brightness,
      )
    : FaceSample.none(t, brightness: brightness);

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
      r.captured(pose(0), t);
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
      (t) => sample(t, yaw: (t ~/ 50).isEven ? 0.0 : 0.10),
      taken: taken,
    );
    expect(taken, isEmpty);
  });

  test(
    'two blinks pass a blink step; the ring turns green and one timing is kept',
    () {
      final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
      final taken = <FaceCaptureTag>[];
      var t = feed(r, 0, 1500, (t) => sample(t), taken: taken);
      expect(r.update(sample(t)).prompt, FacePrompt.blink);
      for (var i = 0; i < 2; i++) {
        for (var k = 0; k < 3; k++) {
          r.update(sample(t += 50, ear: 0.08));
        }
        for (var k = 0; k < 3; k++) {
          r.update(sample(t += 50, ear: 0.30));
        }
      }
      expect(r.update(sample(t += 50)).ringGreen, isTrue);
      t = feed(r, t, 2000, (t) => sample(t), taken: taken);
      expect(taken, [FaceCaptureTag.neutral, FaceCaptureTag.step]);
      expect(r.stepTimingsMs, hasLength(1));
      expect(
        r.stepTimingsMs.single,
        inInclusiveRange(FaceTuning.minStepMs, FaceTuning.maxStepMs),
      );
    },
  );

  test('one blink is not enough', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    for (var k = 0; k < 3; k++) {
      r.update(sample(t += 50, ear: 0.08));
    }
    for (var k = 0; k < 20; k++) {
      expect(r.update(sample(t += 50, ear: 0.30)).ringGreen, isFalse);
    }
    expect(r.stepTimingsMs, isEmpty);
  });

  test(
    'the user-left turn is a negative yaw (mirrored selfie) and only the asked direction passes',
    () {
      expect(FaceTuning.userLeftSign, -1);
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
        left.update(sample(t += 50, yaw: 0.6));
      }
      expect(
        left.stepTimingsMs,
        isEmpty,
        reason: 'a turn to the other side does not pass',
      );
      for (var k = 0; k < 3; k++) {
        left.update(sample(t += 50, yaw: -0.5));
      }
      expect(left.stepTimingsMs, hasLength(1));

      final right = start(FaceStep.turnRight);
      t = 2000;
      for (var k = 0; k < 15; k++) {
        right.update(sample(t += 50, yaw: -0.6));
      }
      expect(right.stepTimingsMs, isEmpty);
      for (var k = 0; k < 3; k++) {
        right.update(sample(t += 50, yaw: 0.5));
      }
      expect(right.stepTimingsMs, hasLength(1));
    },
  );

  test('a small turn does not pass; the pass needs the full turn', () {
    final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
    var t = feed(r, 0, 1500, (t) => sample(t));
    for (var k = 0; k < 30; k++) {
      r.update(sample(t += 50, yaw: -(FaceTuning.turnYaw - 0.05)));
    }
    expect(r.stepTimingsMs, isEmpty);
  });

  test(
    'a step finished faster than the human minimum still reports at least the minimum (server StepMinMs 300)',
    () {
      final r = FaceChallengeRunner([FaceStep.turnLeft, FaceStep.blink]);
      final t0 = feed(r, 0, 1500, (t) => sample(t));
      r.update(sample(t0 + 10, yaw: -0.6));
      r.update(sample(t0 + 600, yaw: -0.6));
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
          r.update(sample(t += 50, ear: 0.08));
        }
        for (var k = 0; k < 3; k++) {
          r.update(sample(t += 50, ear: 0.30));
        }
      }
      t = feed(r, t, 2500, (t) => sample(t), taken: taken);
      expect(r.update(sample(t + 50)).prompt, FacePrompt.turnLeft);
      t = feed(r, t, 6000, (t) => sample(t, yaw: -0.5), taken: taken);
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

  test('the problem line shows only after it lasted, and goes when fixed', () {
    final r = FaceChallengeRunner([FaceStep.blink, FaceStep.turnLeft]);
    expect(r.update(sample(0, brightness: 20)).problem, isNull);
    expect(
      r
          .update(
            sample(
              FaceTuning.problemDelay.inMilliseconds + 100,
              brightness: 20,
            ),
          )
          .problem,
      FaceProblem.dark,
    );
    expect(
      r
          .update(
            sample(
              FaceTuning.problemDelay.inMilliseconds + 200,
              brightness: 250,
            ),
          )
          .problem,
      FaceProblem.bright,
    );
    expect(
      r
          .update(
            sample(FaceTuning.problemDelay.inMilliseconds + 300, ratio: 0.1),
          )
          .problem,
      FaceProblem.far,
      reason: 'the picture stayed bad, only the cause changed',
    );
    expect(
      r.update(sample(FaceTuning.problemDelay.inMilliseconds + 400)).problem,
      isNull,
    );
    expect(
      r
          .update(
            sample(FaceTuning.problemDelay.inMilliseconds + 500, ratio: 0.1),
          )
          .problem,
      isNull,
      reason: 'a fixed picture restarts the delay',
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

  test('FacePose.yaw is the server proxy', () {
    expect(pose(0.4).yaw, closeTo(0.4, 1e-9));
    expect(
      const FacePose(
        nose: [0.5, 0.5, 0],
        left: [0.5, 0.5, 0],
        right: [0.5, 0.5, 0],
      ).yaw,
      0,
    );
  });
}
