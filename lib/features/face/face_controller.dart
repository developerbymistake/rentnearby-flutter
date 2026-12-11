import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../buddy/shared/buddy_json.dart';
import '../buddy/shared/buddy_result.dart';
import '../social/shared/social_me_controller.dart';
import 'face_api.dart';
import 'face_camera_source.dart';
import 'face_capture.dart';
import 'face_device.dart';
import 'face_gate.dart';
import 'face_models.dart';
import 'face_tuning.dart';
import 'integrity_bridge.dart';

/// Which screen of the flow shows. Every answer that is not a final result maps to one of these generic screens.
enum FacePhase {
  loading,
  explainer,
  locationNeeded,
  gpsOff,
  cameraNeeded,
  starting,
  camera,
  sending,
  checking,
  locationNotFound,
  offline,
  review,
  verified,
  failed,
  triesUsed,
  busy,
  limited,
  unavailable,
  cameraProblem,

  /// The phone's own time limit ended the capture; nothing was sent and nothing was rejected.
  timedOut,
}

typedef FaceTokenSource =
    Future<String?> Function(String seed, List<Uint8List> frames);
typedef FaceCaptureFactory = FaceCaptureSession Function(List<FaceStep> steps);

/// The state machine of the photo check on the phone (session, camera, upload, poll, result). The phone never decides "verified".
class FaceController extends GetxController {
  FaceController({
    FaceApi? api,
    FaceDevice? device,
    FaceTokenSource? token,
    FaceCaptureFactory? capture,
    Future<void> Function(Duration)? delay,
    void Function(String status)? onStatus,
    void Function()? onExit,
    Future<void> Function()? onNeedPhotos,
    Duration? nonceBudget,
    Duration? pollWindow,
    Duration? pollCeiling,
  }) : _nonceBudget = nonceBudget ?? FaceTuning.nonceBudget,
       _pollWindow = pollWindow ?? FaceTuning.pollWindow,
       _pollCeiling = pollCeiling ?? FaceTuning.pollCeiling,
       api = api ?? const HttpFaceApi(),
       device = device ?? const PhoneFaceDevice(),
       _token = token ?? IntegrityBridge.instance.tokenFor,
       _capture =
           capture ??
           ((steps) =>
               FaceCaptureSession(steps: steps, source: CameraFaceSource())),
       _delay = delay ?? Future<void>.delayed,
       _onStatus = onStatus ?? _meStatus,
       _onExit = onExit ?? Get.back,
       _onNeedPhotos = onNeedPhotos ?? _openPhotos;

  static FaceController get to => Get.find<FaceController>();
  static FaceController? get maybe =>
      Get.isRegistered<FaceController>() ? Get.find<FaceController>() : null;

  final FaceApi api;
  final FaceDevice device;
  final FaceTokenSource _token;
  final FaceCaptureFactory _capture;
  final Future<void> Function(Duration) _delay;
  final void Function(String) _onStatus;
  final void Function() _onExit;
  final Future<void> Function() _onNeedPhotos;
  final Duration _nonceBudget;
  final Duration _pollWindow;
  final Duration _pollCeiling;

  final Rx<FacePhase> phase = FacePhase.loading.obs;
  final RxInt triesLeft = 0.obs;
  final Rxn<FaceHint> hint = Rxn<FaceHint>();
  final Rxn<DateTime> nextTryAt = Rxn<DateTime>();

  final RxBool accessBlocked = false.obs;

  FaceSession? _session;
  final Stopwatch _sessionClock = Stopwatch();
  FaceUpload? _upload;

  /// Pictures taken but not yet built into an upload (no position or no token): a retry sends them without filming again.
  FaceCapture? _held;
  Future<FaceFix?>? _fix;
  Future<void> Function()? _retry;
  int _pollId = 0;
  bool _waitingForPush = false;
  bool _closed = false;
  bool _starting = false;
  bool _paused = false;
  bool _photosShown = false;

  /// Asked once by this flow, and whether that ask ended without access. Android does not always report a refusal for good,
  /// so any refused ask turns the button into Open Settings; a re-check without asking never turns it back.
  bool _askedLocation = false;
  bool _askedCamera = false;
  bool _locationRefused = false;
  bool _cameraRefused = false;

  FaceSession? get session => _session;

  /// Last failed step, for the device log only: the screen never says which step failed (N-52). No ids, tokens or places.
  String? lastFailure;

  void _note(String failure) {
    lastFailure = failure;
    debugPrint('face.fail $failure');
  }

  FaceCaptureSession newCapture() => _capture(_session!.steps);

  static void _meStatus(String status) =>
      SocialMeController.maybe?.applyFaceStatus(status);

  static Future<void> _openPhotos() async =>
      await Get.toNamed<void>(AppRoutes.yourPhotos);

  @override
  void onClose() {
    _closed = true;
    _pollId++;
    super.onClose();
  }

  void _set(FacePhase p) {
    if (!_closed) phase.value = p;
  }

  Future<void> open() async {
    _set(FacePhase.loading);
    final r = await api.status();
    if (_closed) return;
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      if (!value.verified &&
          !value.inProgress &&
          value.triesLeft > 0 &&
          (value.photoCount ?? FaceGate.minPhotos) < FaceGate.minPhotos) {
        await _needPhotos();
        return;
      }
      _fromStatus(value, entry: true);
      return;
    }
    await _fail(r, step: 'status', retry: open);
  }

  /// Photos come before any permission. Shown once: coming back without them leaves the flow.
  Future<void> _needPhotos() async {
    if (_photosShown) return exit();
    _photosShown = true;
    _set(FacePhase.loading);
    await _onNeedPhotos();
    if (!_closed) await open();
  }

  void _fromStatus(FaceStatusInfo s, {bool entry = false}) {
    final wasReview = phase.value == FacePhase.review;
    triesLeft.value = s.triesLeft;
    nextTryAt.value = s.nextTryAt;
    hint.value = null;
    _onStatus(s.status);
    if (s.verified) {
      _set(FacePhase.verified);
    } else if (s.status == FaceStatusKeys.review) {
      _set(FacePhase.review);
    } else if (s.status == FaceStatusKeys.checking) {
      _set(FacePhase.checking);
      unawaited(_poll(null));
    } else if (!entry) {
      if (s.triesLeft < 1) {
        _set(FacePhase.triesUsed);
      } else if (s.status == FaceStatusKeys.rejected) {
        hint.value = s.lastHint;
        _set(FacePhase.failed);
      } else if (wasReview) {
        // The team asked for a new check.
        _set(FacePhase.explainer);
      } else {
        // No verdict: the check could not run.
        _unavailable('status noVerdict');
      }
    } else {
      _set(s.triesLeft < 1 ? FacePhase.triesUsed : FacePhase.explainer);
    }
  }

  Future<void> start({bool ask = true}) async {
    if (_starting) return;
    _starting = true;
    try {
      if (!await _access(ask)) return;
      final held = _held;
      if (held != null && _sessionClock.elapsed <= _nonceBudget) {
        await _send(held);
      } else {
        await _openSession();
      }
    } finally {
      _starting = false;
    }
  }

  Future<bool> _access(bool ask) async {
    final askLocation = ask || !_askedLocation;
    final loc = await device.locationAccess(ask: askLocation);
    if (askLocation) _askedLocation = true;
    if (loc == FaceAccess.granted) {
      _locationRefused = false;
    } else {
      if (askLocation || loc == FaceAccess.blocked) _locationRefused = true;
      accessBlocked.value = _locationRefused;
      _set(FacePhase.locationNeeded);
      return false;
    }
    if (!await device.gpsOn()) {
      _set(FacePhase.gpsOff);
      return false;
    }
    final askCamera = ask || !_askedCamera;
    final cam = await device.cameraAccess(ask: askCamera);
    if (askCamera) _askedCamera = true;
    if (cam == FaceAccess.granted) {
      _cameraRefused = false;
    } else {
      if (askCamera || cam == FaceAccess.blocked) _cameraRefused = true;
      accessBlocked.value = _cameraRefused;
      _set(FacePhase.cameraNeeded);
      return false;
    }
    return true;
  }

  Future<void> allowLocation() async {
    if (_locationRefused &&
        await device.locationAccess() != FaceAccess.granted) {
      await device.openAppSettings();
      return;
    }
    await start();
  }

  Future<void> enableGps() => device.openLocationSettings();

  Future<void> allowCamera() async {
    if (_cameraRefused && await device.cameraAccess() != FaceAccess.granted) {
      await device.openAppSettings();
      return;
    }
    await start();
  }

  Future<void> _openSession() async {
    _set(FacePhase.starting);
    _held = null;
    _upload = null;
    final id = await device.deviceId();
    final r = await api.createSession(id);
    if (r case BuddyOk<FaceSession>(:final value)) {
      _session = value;
      _sessionClock
        ..reset()
        ..start();
      // Read beside the camera, so a slow position does not hold the upload.
      _fix = device.fix();
      triesLeft.value = value.triesLeft;
      hint.value = null;
      _set(FacePhase.camera);
      return;
    }
    await _fail(r, step: 'session', retry: _openSession);
  }

  Future<void> onCaptured(FaceCaptureOutcome outcome) async {
    switch (outcome.end) {
      case FaceCaptureEnd.done:
        await _send(outcome.capture!);
      case FaceCaptureEnd.cancelled:
        if (phase.value == FacePhase.camera) _set(FacePhase.explainer);
      case FaceCaptureEnd.cameraFailed:
        await _cameraFailed();
      case FaceCaptureEnd.timeout:
        _note('capture timeout');
        _set(FacePhase.timedOut);
      case FaceCaptureEnd.tooLarge:
        _unavailable('capture tooLarge');
    }
  }

  Future<void> _cameraFailed() async {
    final cam = await device.cameraAccess();
    if (cam != FaceAccess.granted) {
      _cameraRefused = true;
      accessBlocked.value = true;
      _set(FacePhase.cameraNeeded);
      return;
    }
    _retry = start;
    _set(FacePhase.cameraProblem);
  }

  void _unavailable(String failure) {
    _note(failure);
    _retry = start;
    _set(FacePhase.unavailable);
  }

  Future<void> _send(FaceCapture capture) async {
    final s = _session;
    if (s == null) return _unavailable('send noSession');
    _held = capture;
    _set(FacePhase.sending);
    var fix = await _fix;
    _fix = null;
    fix ??= await device.fix();
    if (fix == null) {
      _retry = start;
      return _set(
        await device.gpsOn() ? FacePhase.locationNotFound : FacePhase.gpsOff,
      );
    }
    final integrity = await _token(s.integrityNonce, capture.frames);
    if (integrity == null) return _unavailable('integrity noToken');
    final deviceId = await device.deviceId();
    if (_sessionClock.elapsed > _nonceBudget) {
      _held = null;
      return _unavailable(
        'send nonceBudget seconds=${_sessionClock.elapsed.inSeconds}',
      );
    }
    _held = null;
    _upload = FaceUpload(
      sessionId: s.sessionId,
      attempt: 1,
      frames: capture.frames,
      meta: {
        'nonce': s.nonce,
        'deviceId': deviceId,
        'integrityToken': integrity,
        'lens': 'front',
        'orientation': 'portrait',
        'stepTimingsMs': capture.stepTimingsMs,
        'location': fix.toJson(),
        'landmarks': ?capture.landmarks,
      },
    );
    await _post();
  }

  Future<void> _post() async {
    final up = _upload;
    if (up == null) return _unavailable('upload nothingHeld');
    _set(FacePhase.sending);
    final r = await api.sendFrames(up);
    if (r case BuddyOk<String>(:final value)) {
      _upload = null;
      _set(FacePhase.checking);
      unawaited(_poll(value));
      return;
    }
    // The same key is safe to send again while the server could not take it.
    switch (FaceFail.of(r)) {
      case FaceFail.offline || FaceFail.busy || FaceFail.server:
        await _fail(r, step: 'upload', retry: _post);
      default:
        _upload = null;
        await _fail(r, step: 'upload', retry: start);
    }
  }

  Future<void> _poll(String? checkId) async {
    final id = ++_pollId;
    _waitingForPush = false;
    final clock = Stopwatch()..start();
    var i = 0;
    while (id == _pollId && !_closed) {
      await _delay(
        clock.elapsed > _pollWindow
            ? FaceTuning.pollLate
            : i < FaceTuning.pollFast.length
            ? FaceTuning.pollFast[i]
            : FaceTuning.pollSlow,
      );
      i++;
      if (id != _pollId || _closed) return;
      if (_paused || clock.elapsed > _pollCeiling) {
        _waitingForPush = true;
        return;
      }
      if (await _pollOnce(checkId)) return;
    }
  }

  Future<bool> _pollOnce(String? checkId) async {
    if (checkId == null) {
      final r = await api.status();
      if (r case BuddyOk<FaceStatusInfo>(:final value)) {
        if (value.status == FaceStatusKeys.checking) return false;
        _fromStatus(value);
        return true;
      }
      return false;
    }
    final r = await api.check(checkId);
    if (r case BuddyOk<FaceCheckInfo>(:final value)) return _settle(value);
    if (FaceFail.of(r) == FaceFail.notFound) {
      final s = await api.status();
      if (s case BuddyOk<FaceStatusInfo>(:final value)) {
        _fromStatus(value);
        return true;
      }
    }
    return false;
  }

  bool _settle(FaceCheckInfo c) {
    triesLeft.value = c.triesLeft;
    nextTryAt.value = c.nextTryAt;
    hint.value = null;
    switch (c.state) {
      case FaceUserState.checking:
        return false;
      case FaceUserState.review:
        _onStatus(FaceStatusKeys.review);
        _set(FacePhase.review);
      case FaceUserState.verified:
        _onStatus(FaceStatusKeys.verified);
        _set(FacePhase.verified);
      case FaceUserState.notPassed:
        _onStatus(c.state.statusKey);
        if (c.triesLeft >= 1) hint.value = c.hint;
        _set(c.triesLeft < 1 ? FacePhase.triesUsed : FacePhase.failed);
      case FaceUserState.tryAgain:
        _onStatus(c.state.statusKey);
        if (c.triesLeft < 1) {
          _set(FacePhase.triesUsed);
        } else {
          _unavailable('check tryAgain');
        }
    }
    return true;
  }

  Future<void> onPush() async {
    if (phase.value != FacePhase.checking && phase.value != FacePhase.review)
      return;
    final r = await api.status();
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      if (value.status == FaceStatusKeys.checking) return;
      _pollId++;
      _fromStatus(value);
    }
  }

  void onPaused() {
    _paused = true;
    if (phase.value == FacePhase.checking) {
      _pollId++;
      _waitingForPush = true;
    }
  }

  void onResumed() {
    _paused = false;
    switch (phase.value) {
      case FacePhase.locationNeeded ||
          FacePhase.gpsOff ||
          FacePhase.cameraNeeded:
        unawaited(start(ask: false));
      case FacePhase.checking when _waitingForPush:
        unawaited(_poll(null));
      default:
        break;
    }
  }

  Future<void> _fail(
    BuddyResult<Object?> r, {
    required String step,
    required Future<void> Function() retry,
  }) async {
    _retry = retry;
    _note('$step ${_describe(r)}');
    switch (FaceFail.of(r)) {
      case FaceFail.offline:
        _set(FacePhase.offline);
      case FaceFail.busy:
        _set(FacePhase.busy);
      case FaceFail.limited:
        _set(FacePhase.limited);
      case FaceFail.server ||
          FaceFail.sessionExpired ||
          FaceFail.invalid ||
          FaceFail.notFound:
        _set(FacePhase.unavailable);
      case FaceFail.triesExhausted:
        triesLeft.value = 0;
        if (r case BuddyRefused(:final data)) {
          nextTryAt.value = BuddyJson.time(data['nextTryAt']);
        }
        _set(FacePhase.triesUsed);
      case FaceFail.photosRequired:
        await _needPhotos();
      case FaceFail.alreadyVerified || FaceFail.attemptActive:
        await _refreshStatus();
      case FaceFail.locationMissing:
        _set(FacePhase.locationNotFound);
    }
  }

  Future<void> _refreshStatus() async {
    final r = await api.status();
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      _fromStatus(value);
    } else {
      _note('refresh ${_describe(r)}');
      _set(FacePhase.unavailable);
    }
  }

  /// Server type and HTTP status only: an error message can carry a URL with ids.
  static String _describe(BuddyResult<Object?> r) => switch (r) {
    BuddyRefused(:final type, :final statusCode) =>
      'http=$statusCode type=$type',
    BuddyFailed(:final statusCode, :final type) =>
      'failed http=$statusCode type=$type',
    BuddyOffline(:final slow) => 'offline slow=$slow',
    BuddyOk() => 'ok',
  };

  Future<void> tryAgain() async {
    final retry = _retry;
    _retry = null;
    if (phase.value == FacePhase.failed ||
        phase.value == FacePhase.timedOut ||
        retry == null) {
      await start();
    } else {
      await retry();
    }
  }

  void exit() => _onExit();

  @visibleForTesting
  FaceUpload? get heldUpload => _upload;
}
