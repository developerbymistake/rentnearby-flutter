import 'dart:typed_data';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/face/face_api.dart';
import 'package:bakhli/features/face/face_capture.dart';
import 'package:bakhli/features/face/face_controller.dart';
import 'package:bakhli/features/face/face_device.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:flutter_test/flutter_test.dart' show addTearDown;

BuddyRefused<T> refused<T>(
  String type,
  int status, {
  Map<String, dynamic> data = const {},
}) => BuddyRefused<T>(type: type, statusCode: status, data: data);

const FaceSession fakeSession = FaceSession(
  sessionId: 'sid-1',
  nonce: 'nonce-1',
  steps: [FaceStep.blink, FaceStep.turnLeft],
  triesLeft: 3,
  integrityNonce: 'seed-1',
);

FaceStatusInfo statusOf(
  String status, {
  int tries = 3,
  DateTime? verifiedAt,
  int photos = 2,
  FaceHint? hint,
}) => FaceStatusInfo(
  status: status,
  triesLeft: tries,
  verifiedAt: verifiedAt,
  photoCount: photos,
  lastHint: hint,
);

class FakeFaceApi implements FaceApi {
  final List<BuddyResult<FaceStatusInfo>> statuses = [];
  BuddyResult<FaceStatusInfo> lastStatus = BuddyOk(statusOf('None'));
  BuddyResult<FaceSession> session = const BuddyOk(fakeSession);
  final List<BuddyResult<String>> sends = [];
  final List<BuddyResult<FaceCheckInfo>> checks = [];
  BuddyResult<FaceCheckInfo> lastCheck = const BuddyOk(
    FaceCheckInfo(state: FaceUserState.checking, triesLeft: 2),
  );

  int statusCalls = 0;
  int sessionCalls = 0;
  int checkCalls = 0;
  final List<String> deviceIds = [];
  final List<FaceUpload> uploads = [];

  @override
  Future<BuddyResult<FaceStatusInfo>> status() async {
    statusCalls++;
    if (statuses.isNotEmpty) lastStatus = statuses.removeAt(0);
    return lastStatus;
  }

  @override
  Future<BuddyResult<FaceSession>> createSession(String deviceId) async {
    sessionCalls++;
    deviceIds.add(deviceId);
    return session;
  }

  @override
  Future<BuddyResult<String>> sendFrames(FaceUpload upload) async {
    uploads.add(upload);
    return sends.isEmpty ? const BuddyOk('check-1') : sends.removeAt(0);
  }

  @override
  Future<BuddyResult<FaceCheckInfo>> check(String checkId) async {
    checkCalls++;
    if (checks.isNotEmpty) lastCheck = checks.removeAt(0);
    return lastCheck;
  }
}

class FakeFaceDevice implements FaceDevice {
  FaceAccess location = FaceAccess.granted;
  FaceAccess camera = FaceAccess.granted;
  bool gps = true;
  FaceFix? position = const FaceFix(
    lat: 30.3,
    lon: 78.0,
    accuracy: 12,
    mock: false,
  );

  /// What the OS answers to a request; a later read without asking still says [location] / [camera] (Android hides a refusal for good).
  FaceAccess? locationOnAsk;
  FaceAccess? cameraOnAsk;

  int settingsOpened = 0;
  int locationSettingsOpened = 0;
  int fixCalls = 0;
  final List<bool> asked = [];
  final List<bool> cameraAsked = [];

  @override
  Future<bool> gpsOn() async => gps;

  @override
  Future<FaceAccess> locationAccess({bool ask = false}) async {
    asked.add(ask);
    return ask ? locationOnAsk ?? location : location;
  }

  @override
  Future<FaceAccess> cameraAccess({bool ask = false}) async {
    cameraAsked.add(ask);
    return ask ? cameraOnAsk ?? camera : camera;
  }

  @override
  Future<FaceFix?> fix() async {
    fixCalls++;
    return position;
  }

  @override
  Future<String> deviceId() async => 'device-1';

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

FaceCapture fakeCapture({bool landmarks = true}) => FaceCapture(
  frames: [
    for (var i = 1; i <= 4; i++) Uint8List.fromList([0xFF, 0xD8, 0xFF, i]),
  ],
  stepTimingsMs: const [1800, 2400],
  landmarks: landmarks
      ? [
          for (var i = 0; i < 4; i++)
            {
              'nose': [0.5, 0.5, 0.0],
              'left': [0.25, 0.5, 0.0],
              'right': [0.75, 0.5, 0.0],
            },
        ]
      : null,
);

class Rig {
  Rig({
    Duration? nonceBudget,
    Duration? pollWindow,
    Duration? pollCeiling,
    Future<String?> Function(String, List<Uint8List>)? token,
  }) {
    controller = FaceController(
      api: api,
      device: device,
      token: token ?? (seed, frames) async => 'token-for-$seed',
      capture: (steps) => throw StateError('the camera must not be built here'),
      delay: (d) async {
        delays.add(d);
        await Future<void>.delayed(Duration.zero);
      },
      onStatus: statuses.add,
      onExit: () => exits++,
      onNeedPhotos: () async {
        photosOpened++;
        await afterPhotos?.call();
      },
      nonceBudget: nonceBudget,
      pollWindow: pollWindow,
      pollCeiling: pollCeiling,
    );
    addTearDown(controller.onClose);
  }

  final FakeFaceApi api = FakeFaceApi();
  final FakeFaceDevice device = FakeFaceDevice();
  late final FaceController controller;
  final List<Duration> delays = [];
  final List<String> statuses = [];
  int exits = 0;
  int photosOpened = 0;
  Future<void> Function()? afterPhotos;

  FacePhase get phase => controller.phase.value;
}

abstract final class StatusAnswer {
  static BuddyResult<FaceStatusInfo> of(String status, {int tries = 3}) =>
      BuddyOk(statusOf(status, tries: tries));
  static BuddyResult<FaceStatusInfo> verified() => of('Verified');
  static BuddyResult<FaceStatusInfo> refused(String type, int status) =>
      BuddyRefused<FaceStatusInfo>(type: type, statusCode: status);
  static BuddyResult<FaceStatusInfo> offline() =>
      const BuddyOffline<FaceStatusInfo>();
}
