import 'dart:math' as math;

import 'face_models.dart';
import 'face_tuning.dart';

class FacePose {
  const FacePose({required this.nose, required this.left, required this.right});

  final List<double> nose;
  final List<double> left;
  final List<double> right;

  double get earDistance => (right[0] - left[0]).abs();

  double get yaw => earDistance < 1e-4
      ? 0
      : (nose[0] - (left[0] + right[0]) / 2) / earDistance;

  Map<String, dynamic> toJson() => {'nose': nose, 'left': left, 'right': right};

  static FacePose average(List<FacePose> poses) {
    List<double> mean(List<double> Function(FacePose) pick) => [
      for (var i = 0; i < 3; i++)
        poses.map((p) => pick(p)[i]).reduce((a, b) => a + b) / poses.length,
    ];
    return FacePose(
      nose: mean((p) => p.nose),
      left: mean((p) => p.left),
      right: mean((p) => p.right),
    );
  }
}

class FaceSample {
  const FaceSample({
    required this.tMs,
    required this.pose,
    this.ear = 0,
    this.faceRatio = 0,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.brightness = 128,
  });

  const FaceSample.none(this.tMs, {this.brightness = 128})
    : pose = null,
      ear = 0,
      faceRatio = 0,
      centerX = 0.5,
      centerY = 0.5;

  final int tMs;
  final FacePose? pose;
  final double ear;
  final double faceRatio;
  final double centerX;
  final double centerY;
  final double brightness;

  bool get hasFace => pose != null;
  double get yaw => pose?.yaw ?? 0;
}

enum FacePrompt { lookStraight, blink, turnLeft, turnRight }

enum FaceProblem { face, dark, bright, far }

class FaceCue {
  const FaceCue({
    required this.prompt,
    required this.stepIndex,
    required this.ringGreen,
    required this.secondsLeft,
    required this.fraction,
    this.problem,
  });

  final FacePrompt prompt;
  final int stepIndex;
  final bool ringGreen;
  final int secondsLeft;
  final double fraction;
  final FaceProblem? problem;
}

enum FaceCaptureTag { neutral, step }

enum FaceRunFailure { timeout, cameraLost }

enum _Stage { pre, step, tail, done }

/// The live challenge as pure logic over [FaceSample]s: a still start, the two server steps, a still end.
/// It never decides "verified"; it only decides when to take a picture and how long each step took.
class FaceChallengeRunner {
  FaceChallengeRunner(this.steps) : assert(steps.length == 2);

  final List<FaceStep> steps;

  _Stage _stage = _Stage.pre;
  int _stepIndex = 0;
  int? _stageStartMs;
  int? _stillSinceMs;
  int _greenUntilMs = -1;
  int? _problemSinceMs;
  FaceProblem? _problemNow;
  FaceCaptureTag? _want;
  bool _waiting = false;
  FaceRunFailure? _failure;

  final List<FaceSample> _recent = [];
  final List<double> _earsAtStart = [];
  double _baselineYaw = 0;
  double _baselineEar = 0;
  int _blinks = 0;
  bool _eyesClosed = false;
  int? _passedAtMs;
  final List<int> _timings = [];

  List<int> get stepTimingsMs => List.unmodifiable(_timings);
  bool get done => _stage == _Stage.done;
  bool get succeeded => done && _failure == null;
  FaceRunFailure? get failure => _failure;

  FaceCaptureTag? takeRequest() {
    final w = _want;
    _want = null;
    return w;
  }

  void captured(FacePose? pose, int tMs) {
    _waiting = false;
    _recent.clear();
    _stillSinceMs = null;
    switch (_stage) {
      case _Stage.pre:
        if (pose != null) _baselineYaw = pose.yaw;
        _baselineEar = _earsAtStart.isEmpty
            ? FaceTuning.minOpenEar
            : math.max(_median(_earsAtStart), FaceTuning.minOpenEar);
        _enter(_Stage.step, tMs);
      case _Stage.step:
        _stepIndex++;
        _enter(_stepIndex >= steps.length ? _Stage.tail : _Stage.step, tMs);
      case _Stage.tail:
        _enter(_Stage.done, tMs);
      case _Stage.done:
        break;
    }
  }

  void captureFailed() {
    _waiting = false;
    _recent.clear();
    _stillSinceMs = null;
  }

  void fail(FaceRunFailure why) {
    if (_stage == _Stage.done) return;
    _failure = why;
    _stage = _Stage.done;
  }

  void _enter(_Stage s, int tMs) {
    _stage = s;
    _stageStartMs = tMs;
    _blinks = 0;
    _eyesClosed = false;
    _passedAtMs = null;
  }

  Duration get _limit => _stage == _Stage.step
      ? FaceTuning.stepTimeout
      : FaceTuning.preStepTimeout;

  FaceStep? get _current => _stage == _Stage.step ? steps[_stepIndex] : null;

  FaceCue update(FaceSample s) {
    if (_stage == _Stage.done) return _cue(s);
    _stageStartMs ??= s.tMs;
    _problem(s);
    if (_failure == null && s.tMs - _stageStartMs! > _limit.inMilliseconds) {
      fail(FaceRunFailure.timeout);
      return _cue(s);
    }
    if (_waiting || _want != null) return _cue(s);
    _recent.add(s);
    if (_recent.length > FaceTuning.stillSamples) _recent.removeAt(0);
    switch (_stage) {
      case _Stage.pre:
        _runPre(s);
      case _Stage.step:
        _runStep(s);
      case _Stage.tail:
        _runTail(s);
      case _Stage.done:
        break;
    }
    return _cue(s);
  }

  bool _okPicture(FaceSample s) =>
      s.hasFace &&
      s.brightness >= FaceTuning.minBrightness &&
      s.brightness <= FaceTuning.maxBrightness &&
      s.faceRatio >= FaceTuning.minFaceRatio &&
      (s.centerX - FaceTuning.centerX).abs() <= FaceTuning.centerSlackX &&
      (s.centerY - FaceTuning.centerY).abs() <= FaceTuning.centerSlackY;

  bool get _still {
    if (_recent.length < FaceTuning.stillSamples ||
        _recent.any((r) => !r.hasFace))
      return false;
    final yaws = _recent.map((r) => r.yaw);
    return yaws.reduce(math.max) - yaws.reduce(math.min) <=
        FaceTuning.stillYawRange;
  }

  bool _held(FaceSample s, {required bool good}) {
    if (good && _still) {
      _stillSinceMs ??= s.tMs;
      return s.tMs - _stillSinceMs! >= FaceTuning.holdStill.inMilliseconds;
    }
    _stillSinceMs = null;
    return false;
  }

  void _ask(FaceCaptureTag tag) {
    _want = tag;
    _waiting = true;
  }

  void _runPre(FaceSample s) {
    final front = _okPicture(s) && s.yaw.abs() <= FaceTuning.frontalYaw;
    if (front && s.ear > 0) _earsAtStart.add(s.ear);
    if (_held(s, good: front)) _ask(FaceCaptureTag.neutral);
  }

  void _runTail(FaceSample s) {
    final front = _okPicture(s) && s.yaw.abs() <= FaceTuning.frontalYaw;
    if (_held(s, good: front)) _ask(FaceCaptureTag.neutral);
  }

  void _runStep(FaceSample s) {
    final step = _current!;
    final dwell = s.tMs - _stageStartMs!;
    if (_passedAtMs == null) {
      final passed = step == FaceStep.blink
          ? _blinkPassed(s)
          : _turnProgress(s, step) >= FaceTuning.turnYaw;
      if (passed && dwell >= FaceTuning.minStepMs) {
        _passedAtMs = s.tMs;
        _greenUntilMs = s.tMs + 900;
        _timings.add(dwell.clamp(FaceTuning.minStepMs, FaceTuning.maxStepMs));
      }
      return;
    }
    final settle = step == FaceStep.blink
        ? _okPicture(s) &&
              s.yaw.abs() <= FaceTuning.frontalYaw * 1.5 &&
              s.ear >= _baselineEar * FaceTuning.blinkOpenFactor
        : s.hasFace && _turnProgress(s, step) >= FaceTuning.turnYaw * 0.85;
    final late = s.tMs - _passedAtMs! >= 1200;
    if (_held(s, good: settle) || (late && settle && _still))
      _ask(FaceCaptureTag.step);
  }

  bool _blinkPassed(FaceSample s) {
    if (!s.hasFace || (s.yaw - _baselineYaw).abs() > FaceTuning.turnYaw * 0.8)
      return false;
    if (!_eyesClosed && s.ear < _baselineEar * FaceTuning.blinkClosedFactor) {
      _eyesClosed = true;
    } else if (_eyesClosed &&
        s.ear > _baselineEar * FaceTuning.blinkOpenFactor) {
      _eyesClosed = false;
      _blinks++;
    }
    return _blinks >= FaceTuning.blinksNeeded;
  }

  double _turnProgress(FaceSample s, FaceStep step) {
    if (!s.hasFace) return 0;
    final sign = step == FaceStep.turnLeft
        ? FaceTuning.userLeftSign
        : -FaceTuning.userLeftSign;
    return (s.yaw - _baselineYaw) * sign;
  }

  void _problem(FaceSample s) {
    final p = !s.hasFace
        ? FaceProblem.face
        : s.brightness < FaceTuning.minBrightness
        ? FaceProblem.dark
        : s.brightness > FaceTuning.maxBrightness
        ? FaceProblem.bright
        : s.faceRatio < FaceTuning.minFaceRatio
        ? FaceProblem.far
        : !_okPicture(s)
        ? FaceProblem.face
        : null;
    if (p == null) {
      _problemSinceMs = null;
      _problemNow = null;
    } else {
      _problemSinceMs ??= s.tMs;
      _problemNow = p;
    }
  }

  FaceCue _cue(FaceSample s) {
    final elapsed = s.tMs - (_stageStartMs ?? s.tMs);
    final limit = _limit.inMilliseconds;
    final left = math.max(0, limit - elapsed);
    final shown =
        _problemNow != null &&
            _problemSinceMs != null &&
            s.tMs - _problemSinceMs! >= FaceTuning.problemDelay.inMilliseconds
        ? _problemNow
        : null;
    return FaceCue(
      prompt: switch (_current) {
        FaceStep.blink => FacePrompt.blink,
        FaceStep.turnLeft => FacePrompt.turnLeft,
        FaceStep.turnRight => FacePrompt.turnRight,
        null => FacePrompt.lookStraight,
      },
      stepIndex: _stepIndex.clamp(0, steps.length - 1),
      ringGreen: s.tMs < _greenUntilMs,
      secondsLeft: (left / 1000).ceil(),
      fraction: limit == 0 ? 0 : left / limit,
      problem: shown,
    );
  }

  static double _median(List<double> v) {
    final s = [...v]..sort();
    return s[s.length ~/ 2];
  }
}
