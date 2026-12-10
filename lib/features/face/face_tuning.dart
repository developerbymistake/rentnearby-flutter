abstract final class FaceTuning {
  static const Duration preStepTimeout = Duration(seconds: 12);
  static const Duration stepTimeout = Duration(seconds: 10);
  static const int minStepMs = 450; // server StepMinMs is 300
  static const int maxStepMs = 19000; // server StepMaxMs is 20000
  static const Duration holdStill = Duration(milliseconds: 450);
  static const Duration problemDelay = Duration(milliseconds: 800);
  static const Duration captureGap = Duration(milliseconds: 250);
  static const Duration noSampleLimit = Duration(seconds: 5);

  /// The nonce dies 120 s after the session answer; the phone counts its own clock and never trusts expiresAt against the device clock.
  static const Duration nonceBudget = Duration(seconds: 105);
  static const Duration uploadTimeout = Duration(seconds: 45);

  static const double frontalDegrees = 12;
  static const double stillYawDegrees = 6;
  static const double turnDegrees = 25; // server MinYawSpan 0.15 on the picture
  static const int stillSamples = 4;

  /// ML Kit Euler Y is positive when the face turns to the image's right; in the unmirrored front camera image that is the user's own left.
  static const double userLeftSign = 1;

  static const double blinkClosedFactor = 0.45;
  static const double blinkOpenFactor = 0.75;
  static const int blinksNeeded = 2;
  static const double minOpenEye = 0.4;

  static const double minFaceRatio = 0.34; // server MinFaceEdgeRatio is 0.25
  static const double centerX = 0.5;
  static const double centerY = 0.45;
  static const double centerSlackX = 0.22;
  static const double centerSlackY = 0.28;
  static const double minBrightness = 55; // server 45
  static const double maxBrightness = 220; // server 230

  static const int minFrames = 3;
  static const int maxFrames = 5;
  static const int totalBytesMax = 1024 * 1024; // server FramesTotalBytes

  static const List<Duration> pollFast = [
    Duration(seconds: 2),
    Duration(seconds: 2),
    Duration(seconds: 2),
    Duration(seconds: 2),
    Duration(seconds: 2),
  ];
  static const Duration pollSlow = Duration(seconds: 5);
  static const Duration pollWindow = Duration(seconds: 60);

  /// After the window the open screen keeps looking, more slowly, until the ceiling; then only a push or a return wakes it.
  static const Duration pollLate = Duration(seconds: 15);
  static const Duration pollCeiling = Duration(minutes: 10);
}
