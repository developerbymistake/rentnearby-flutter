import '../../config/notification_types.dart';
import '../social/shared/social_me_controller.dart';
import 'face_controller.dart';
import 'face_models.dart';

/// A face push (wire `face_*`, or the hub type) moves the tick and the Profile card at once and wakes an open screen.
abstract final class FacePush {
  static bool handles(String? type) => statusFor(type) != null;

  /// The Users.FaceStatus the notice leaves behind; null for any other type.
  static String? statusFor(String? type) => switch (type) {
    NotificationTypeKeys.faceVerified ||
    NotificationTypeKeys.faceVerifiedWire => FaceStatusKeys.verified,
    NotificationTypeKeys.faceUnderReview ||
    NotificationTypeKeys.faceUnderReviewWire => FaceStatusKeys.review,
    NotificationTypeKeys.faceNotPassed ||
    NotificationTypeKeys.faceNotPassedWire ||
    NotificationTypeKeys.faceRejected ||
    NotificationTypeKeys.faceRejectedWire => FaceStatusKeys.rejected,
    NotificationTypeKeys.faceRetake ||
    NotificationTypeKeys.faceRetakeWire => FaceStatusKeys.none,
    _ => null,
  };

  static void onPush(String? type) {
    final status = statusFor(type);
    if (status == null) return;
    SocialMeController.maybe?.applyFaceStatus(status);
    FaceController.maybe?.onPush();
  }
}
