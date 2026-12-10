abstract final class FaceTuning {
  static const Duration preStepTimeout = Duration(seconds: 12);
  static const Duration stepTimeout = Duration(seconds: 10);
  static const int minStepMs = 450; // server StepMinMs is 300
  static const int maxStepMs = 19000; // server StepMaxMs is 20000
  static const Duration holdStill = Duration(milliseconds: 450);

  /// From a passed step (or the first picture request of a still stage) to the picture; the step timer is stopped meanwhile. Not measured.
  static const Duration holdTimeout = Duration(seconds: 5);

  /// A passed turn is asked again once the head has been back for this long without a picture. Not measured.
  static const Duration turnLostDelay = Duration(milliseconds: 800);

  /// One takePicture including its mesh read (mesh limit 3 s). Not measured.
  static const Duration pictureTimeout = Duration(seconds: 6);

  /// The whole capture from the first reading, so slow or retried pictures leave time for the integrity token (20 s limit).
  static const Duration captureLimit = Duration(seconds: 75);
  static const Duration captureFlash = Duration(milliseconds: 900);

  /// The last tick stays visible this long before the camera screen is left.
  static const Duration lastTickHold = Duration(milliseconds: 500);
  static const Duration problemSwitch = Duration(milliseconds: 500);
  static const Duration problemClear = Duration(milliseconds: 300);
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

  /// Head angle = median of this many readings, so one bad frame neither passes nor breaks a step.
  static const int yawWindow = 3;

  /// ML Kit Euler Y is positive when the face turns to the image's right; in the unmirrored front camera image that is the user's own left.
  static const double userLeftSign = 1;

  static const double blinkClosedFactor = 0.45;
  static const double blinkOpenFactor = 0.75;
  static const int blinksNeeded = 2;
  static const double minOpenEye = 0.4;

  static const double minFaceRatio = 0.34; // server MinFaceEdgeRatio is 0.25

  /// A narrow guide lowers [minFaceRatio] so that a face can still fit, never below this.
  static const double minFaceRatioFloor = 0.28;

  /// The visible outline, as parts of the screen (mock face_camera_mock.html, frames A-D).
  static const double guideWidth = 0.68;
  static const double guideAspect = 1.27; // height / width
  static const double guideCentreY = 0.404;
  static const double guideMaxHeight = 0.45;
  static const double nominalViewWidth = 360;
  static const double nominalViewHeight = 780;

  /// Face against the guide, as parts of the guide's size. None of these is measured on a phone.
  static const double centreSlack = 0.18;
  static const double edgeSlack = 0.08;
  static const double maxFaceWidthFill = 1.05;
  static const double maxFaceHeightFill = 1.0;
  static const double minFaceFill = 0.75;

  /// Limits widen by this once a face is accepted, so a face on the border does not flicker.
  static const double looseFactor = 1.35;

  /// CameraX mirrors the front preview (camera_android_camerax rotated_preview); ML Kit boxes are unmirrored.
  static const bool previewMirrored = true;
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
