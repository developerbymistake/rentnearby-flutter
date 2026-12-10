import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'face_challenge.dart';
import 'face_models.dart';
import 'face_tuning.dart';

/// A source that can read the light of the outline area when no single face is seen.
abstract class FaceRegionMeter {
  /// Normalised, unmirrored upright frame coordinates.
  set meterRegion(Rect region);
}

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
  FaceGuide _guide = FaceGuide.nominal;
  double? _aspect;
  int _readings = 0;
  int _firstReadingMs = 0;
  int _lastReadingMs = 0;
  int _detectorCount = 0;
  int _detectorSum = 0;
  int _detectorMax = 0;
  final List<int> _pictureMs = [];
  double _lumaMin = 256;
  double _lumaMax = -1;

  /// The camera screen gives the size of its preview and the outline it draws in it.
  void setGuide(FaceGuide guide) {
    if (_closed || (guide.view == _guide.view && guide.rect == _guide.rect))
      return;
    _guide = guide;
    _runner.guide = guide;
    _meter();
  }

  void _meter() {
    final a = _aspect;
    final Object s = source;
    if (a != null && s is FaceRegionMeter) s.meterRegion = _guide.inFrame(a);
  }

  Future<FaceCaptureOutcome> run() async {
    _clock.start();
    if (!await source.start()) {
      _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
      return _done.future;
    }
    if (_closed || _done.isCompleted) return _done.future;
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
      // A picture in progress has its own limit and may pause the stream.
      if (_busy) {
        _sinceSample.reset();
      } else if (_sinceSample.elapsed >= _noSampleLimit) {
        _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
      }
    });
    return _done.future;
  }

  /// A run whose last picture is already taken stays complete.
  void cancel() {
    if (_done.isCompleted) return;
    if (_clock.isRunning && _runner.succeeded) return _finishRun();
    _finish(const FaceCaptureOutcome(FaceCaptureEnd.cancelled));
  }

  Future<void> dispose() async {
    _closed = true;
    _watchdog?.cancel();
    await _sub?.cancel();
    await source.stop();
    cue.dispose();
  }

  FaceCaptureOutcome _finish(FaceCaptureOutcome o) {
    _watchdog?.cancel();
    if (!_done.isCompleted) {
      _done.complete(o);
      _logRun(o.end);
    }
    return o;
  }

  /// Numbers only, to measure the detector and the thresholds on a phone.
  void _logRun(FaceCaptureEnd end) {
    final span = _lastReadingMs - _firstReadingMs;
    debugPrint(
      'face.run end=${end.name} at=${_runner.where} ms=${_clock.elapsedMilliseconds}'
      ' readings=$_readings'
      ' fps=${span <= 0 ? 0 : ((_readings - 1) * 1000 / span).toStringAsFixed(1)}'
      ' detectorAvgMs=${_detectorCount == 0 ? 0 : _detectorSum ~/ _detectorCount}'
      ' detectorMaxMs=$_detectorMax pictureMs=$_pictureMs'
      ' lumaMin=${_lumaMin > 255 ? -1 : _lumaMin.round()} lumaMax=${_lumaMax.round()}'
      ' frameBytes=${[for (final f in _frames) f.bytes.length]}'
      ' guide=${identical(_guide, FaceGuide.nominal) ? 'default' : 'screen'}',
    );
  }

  void _count(FaceSample s) {
    if (_readings++ == 0) _firstReadingMs = s.tMs;
    _lastReadingMs = s.tMs;
    if (s.brightness < _lumaMin) _lumaMin = s.brightness;
    if (s.brightness > _lumaMax) _lumaMax = s.brightness;
    final ms = s.detectorMs;
    if (ms != null) {
      _detectorCount++;
      _detectorSum += ms;
      if (ms > _detectorMax) _detectorMax = ms;
    }
  }

  void _onSample(FaceSample raw) {
    _sinceSample.reset();
    if (_closed || _done.isCompleted) return;
    final s = raw.at(_now());
    _count(s);
    if (s.aspect != _aspect) {
      _aspect = s.aspect;
      _meter();
    }
    if (_busy) return;
    cue.value = _runner.update(s);
    if (_runner.done) {
      _finishRun();
      return;
    }
    final tag = _runner.takeRequest();
    if (tag != null) unawaited(_take());
  }

  Future<void> _take() async {
    _busy = true;
    final started = _now();
    try {
      final picture = await source.takePicture().timeout(
        FaceTuning.pictureTimeout,
      );
      _pictureMs.add(_now() - started);
      if (_closed || _done.isCompleted) return;
      if (picture == null || picture.bytes.isEmpty) {
        _runner.captureFailed();
        if (++_pictureFailures >= _maxPictureFailures)
          _finish(const FaceCaptureOutcome(FaceCaptureEnd.cameraFailed));
        return;
      }
      _frames.add(picture);
      final now = _now();
      _runner.captured(now);
      cue.value = _runner.cueAt(now);
      if (_runner.done) {
        _watchdog?.cancel();
        await Future<void>.delayed(FaceTuning.lastTickHold);
        if (!_closed && !_done.isCompleted) _finishRun();
      }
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
      debugPrint(
        'face.fail capture frameBytes=${[for (final f in _frames) f.bytes.length]}',
      );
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
