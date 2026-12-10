import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'face_challenge.dart';
import 'face_models.dart';
import 'face_tuning.dart';

abstract class FaceFrameSource {
  Future<bool> start();
  Stream<FaceSample> get samples;

  Future<FacePicture?> takePicture();
  Widget buildPreview();
  Future<void> stop();
}

class FacePicture {
  const FacePicture({required this.bytes, this.pose});

  final Uint8List bytes;

  /// Read from this very picture; null when no mesh was found in it.
  final FacePose? pose;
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

  late final FaceChallengeRunner _runner = FaceChallengeRunner(steps);
  final Stopwatch _clock = Stopwatch();
  final List<FacePicture> _frames = [];
  final Completer<FaceCaptureOutcome> _done = Completer<FaceCaptureOutcome>();
  StreamSubscription<FaceSample>? _sub;
  Timer? _watchdog;
  final Stopwatch _sinceSample = Stopwatch();
  bool _busy = false;
  bool _closed = false;
  int _pictureFailures = 0;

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
    cue.value = _runner.update(s);
    if (_runner.done) {
      _finishRun();
      return;
    }
    final tag = _runner.takeRequest();
    if (tag != null) unawaited(_take());
  }

  FaceSample _stamp(FaceSample s) => s.hasFace
      ? FaceSample(
          tMs: _now(),
          yaw: s.yaw,
          eyeOpen: s.eyeOpen,
          faceRatio: s.faceRatio,
          centerX: s.centerX,
          centerY: s.centerY,
          brightness: s.brightness,
        )
      : FaceSample.none(_now(), brightness: s.brightness);

  Future<void> _take() async {
    _busy = true;
    try {
      final picture = await source.takePicture();
      if (_closed || _done.isCompleted) return;
      if (picture == null || picture.bytes.isEmpty) {
        _runner.captureFailed();
        if (++_pictureFailures >= _maxPictureFailures)
          _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
        return;
      }
      _frames.add(picture);
      _runner.captured(_now());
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
    final meshed = fitted.every((f) => f.pose != null);
    _finish(
      FaceCaptureOutcome(
        FaceCaptureEnd.done,
        FaceCapture(
          frames: [for (final f in fitted) f.bytes],
          stepTimingsMs: _runner.stepTimingsMs,
          landmarks: meshed ? [for (final f in fitted) f.pose!.toJson()] : null,
        ),
      ),
    );
  }
}

abstract final class FaceFramePicker {
  static List<FacePicture>? fit(List<FacePicture> frames) {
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
