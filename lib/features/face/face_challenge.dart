import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart' show debugPrint;

import 'face_models.dart';
import 'face_tuning.dart';

/// The 3 face mesh points of one sent picture that the server's flatness check reads.
class FacePose {
  const FacePose({required this.nose, required this.left, required this.right});

  final List<double> nose;
  final List<double> left;
  final List<double> right;

  Map<String, dynamic> toJson() => {'nose': nose, 'left': left, 'right': right};
}

class FaceSample {
  const FaceSample({
    required this.tMs,
    this.yaw = 0,
    this.eyeOpen = -1,
    this.faceRatio = 0,
    this.faceHeightRatio = 0,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.aspect = 0.75,
    this.brightness = 128,
    this.trackingId,
    this.detectorMs,
  }) : hasFace = true,
       faces = 1;

  const FaceSample.none(
    this.tMs, {
    this.brightness = 128,
    this.aspect = 0.75,
    this.faces = 0,
    this.detectorMs,
  }) : hasFace = false,
       yaw = 0,
       eyeOpen = -1,
       faceRatio = 0,
       faceHeightRatio = 0,
       centerX = 0.5,
       centerY = 0.5,
       trackingId = null;

  final int tMs;
  final bool hasFace;

  /// Faces seen in the frame; more than one is never a usable face.
  final int faces;

  /// Head turn in degrees (ML Kit Euler Y).
  final double yaw;

  /// Eye open probability 0..1; below 0 when the detector could not tell.
  final double eyeOpen;

  /// Face box width / upright frame width, and box height / frame height (0 when unknown).
  final double faceRatio;
  final double faceHeightRatio;

  /// Face box centre in the upright, unmirrored frame, 0..1.
  final double centerX;
  final double centerY;

  /// Upright frame width / height.
  final double aspect;

  /// Mean luma of the face area (of the outline area when there is no single face).
  final double brightness;
  final int? trackingId;
  final int? detectorMs;

  FaceSample at(int t) => hasFace
      ? FaceSample(
          tMs: t,
          yaw: yaw,
          eyeOpen: eyeOpen,
          faceRatio: faceRatio,
          faceHeightRatio: faceHeightRatio,
          centerX: centerX,
          centerY: centerY,
          aspect: aspect,
          brightness: brightness,
          trackingId: trackingId,
          detectorMs: detectorMs,
        )
      : FaceSample.none(
          t,
          brightness: brightness,
          aspect: aspect,
          faces: faces,
          detectorMs: detectorMs,
        );
}

/// The visible outline and how the cover-cropped preview shows a frame inside the same [view].
class FaceGuide {
  const FaceGuide(this.view, this.rect);

  /// [view] is the size of the full-screen preview; [minTop] keeps the outline below the prompt chip.
  factory FaceGuide.of(Size view, {double minTop = 0}) {
    final width = math.min(
      view.width * FaceTuning.guideWidth,
      view.height * FaceTuning.guideMaxHeight / FaceTuning.guideAspect,
    );
    final height = width * FaceTuning.guideAspect;
    final top = math.max(
      view.height * FaceTuning.guideCentreY - height / 2,
      minTop,
    );
    return FaceGuide(
      view,
      Rect.fromLTWH((view.width - width) / 2, top, width, height),
    );
  }

  static final FaceGuide nominal = FaceGuide.of(
    const Size(FaceTuning.nominalViewWidth, FaceTuning.nominalViewHeight),
  );

  final Size view;
  final Rect rect;

  /// Where an upright frame of this [aspect] lands in [view] with BoxFit.cover.
  Rect frameInView(double aspect) {
    final height = math.max(view.width / aspect, view.height);
    final width = height * aspect;
    return Rect.fromLTWH(
      (view.width - width) / 2,
      (view.height - height) / 2,
      width,
      height,
    );
  }

  /// The face box of [s] as it is seen on the screen.
  Rect faceInView(FaceSample s) {
    final f = frameInView(s.aspect);
    final x = FaceTuning.previewMirrored ? 1 - s.centerX : s.centerX;
    return Rect.fromCenter(
      center: Offset(f.left + x * f.width, f.top + s.centerY * f.height),
      width: s.faceRatio * f.width,
      height: s.faceHeightRatio * f.height,
    );
  }

  /// The outline in normalised, unmirrored upright frame coordinates (for the light reading without a face).
  Rect inFrame(double aspect) {
    final f = frameInView(aspect);
    final left = (rect.left - f.left) / f.width;
    final right = (rect.right - f.left) / f.width;
    return Rect.fromLTRB(
      FaceTuning.previewMirrored ? 1 - right : left,
      (rect.top - f.top) / f.height,
      FaceTuning.previewMirrored ? 1 - left : right,
      (rect.bottom - f.top) / f.height,
    ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
  }

  /// The smallest accepted [FaceSample.faceRatio] for a frame of this [aspect].
  double minRatio(double aspect) => math.max(
    FaceTuning.minFaceRatioFloor,
    math.min(
      FaceTuning.minFaceRatio,
      rect.width / frameInView(aspect).width * FaceTuning.minFaceFill,
    ),
  );

  /// Null when the one face of [s] is inside the outline at a usable size.
  FaceProblem? placement(FaceSample s, {bool loose = false}) {
    final k = loose ? FaceTuning.looseFactor : 1.0;
    final size = loose ? 1.05 : 1.0;
    final face = faceInView(s);
    if (face.width > rect.width * FaceTuning.maxFaceWidthFill * size ||
        face.height > rect.height * FaceTuning.maxFaceHeightFill * size)
      return FaceProblem.close;
    if (s.faceRatio < minRatio(s.aspect) / size) return FaceProblem.far;
    final off = face.center - rect.center;
    final allowed = rect.inflate(rect.width * FaceTuning.edgeSlack * k);
    if (off.dx.abs() > rect.width * FaceTuning.centreSlack * k ||
        off.dy.abs() > rect.height * FaceTuning.centreSlack * k ||
        face.left < allowed.left ||
        face.right > allowed.right ||
        face.top < allowed.top ||
        face.bottom > allowed.bottom)
      return FaceProblem.outside;
    return null;
  }
}

enum FacePrompt { lookStraight, blink, turnLeft, turnRight }

/// [face] = no face seen, [outside] = a face that is not inside the outline.
enum FaceProblem { face, dark, bright, far, close, several, outside }

/// [doing] the prompt; [holdStill] a picture is about to be taken; [captured] it really was taken.
enum FaceCueState { doing, holdStill, captured }

class FaceCue {
  const FaceCue({
    required this.prompt,
    required this.stepIndex,
    required this.secondsLeft,
    required this.fraction,
    this.state = FaceCueState.doing,
    this.turnProgress = 0,
    this.blinks = 0,
    this.captured = 0,
    this.problem,
  });

  /// Pictures of a full run: still start, two steps, still end.
  static const int captureTotal = 4;

  final FacePrompt prompt;
  final int stepIndex;
  final int secondsLeft;
  final double fraction;
  final FaceCueState state;

  /// 0..1 of the asked head turn; 0 outside a turn step, 1 while holding after it.
  final double turnProgress;

  /// Blinks counted in a blink step, of [FaceTuning.blinksNeeded].
  final int blinks;

  /// Pictures taken so far, 0..[captureTotal].
  final int captured;
  final FaceProblem? problem;

  bool get ringGreen => state == FaceCueState.captured;
}

enum FaceCaptureTag { neutral, step }

enum FaceRunFailure { timeout, cameraLost }

enum _Stage { pre, step, tail, done }

/// The live challenge as pure logic over [FaceSample]s: a still start, the two server steps, a still end.
/// It never decides "verified"; it only decides when to take a picture and how long each step took.
class FaceChallengeRunner {
  FaceChallengeRunner(
    this.steps, {
    FaceGuide? guide,
    void Function(String)? log,
  }) : assert(steps.length == 2),
       guide = guide ?? FaceGuide.nominal,
       _log = log ?? debugPrint;

  final List<FaceStep> steps;

  /// The screen sets the outline it really draws.
  FaceGuide guide;
  final void Function(String) _log;

  _Stage _stage = _Stage.pre;
  int _stepIndex = 0;
  int? _runStartMs;
  int? _stageStartMs;
  int? _stillSinceMs;
  int _capturedUntilMs = -1;
  int _captured = 0;
  FaceCaptureTag? _want;
  bool _waiting = false;
  FaceRunFailure? _failure;

  /// When the step passed (or the first picture of a still stage was asked): the stage timer stops there.
  int? _passedAtMs;
  int? _holdFromMs;
  bool _retryPending = false;
  int? _lostSinceMs;

  final List<double> _yaws = [];
  final List<double> _recent = [];
  final List<double> _eyesAtStart = [];
  double _yaw = 0;
  double _baselineYaw = 0;
  double _baselineEye = 0;
  int _blinks = 0;
  bool _eyesClosed = false;
  bool _placed = false;
  int? _trackId;
  final List<int> _timings = [];

  FaceProblem? _shown;
  FaceProblem? _candidate;
  int _candidateSinceMs = 0;
  int? _badSinceMs;
  int? _goodSinceMs;

  double _yawReached = 0;
  double _eyeMin = 2;
  double _eyeMax = -1;

  List<int> get stepTimingsMs => List.unmodifiable(_timings);
  bool get done => _stage == _Stage.done;
  bool get succeeded => done && _failure == null;
  FaceRunFailure? get failure => _failure;

  FaceCaptureTag? takeRequest() {
    final w = _want;
    _want = null;
    return w;
  }

  void captured(int tMs) {
    _waiting = false;
    _captured++;
    _capturedUntilMs = tMs + FaceTuning.captureFlash.inMilliseconds;
    _recent.clear();
    _stillSinceMs = null;
    switch (_stage) {
      case _Stage.pre:
        _baselineEye = _eyesAtStart.isEmpty
            ? FaceTuning.minOpenEye
            : math.max(_median(_eyesAtStart), FaceTuning.minOpenEye);
        _enter(_Stage.step, tMs);
      case _Stage.step:
        _logStep('captured', tMs);
        _stepIndex++;
        _enter(_stepIndex >= steps.length ? _Stage.tail : _Stage.step, tMs);
      case _Stage.tail:
        _enter(_Stage.done, tMs);
      case _Stage.done:
        break;
    }
  }

  /// The camera ate the time of the failed try, so the hold deadline starts again at the next reading.
  void captureFailed() {
    _waiting = false;
    _retryPending = true;
    _recent.clear();
    _stillSinceMs = null;
  }

  void fail(FaceRunFailure why) {
    if (_stage == _Stage.done) return;
    _failure = why;
    _stage = _Stage.done;
  }

  /// For the device log only.
  String get where =>
      '${_stage.name}${_stage == _Stage.step ? _stepIndex : ''}'
      ' holding=${_passedAtMs != null} problem=${_shown?.name}';

  void _logStep(String how, int tMs) => _log(
    'face.step $how index=$_stepIndex kind=${steps[_stepIndex].name}'
    ' ms=${tMs - (_stageStartMs ?? tMs)}'
    ' yawReached=${_yawReached.toStringAsFixed(1)}'
    ' eyeMin=${_eyeMin > 1 ? -1 : _eyeMin.toStringAsFixed(2)}'
    ' eyeMax=${_eyeMax.toStringAsFixed(2)}'
    ' eyeBase=${_baselineEye.toStringAsFixed(2)} blinks=$_blinks',
  );

  void _enter(_Stage s, int tMs) {
    _stage = s;
    _stageStartMs = tMs;
    _blinks = 0;
    _eyesClosed = false;
    _passedAtMs = null;
    _holdFromMs = null;
    _retryPending = false;
    _lostSinceMs = null;
    _yawReached = 0;
    _eyeMin = 2;
    _eyeMax = -1;
  }

  Duration get _limit => _stage == _Stage.step
      ? FaceTuning.stepTimeout
      : FaceTuning.preStepTimeout;

  FaceStep? get _current => _stage == _Stage.step ? steps[_stepIndex] : null;

  FaceCue update(FaceSample s) {
    if (_stage == _Stage.done) return cueAt(s.tMs);
    _runStartMs ??= s.tMs;
    _stageStartMs ??= s.tMs;
    if (!_waiting) _follow(s);
    _smooth(s);
    final problem = _assess(s);
    _placed = problem == null;
    _hint(problem, s.tMs);
    if (_waiting || _want != null) return cueAt(s.tMs);
    if (_retryPending) {
      _retryPending = false;
      _holdFromMs = s.tMs;
    }
    final hold = _holdFromMs;
    var late = hold != null
        ? s.tMs - hold > FaceTuning.holdTimeout.inMilliseconds
        : s.tMs - _stageStartMs! > _limit.inMilliseconds;
    late |= s.tMs - _runStartMs! > FaceTuning.captureLimit.inMilliseconds;
    if (late) {
      if (_stage == _Stage.step) _logStep('timeout', s.tMs);
      final last = cueAt(s.tMs);
      fail(FaceRunFailure.timeout);
      return last;
    }
    if (s.hasFace) {
      _recent.add(_yaw);
      if (_recent.length > FaceTuning.stillSamples) _recent.removeAt(0);
    } else {
      _recent.clear();
    }
    switch (_stage) {
      case _Stage.pre || _Stage.tail:
        _runStill(s);
      case _Stage.step:
        _runStep(s);
      case _Stage.done:
        break;
    }
    return cueAt(s.tMs);
  }

  /// A different tracked face starts the current step again; the stage time keeps running.
  void _follow(FaceSample s) {
    final id = s.trackingId;
    if (id == null) return;
    if (_trackId != null && _trackId != id) {
      _log('face.changed at=$where');
      _reopen(s.tMs);
      _blinks = 0;
      _eyesClosed = false;
      _stillSinceMs = null;
      _recent.clear();
      _yaws.clear();
      if (_stage == _Stage.pre) _eyesAtStart.clear();
    }
    _trackId = id;
  }

  /// Takes back a pass that has no picture yet; the time spent holding is not charged to the stage.
  void _reopen(int t) {
    final passed = _passedAtMs;
    if (passed == null) return;
    if (_stage == _Stage.step) _timings.removeLast();
    _stageStartMs = _stageStartMs! + (t - passed);
    _passedAtMs = null;
    _holdFromMs = null;
    _retryPending = false;
    _lostSinceMs = null;
    _stillSinceMs = null;
    _recent.clear();
  }

  void _smooth(FaceSample s) {
    if (!s.hasFace) {
      _yaws.clear();
      _yaw = 0;
      return;
    }
    _yaws.add(s.yaw);
    if (_yaws.length > FaceTuning.yawWindow) _yaws.removeAt(0);
    _yaw = _yaws.length < FaceTuning.yawWindow ? s.yaw : _median(_yaws);
  }

  /// Light before face: a dark picture often has no face at all.
  FaceProblem? _assess(FaceSample s) {
    if (s.brightness < FaceTuning.minBrightness) return FaceProblem.dark;
    if (s.brightness > FaceTuning.maxBrightness) return FaceProblem.bright;
    if (s.faces > 1) return FaceProblem.several;
    if (!s.hasFace) return FaceProblem.face;
    return guide.placement(s, loose: _placed);
  }

  /// A hint appears after it lasted, changes only to a cause that lasted, and goes after a short good time.
  void _hint(FaceProblem? p, int t) {
    if (p == null) {
      _badSinceMs = null;
      _candidate = null;
      if (_shown != null) {
        final since = _goodSinceMs ??= t;
        if (t - since >= FaceTuning.problemClear.inMilliseconds) _shown = null;
      }
      return;
    }
    _goodSinceMs = null;
    if (_shown == null) {
      final since = _badSinceMs ??= t;
      if (t - since >= FaceTuning.problemDelay.inMilliseconds) _shown = p;
    } else if (p == _shown) {
      _candidate = null;
    } else if (p != _candidate) {
      _candidate = p;
      _candidateSinceMs = t;
    } else if (t - _candidateSinceMs >=
        FaceTuning.problemSwitch.inMilliseconds) {
      _shown = p;
      _candidate = null;
    }
  }

  bool get _still =>
      _recent.length >= FaceTuning.stillSamples &&
      _recent.reduce(math.max) - _recent.reduce(math.min) <=
          FaceTuning.stillYawDegrees;

  bool _held(FaceSample s, {required bool good}) {
    if (good && _still) {
      final since = _stillSinceMs ??= s.tMs;
      return s.tMs - since >= FaceTuning.holdStill.inMilliseconds;
    }
    _stillSinceMs = null;
    return false;
  }

  void _ask(FaceCaptureTag tag, int t) {
    _want = tag;
    _waiting = true;
    _passedAtMs ??= t;
    _holdFromMs ??= t;
  }

  void _runStill(FaceSample s) {
    final front = _placed && _yaw.abs() <= FaceTuning.frontalDegrees;
    if (_stage == _Stage.pre && front && s.eyeOpen >= 0)
      _eyesAtStart.add(s.eyeOpen);
    if (_held(s, good: front)) {
      if (_stage == _Stage.pre) _baselineYaw = _median(_recent);
      _ask(FaceCaptureTag.neutral, s.tMs);
    }
  }

  void _runStep(FaceSample s) {
    final step = _current!;
    final dwell = s.tMs - _stageStartMs!;
    if (s.hasFace) {
      if (s.eyeOpen >= 0) {
        _eyeMin = math.min(_eyeMin, s.eyeOpen);
        _eyeMax = math.max(_eyeMax, s.eyeOpen);
      }
      _yawReached = math.max(
        _yawReached,
        step == FaceStep.blink ? (_yaw - _baselineYaw).abs() : _turned(step),
      );
    }
    if (_passedAtMs == null) {
      if (!_placed) return;
      final passed = step == FaceStep.blink
          ? _blinkPassed(s)
          : _yaws.length >= FaceTuning.yawWindow &&
                _turned(step) >= FaceTuning.turnDegrees;
      if (passed && dwell >= FaceTuning.minStepMs) {
        _passedAtMs = s.tMs;
        _holdFromMs = s.tMs;
        _stillSinceMs = null;
        _timings.add(dwell.clamp(FaceTuning.minStepMs, FaceTuning.maxStepMs));
      }
      return;
    }
    // A head that turned back would otherwise be told to hold still until the run fails.
    if (step != FaceStep.blink &&
        s.hasFace &&
        _turned(step) < FaceTuning.turnDegrees * 0.85) {
      final since = _lostSinceMs ??= s.tMs;
      if (s.tMs - since >= FaceTuning.turnLostDelay.inMilliseconds) {
        _reopen(s.tMs);
        return;
      }
    } else {
      _lostSinceMs = null;
    }
    final settle =
        _placed &&
        (step == FaceStep.blink
            ? _yaw.abs() <= FaceTuning.frontalDegrees * 1.5 &&
                  s.eyeOpen >= _baselineEye * FaceTuning.blinkOpenFactor
            : _turned(step) >= FaceTuning.turnDegrees * 0.85);
    if (_held(s, good: settle)) _ask(FaceCaptureTag.step, s.tMs);
  }

  bool _blinkPassed(FaceSample s) {
    if (!s.hasFace ||
        s.eyeOpen < 0 ||
        (_yaw - _baselineYaw).abs() > FaceTuning.turnDegrees * 0.8)
      return false;
    if (!_eyesClosed &&
        s.eyeOpen < _baselineEye * FaceTuning.blinkClosedFactor) {
      _eyesClosed = true;
    } else if (_eyesClosed &&
        s.eyeOpen > _baselineEye * FaceTuning.blinkOpenFactor) {
      _eyesClosed = false;
      _blinks++;
      _log(
        'face.blink count=$_blinks eyeMin=${_eyeMin.toStringAsFixed(2)}'
        ' eyeNow=${s.eyeOpen.toStringAsFixed(2)}'
        ' base=${_baselineEye.toStringAsFixed(2)}',
      );
    }
    return _blinks >= FaceTuning.blinksNeeded;
  }

  /// Degrees turned to the asked side.
  double _turned(FaceStep step) {
    final sign = step == FaceStep.turnLeft
        ? FaceTuning.userLeftSign
        : -FaceTuning.userLeftSign;
    return (_yaw - _baselineYaw) * sign;
  }

  FaceCue cueAt(int t) {
    final start = _stageStartMs ?? t;
    final limit = _limit.inMilliseconds;
    final left = math.max(0, limit - ((_passedAtMs ?? t) - start));
    final step = _current;
    final holding = _waiting || _passedAtMs != null;
    var turn = 0.0;
    if (step != null && step != FaceStep.blink) {
      if (holding) {
        turn = 1;
      } else if (_placed) {
        turn = (_turned(step) / FaceTuning.turnDegrees).clamp(0.0, 1.0);
      }
    }
    return FaceCue(
      prompt: switch (step) {
        FaceStep.blink => FacePrompt.blink,
        FaceStep.turnLeft => FacePrompt.turnLeft,
        FaceStep.turnRight => FacePrompt.turnRight,
        null => FacePrompt.lookStraight,
      },
      stepIndex: _stepIndex.clamp(0, steps.length - 1),
      secondsLeft: (left / 1000).ceil(),
      fraction: limit == 0 ? 0 : left / limit,
      state: _stage != _Stage.done && holding
          ? FaceCueState.holdStill
          : t < _capturedUntilMs
          ? FaceCueState.captured
          : FaceCueState.doing,
      turnProgress: turn,
      blinks: step == FaceStep.blink ? _blinks : 0,
      captured: _captured,
      problem: _stage == _Stage.done ? null : _shown,
    );
  }

  static double _median(List<double> v) {
    final s = [...v]..sort();
    return s[s.length ~/ 2];
  }
}
