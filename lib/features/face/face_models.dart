import '../buddy/shared/buddy_json.dart';
import '../buddy/shared/buddy_result.dart';

abstract final class FaceStatusKeys {
  static const none = 'None';
  static const checking = 'Checking';
  static const review = 'Review';
  static const verified = 'Verified';
  static const rejected = 'Rejected';
}

enum FaceUserState {
  checking('Checking'),
  review('Review'),
  verified('Verified'),
  notPassed('NotPassed'),
  tryAgain('TryAgain');

  const FaceUserState(this.wire);
  final String wire;

  static FaceUserState parse(Object? raw) {
    for (final s in values) {
      if (s.wire == raw) return s;
    }
    return FaceUserState.tryAgain;
  }

  String get statusKey => switch (this) {
    FaceUserState.checking => FaceStatusKeys.checking,
    FaceUserState.review => FaceStatusKeys.review,
    FaceUserState.verified => FaceStatusKeys.verified,
    FaceUserState.notPassed => FaceStatusKeys.rejected,
    FaceUserState.tryAgain => FaceStatusKeys.none,
  };
}

/// Why a quality check failed, only for the five reasons the server chooses to show.
enum FaceHint {
  faceNotClear('FaceNotClear'),
  pictureNotClear('PictureNotClear'),
  moreThanOneFace('MoreThanOneFace'),
  photosNoMatch('PhotosNoMatch'),
  appNotConfirmed('AppNotConfirmed');

  const FaceHint(this.wire);
  final String wire;

  static FaceHint? parse(Object? raw) {
    for (final h in values) {
      if (h.wire == raw) return h;
    }
    return null;
  }
}

enum FaceStep {
  blink('blink'),
  turnLeft('turn_left'),
  turnRight('turn_right');

  const FaceStep(this.wire);
  final String wire;

  static FaceStep? parse(Object? raw) {
    for (final s in values) {
      if (s.wire == raw) return s;
    }
    return null;
  }
}

class FaceSession {
  const FaceSession({
    required this.sessionId,
    required this.nonce,
    required this.steps,
    required this.triesLeft,
    required this.integrityNonce,
  });

  final String sessionId;
  final String nonce;
  final List<FaceStep> steps;
  final int triesLeft;
  final String integrityNonce;

  /// Null when the answer is not usable (the server always sends 2 distinct known steps).
  static FaceSession? tryParse(Map<String, dynamic> j) {
    final id = BuddyJson.strOrNull(j['sessionId']);
    final nonce = BuddyJson.strOrNull(j['nonce']);
    final seed = BuddyJson.strOrNull(j['integrityNonce']);
    final raw = j['steps'];
    if (id == null ||
        id.isEmpty ||
        nonce == null ||
        nonce.isEmpty ||
        seed == null ||
        seed.isEmpty ||
        raw is! List)
      return null;
    final steps = <FaceStep>[];
    for (final r in raw) {
      final s = FaceStep.parse(r);
      if (s == null || steps.contains(s)) return null;
      steps.add(s);
    }
    if (steps.length != 2) return null;
    return FaceSession(
      sessionId: id,
      nonce: nonce,
      steps: steps,
      triesLeft: BuddyJson.integer(j['triesLeft']),
      integrityNonce: seed,
    );
  }
}

class FaceStatusInfo {
  const FaceStatusInfo({
    required this.status,
    this.verifiedAt,
    this.triesLeft = 0,
    this.nextTryAt,
    this.photoCount,
    this.lastResult,
    this.lastHint,
  });

  final String status;
  final DateTime? verifiedAt;
  final int triesLeft;
  final DateTime? nextTryAt;

  /// Null when the server did not say: the photo step is never forced on a guess.
  final int? photoCount;
  final FaceUserState? lastResult;
  final FaceHint? lastHint;

  bool get verified => status == FaceStatusKeys.verified;
  bool get inProgress =>
      status == FaceStatusKeys.checking || status == FaceStatusKeys.review;

  factory FaceStatusInfo.fromJson(Map<String, dynamic> j) {
    final last = BuddyJson.mapOrNull(j['lastResult']);
    return FaceStatusInfo(
      status: BuddyJson.str(j['status'], FaceStatusKeys.none),
      verifiedAt: BuddyJson.time(j['verifiedAt']),
      triesLeft: BuddyJson.integer(j['triesLeft']),
      nextTryAt: BuddyJson.time(j['nextTryAt']),
      photoCount: j['photoCount'] == null
          ? null
          : BuddyJson.integer(j['photoCount']),
      lastResult: last == null ? null : FaceUserState.parse(last['state']),
      lastHint: last == null ? null : FaceHint.parse(last['hint']),
    );
  }
}

class FaceCheckInfo {
  const FaceCheckInfo({
    required this.state,
    required this.triesLeft,
    this.nextTryAt,
    this.hint,
  });

  final FaceUserState state;
  final int triesLeft;
  final DateTime? nextTryAt;
  final FaceHint? hint;

  factory FaceCheckInfo.fromJson(Map<String, dynamic> j) => FaceCheckInfo(
    state: FaceUserState.parse(j['state']),
    triesLeft: BuddyJson.integer(j['triesLeft']),
    nextTryAt: BuddyJson.time(j['nextTryAt']),
    hint: FaceHint.parse(j['hint']),
  );
}

/// Every way a face call can end without data. The app switches on this, never on server text (CONTRACT_B 0.6).
enum FaceFail {
  offline,
  busy,
  limited,
  triesExhausted,
  photosRequired,
  alreadyVerified,
  attemptActive,
  locationMissing,
  sessionExpired,
  invalid,
  notFound,
  server;

  static FaceFail of(BuddyResult<Object?> r) {
    switch (r) {
      case BuddyOffline():
        return FaceFail.offline;
      case BuddyFailed(:final statusCode):
        return statusCode == 503 ? FaceFail.busy : FaceFail.server;
      case BuddyRefused(:final type, :final statusCode):
        return switch (type) {
          'FaceBusy' => FaceFail.busy,
          'FaceDisabled' => FaceFail.server,
          'TooManyRequests' => FaceFail.limited,
          'FaceTriesExhausted' => FaceFail.triesExhausted,
          'PhotosRequired' || 'ProfileRequired' => FaceFail.photosRequired,
          'FaceAlreadyVerified' => FaceFail.alreadyVerified,
          'FaceAttemptActive' => FaceFail.attemptActive,
          'FaceLocationMissing' => FaceFail.locationMissing,
          'FaceSessionExpired' => FaceFail.sessionExpired,
          'FaceFramesInvalid' => FaceFail.invalid,
          _ => switch (statusCode) {
            404 => FaceFail.notFound,
            413 => FaceFail.invalid,
            429 => FaceFail.limited,
            503 => FaceFail.busy,
            _ => FaceFail.server,
          },
        };
      case BuddyOk():
        return FaceFail.server;
    }
  }
}
