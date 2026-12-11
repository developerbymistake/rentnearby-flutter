import 'face_models.dart';

/// All copy of the photo check. Nothing here says how the check works; only the five quality hints say what to fix, never which step failed (N-52, N-53, N-55).
abstract final class FaceStrings {
  static const explainerTitle = "Let's verify your profile";
  static const explainerSub = 'This helps build trust on Bakhli.';
  static const tipFaceTitle = 'Position your face';
  static const tipFaceLine = 'Center your face inside the circle';
  static const tipLightTitle = 'Good lighting';
  static const tipLightLine = 'Stand in a bright place';
  static const tipLookTitle = 'Look at the camera';
  static const tipLookLine = 'Keep your eyes open.';
  static const guidelines =
      'Before you start, make sure your profile photos follow our photo guidelines.';
  static const noticeBefore =
      'We use your camera, location and profile photos to verify your profile. See our ';
  static const noticeLink = 'Privacy Policy';
  static const noticeAfter = ' for details. By tapping Start, you agree.';
  static const start = 'Start';

  static const locationTitle = 'Location access needed';
  static const locationSub =
      'We need your location to verify your profile. Please allow it to continue.';
  static const locationSubSettings =
      'We need your location to verify your profile. Turn it on in Settings.';
  static const noFixTitle = 'We could not find your location';
  static const noFixSub = 'Move near a window or outside, then try again.';
  static const allowLocation = 'Allow location';
  static const allowCamera = 'Allow camera';
  static const openSettings = 'Open Settings';
  static const notNow = 'Not now';
  static const gpsTitle = 'Location is off';
  static const gpsSub = 'Please turn on GPS to continue.';
  static const enableLocation = 'Enable Location';
  static const checkAgain = 'Check Again';
  static const cameraTitle = 'Camera access needed';
  static const cameraSub =
      'We need the camera to check it is really you. Please allow it to continue.';
  static const cameraSubSettings =
      'We need the camera to check it is really you. Turn it on in Settings.';
  static const cameraProblemTitle = 'Camera could not start';
  static const cameraProblemSub = 'Close other camera apps and try again.';

  static const lookStraight = 'Look straight';
  static const blink = 'Blink twice';
  static const turnLeft = 'Turn your head left';
  static const turnRight = 'Turn your head right';
  static const problemFace = 'Keep your face inside the circle';
  static const problemDark = 'Too dark, find more light';
  static const problemBright = 'Too bright, move away from the light';
  static const problemFar = 'Move a little closer';
  static const problemClose = 'Move back a little';
  static const problemSeveral = 'Only one person in the picture';
  static const closeLabel = 'Close';
  static const holdStill = 'Hold still';
  static String blinkCount(int done, int of) => '$done of $of';

  static const timedOutTitle = 'Time ran out';
  static const timedOutSub = 'We did not catch the last step.';
  static const tipSlow = 'Turn slowly and keep your eyes on the screen';
  static const tipTick = 'Hold until you see the green tick';

  static const checkingTitle = 'Checking... please wait';
  static const checkingSub =
      'This takes a few seconds. Please keep the app open.';
  static const cancel = 'Cancel';
  static const offlineTitle = 'No internet';
  static const offlineSub = 'We could not send your check. Try again.';
  static const tryAgain = 'Try again';

  static const verifiedTitle = 'You are photo verified';
  static const verifiedSub =
      'Our team approved your photo check. A blue tick now shows next to your name.';
  static const verifiedBadge = 'Photo verified';
  static const continueLabel = 'Continue';
  static const reviewTitle = 'We are checking your photos';
  static const reviewSub =
      'Thanks! Our team is reviewing your photos. We will let you know here and by notification.';
  static const reviewTime = 'This can take up to a day.';
  static const done = 'Done';
  static const failedTitle = 'We could not verify you';
  static const tipBright = 'Find a bright place';
  static const tipInside = 'Keep your face inside the circle';
  static const tipClear = 'No sunglasses or masks';
  static const triesUsedTitle = 'Try again later';
  static const triesUsedSub =
      'You have used all tries for today. Please try again later.';
  static const ok = 'OK';
  static const busyTitle = 'Please try again soon';
  static const busySub =
      'Many people are verifying right now. Please try again in a little while.';

  static const unavailableTitle = 'We could not check right now';
  static const unavailableSub = 'Please try again in a little while.';
  static const limitedTitle = 'Too many tries';
  static const limitedSub = 'Please try again later.';

  static String triesUsedAfter(String when) =>
      'You have used all tries for today. You can try again after $when.';

  static String cardTriesAfter(String when) => 'You can try again after $when.';

  static String _triesLeftLine(int triesLeft) {
    final n = triesLeft < 1 ? 1 : triesLeft;
    return 'You have $n ${n == 1 ? 'try' : 'tries'} left today.';
  }

  static String failedSub(int triesLeft) =>
      'Please try again. ${_triesLeftLine(triesLeft)} A few things help:';

  static const tipSteady = 'Hold your phone steady';
  static const tipOnlyYou = 'Only you in the picture';
  static const tipPhotosClear = 'Your face clearly visible in every photo';
  static const tipNoFilters = 'No filters, masks or sunglasses';
  static const tipGetApp = 'Get the app from Google Play';

  static String hintTitle(FaceHint h) => switch (h) {
    FaceHint.faceNotClear => 'We could not see your face',
    FaceHint.pictureNotClear => 'The picture was not clear',
    FaceHint.moreThanOneFace => 'We saw more than one face',
    FaceHint.photosNoMatch => 'Your selfie did not match your photos',
    FaceHint.appNotConfirmed => 'We could not confirm your app',
  };

  static String hintSub(FaceHint h, int triesLeft) {
    final what = switch (h) {
      FaceHint.faceNotClear =>
        'Move a little closer so your face fills the circle.',
      FaceHint.pictureNotClear =>
        'Please find a bright place and hold your phone steady.',
      FaceHint.moreThanOneFace =>
        'Please make sure only you are in the picture.',
      FaceHint.photosNoMatch =>
        'Please use clear, front-facing photos of yourself on your profile.',
      FaceHint.appNotConfirmed =>
        'Please install Bakhli from Google Play and try again.',
    };
    return '$what ${_triesLeftLine(triesLeft)}';
  }

  static const cardNotVerifiedTitle = 'Verify your profile';
  static const cardNotVerifiedLine = 'Verified profiles are trusted more';
  static const cardReviewTitle = reviewTitle;
  static const cardReviewLine = reviewTime;
  static const cardVerifiedTitle = verifiedBadge;
  static const cardVerifiedLine = 'Your profile has a blue tick.';
  static const cardTriesTitle = triesUsedTitle;
  static const cardTriesLine = 'You have used all tries for today.';

  static String cardVerifiedOn(String date) => 'Verified on $date';
}
