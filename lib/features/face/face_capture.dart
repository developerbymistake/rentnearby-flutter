import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'face_challenge.dart';
import 'face_models.dart';
import 'face_tuning.dart';

abstract class FaceFrameSource {
  Future<bool> start();
  Stream<FaceSample> get samples;

  Future<Uint8List?> takePicture();
  Widget buildPreview();
  Future<void> stop();
}

class FaceCapturedFrame {
  const FaceCapturedFrame({
    required this.bytes,
    required this.pose,
    required this.poseTrusted,
  });

  final Uint8List bytes;
  final FacePose? pose;

  /// False when the head moved too far between the reading and the picture: its landmarks must not be sent.
  final bool poseTrusted;
}

class FaceCapture {
  const FaceCapture({
    required this.frames,
    required this.stepTimingsMs,
    required this.landmarks,
  });

  final List<Uint8List> frames;
  final List<int> stepTimingsMs;
  final List<Map<String, dynamic>>? landmarks;
}

enum FaceCaptureEnd { done, timeout, cameraFailed, tooLarge, cancelled }

class FaceCaptureOutcome {
  const FaceCaptureOutcome(this.end, [this.capture]);

  final FaceCaptureEnd end;
  final FaceCapture? capture;
}

class FaceCaptureSession {
  FaceCaptureSession({
    required this.steps,
    required this.source,
    int Function()? nowMs,
    Duration? noSampleLimit,
  }) : _nowOverride = nowMs,
       _noSampleLimit = noSampleLimit ?? FaceTuning.noSampleLimit;

  final List<FaceStep> steps;
  final FaceFrameSource source;
  final int Function()? _nowOverride;
  final Duration _noSampleLimit;

  int _now() => _nowOverride?.call() ?? _clock.elapsedMilliseconds;

  final ValueNotifier<FaceCue?> cue = ValueNotifier<FaceCue?>(null);

  static const int _maxPictureFailures = 3;
  static const int _poseWindow = 3;

  late final FaceChallengeRunner _runner = FaceChallengeRunner(steps);
  final Stopwatch _clock = Stopwatch();
  final List<FaceCapturedFrame> _frames = [];
  final List<FacePose> _poses = [];
  final Completer<FaceCaptureOutcome> _done = Completer<FaceCaptureOutcome>();
  StreamSubscription<FaceSample>? _sub;
  Timer? _watchdog;
  final Stopwatch _sinceSample = Stopwatch();
  bool _busy = false;
  bool _closed = false;
  int _pictureFailures = 0;
  int? _driftFrame;

  Future<FaceCaptureOutcome> run() async {
    _clock.start();
    if (!await source.start())
      return _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
    if (_closed) return _done.future;
    _sub = source.samples.listen(
      _onSample,
      onError: (_) =>
          _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed)),
      onDone: () =>
          _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed)),
    );
    // A camera that never reports or stops reporting must still end: the runner only counts time when a sample arrives.
    _sinceSample.start();
    _watchdog = Timer.periodic(_noSampleLimit ~/ 4, (_) {
      if (_sinceSample.elapsed >= _noSampleLimit)
        _finish(const FaceCaptureOutcome(FaceCaptureEnd.timeout));
    });
    return _done.future;
  }

  void cancel() => _finish(const FaceCaptureOutcome(FaceCaptureEnd.cancelled));

  Future<void> dispose() async {
    _closed = true;
    _watchdog?.cancel();
    await _sub?.cancel();
    await source.stop();
    cue.dispose();
  }

  FaceCaptureOutcome _finish(FaceCaptureOutcome o) {
    _watchdog?.cancel();
    if (!_done.isCompleted) _done.complete(o);
    return o;
  }

  void _onSample(FaceSample raw) {
    _sinceSample.reset();
    if (_busy || _closed || _done.isCompleted) return;
    final s = _stamp(raw);
    final pose = s.pose;
    if (pose != null) {
      _poses.add(pose);
      if (_poses.length > _poseWindow) _poses.removeAt(0);
    } else {
      _poses.clear();
    }
    final drift = _driftFrame;
    if (drift != null && pose != null) {
      _driftFrame = null;
      final f = _frames[drift];
      final at = f.pose;
      if (at != null && (pose.yaw - at.yaw).abs() > FaceTuning.landmarkDrift) {
        _frames[drift] = FaceCapturedFrame(
          bytes: f.bytes,
          pose: f.pose,
          poseTrusted: false,
        );
      }
    }
    cue.value = _runner.update(s);
    if (_runner.done) {
      _finishRun();
      return;
    }
    final tag = _runner.takeRequest();
    if (tag != null) unawaited(_take());
  }

  FaceSample _stamp(FaceSample s) => FaceSample(
    tMs: _now(),
    pose: s.pose,
    ear: s.ear,
    faceRatio: s.faceRatio,
    centerX: s.centerX,
    centerY: s.centerY,
    brightness: s.brightness,
  );

  Future<void> _take() async {
    _busy = true;
    try {
      final pose = _poses.isEmpty ? null : FacePose.average(_poses);
      final bytes = await source.takePicture();
      if (_closed || _done.isCompleted) return;
      if (bytes == null || bytes.isEmpty) {
        _runner.captureFailed();
        if (++_pictureFailures >= _maxPictureFailures)
          _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
        return;
      }
      _frames.add(
        FaceCapturedFrame(bytes: bytes, pose: pose, poseTrusted: pose != null),
      );
      _driftFrame = _frames.length - 1;
      _runner.captured(pose, _now());
    } catch (_) {
      _runner.captureFailed();
      if (++_pictureFailures >= _maxPictureFailures)
        _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
    } finally {
      _busy = false;
    }
  }

  void _finishRun() {
    if (!_runner.succeeded) {
      _finish(
        FaceCaptureOutcome(
          _runner.failure == FaceRunFailure.cameraLost
              ? FaceCaptureEnd.cameraFailed
              : FaceCaptureEnd.timeout,
        ),
      );
      return;
    }
    final fitted = FaceFramePicker.fit(_frames);
    if (fitted == null) {
      _finish(const FaceCaptureOutcome(FaceCaptureEnd.tooLarge));
      return;
    }
    final trusted = fitted.every((f) => f.poseTrusted && f.pose != null);
    _finish(
      FaceCaptureOutcome(
        FaceCaptureEnd.done,
        FaceCapture(
          frames: [for (final f in fitted) f.bytes],
          stepTimingsMs: _runner.stepTimingsMs,
          landmarks: trusted
              ? [for (final f in fitted) f.pose!.toJson()]
              : null,
        ),
      ),
    );
  }
}

abstract final class FaceFramePicker {
  static List<FaceCapturedFrame>? fit(List<FaceCapturedFrame> frames) {
    final kept = [...frames];
    if (kept.length > FaceTuning.maxFrames)
      kept.removeRange(FaceTuning.maxFrames, kept.length);
    int total() => kept.fold<int>(0, (a, f) => a + f.bytes.length);
    while (total() > FaceTuning.totalBytesMax &&
        kept.length > FaceTuning.minFrames) {
      kept.removeLast();
    }
    if (kept.length < FaceTuning.minFrames ||
        total() > FaceTuning.totalBytesMax)
      return null;
    return kept;
  }
}
