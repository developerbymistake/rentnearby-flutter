import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../buddy/shared/buddy_result.dart';
import '../social/shared/social_me_controller.dart';
import 'face_api.dart';
import 'face_camera_source.dart';
import 'face_capture.dart';
import 'face_device.dart';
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
  offline,
  review,
  verified,
  failed,
  triesUsed,
  busy,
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
    void Function()? onNeedPhotos,
    Duration? nonceBudget,
    Duration? pollWindow,
  }) : _nonceBudget = nonceBudget ?? FaceTuning.nonceBudget,
       _pollWindow = pollWindow ?? FaceTuning.pollWindow,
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
  final void Function() _onNeedPhotos;
  final Duration _nonceBudget;
  final Duration _pollWindow;

  final Rx<FacePhase> phase = FacePhase.loading.obs;
  final RxInt triesLeft = 0.obs;
  final Rxn<DateTime> nextTryAt = Rxn<DateTime>();

  final RxBool accessBlocked = false.obs;

  FaceSession? _session;
  final Stopwatch _sessionClock = Stopwatch();
  FaceUpload? _upload;
  Future<void> Function()? _retry;
  int _pollId = 0;
  bool _waitingForPush = false;
  bool _closed = false;
  bool _starting = false;

  FaceSession? get session => _session;

  FaceCaptureSession newCapture() => _capture(_session!.steps);

  static void _meStatus(String status) =>
      SocialMeController.maybe?.applyFaceStatus(status);

  static void _openPhotos() => Get.offNamed<void>(AppRoutes.yourPhotos);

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
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      _fromStatus(value, entry: true);
      return;
    }
    _fail(FaceFail.of(r), retry: open);
  }

  void _fromStatus(FaceStatusInfo s, {bool entry = false}) {
    triesLeft.value = s.triesLeft;
    nextTryAt.value = s.nextTryAt;
    _onStatus(s.status);
    if (s.verified) {
      _set(FacePhase.verified);
    } else if (s.status == FaceStatusKeys.review) {
      _set(FacePhase.review);
    } else if (s.status == FaceStatusKeys.checking) {
      _set(FacePhase.checking);
      unawaited(_poll(null));
    } else if (!entry) {
      _set(s.triesLeft < 1 ? FacePhase.triesUsed : FacePhase.failed);
    } else {
      _set(s.triesLeft < 1 ? FacePhase.triesUsed : FacePhase.explainer);
    }
  }

  Future<void> start({bool ask = true}) async {
    if (_starting) return;
    _starting = true;
    try {
      if (!await _access(ask)) return;
      await _openSession();
    } finally {
      _starting = false;
    }
  }

  Future<bool> _access(bool ask) async {
    final loc = await device.locationAccess(ask: ask);
    if (loc != FaceAccess.granted) {
      accessBlocked.value = loc == FaceAccess.blocked;
      _set(FacePhase.locationNeeded);
      return false;
    }
    if (!await device.gpsOn()) {
      _set(FacePhase.gpsOff);
      return false;
    }
    final cam = await device.cameraAccess(ask: ask);
    if (cam != FaceAccess.granted) {
      accessBlocked.value = cam == FaceAccess.blocked;
      _set(FacePhase.cameraNeeded);
      return false;
    }
    return true;
  }

  Future<void> allowLocation() async {
    if (await device.locationAccess() == FaceAccess.blocked) {
      await device.openAppSettings();
      return;
    }
    await start();
  }

  Future<void> enableGps() => device.openLocationSettings();

  Future<void> allowCamera() async {
    if (await device.cameraAccess() == FaceAccess.blocked) {
      await device.openAppSettings();
      return;
    }
    await start();
  }

  Future<void> _openSession() async {
    _set(FacePhase.starting);
    final id = await device.deviceId();
    final r = await api.createSession(id);
    if (r case BuddyOk<FaceSession>(:final value)) {
      _session = value;
      _sessionClock
        ..reset()
        ..start();
      triesLeft.value = value.triesLeft;
      _set(FacePhase.camera);
      return;
    }
    _fail(FaceFail.of(r), retry: _openSession);
  }

  Future<void> onCaptured(FaceCaptureOutcome outcome) async {
    switch (outcome.end) {
      case FaceCaptureEnd.done:
        await _send(outcome.capture!);
      case FaceCaptureEnd.cancelled:
        if (phase.value == FacePhase.camera) _set(FacePhase.explainer);
      case FaceCaptureEnd.cameraFailed:
        accessBlocked.value = false;
        _set(FacePhase.cameraNeeded);
      case FaceCaptureEnd.timeout:
      case FaceCaptureEnd.tooLarge:
        _set(FacePhase.failed);
    }
  }

  Future<void> _send(FaceCapture capture) async {
    final s = _session;
    if (s == null) return _set(FacePhase.failed);
    _set(FacePhase.sending);
    if (_sessionClock.elapsed > _nonceBudget) return _set(FacePhase.failed);
    final fix = await device.fix();
    if (fix == null)
      return _set(
        await device.gpsOn() ? FacePhase.locationNeeded : FacePhase.gpsOff,
      );
    final integrity = await _token(s.integrityNonce, capture.frames);
    if (integrity == null) return _set(FacePhase.failed);
    _upload = FaceUpload(
      sessionId: s.sessionId,
      attempt: 1,
      frames: capture.frames,
      meta: {
        'nonce': s.nonce,
        'deviceId': await device.deviceId(),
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
    if (up == null) return _set(FacePhase.failed);
    final r = await api.sendFrames(up);
    if (r case BuddyOk<String>(:final value)) {
      _upload = null;
      _set(FacePhase.checking);
      unawaited(_poll(value));
      return;
    }
    final why = FaceFail.of(r);
    if (why == FaceFail.offline) {
      _set(FacePhase.offline);
      _retry = _post;
      return;
    }
    if (why == FaceFail.busy) {
      _fail(why, retry: _post);
      return;
    }
    _upload = null;
    _fail(why, retry: start);
  }

  Future<void> _poll(String? checkId) async {
    final id = ++_pollId;
    _waitingForPush = false;
    final clock = Stopwatch()..start();
    var i = 0;
    while (id == _pollId && !_closed) {
      await _delay(
        i < FaceTuning.pollFast.length
            ? FaceTuning.pollFast[i]
            : FaceTuning.pollSlow,
      );
      i++;
      if (id != _pollId || _closed) return;
      if (clock.elapsed > _pollWindow) {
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
      case FaceUserState.tryAgain:
        _onStatus(c.state.statusKey);
        _set(c.triesLeft < 1 ? FacePhase.triesUsed : FacePhase.failed);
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

  void onResumed() {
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

  void _fail(FaceFail why, {required Future<void> Function() retry}) {
    _retry = retry;
    switch (why) {
      case FaceFail.offline:
        _set(FacePhase.offline);
      case FaceFail.busy || FaceFail.server:
        _set(FacePhase.busy);
      case FaceFail.triesExhausted:
        triesLeft.value = 0;
        _set(FacePhase.triesUsed);
      case FaceFail.photosRequired:
        _onNeedPhotos();
      case FaceFail.alreadyVerified || FaceFail.attemptActive:
        unawaited(_refreshStatus());
      case FaceFail.locationMissing:
        _set(FacePhase.locationNeeded);
      case FaceFail.sessionExpired || FaceFail.invalid || FaceFail.notFound:
        _set(FacePhase.failed);
    }
  }

  Future<void> _refreshStatus() async {
    final r = await api.status();
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      _fromStatus(value);
    } else {
      _set(FacePhase.busy);
    }
  }

  Future<void> tryAgain() async {
    final retry = _retry;
    _retry = null;
    if ((phase.value == FacePhase.offline || phase.value == FacePhase.busy) &&
        retry != null) {
      await retry();
    } else {
      await start();
    }
  }

  void exit() => _onExit();

  @visibleForTesting
  FaceUpload? get heldUpload => _upload;
}
