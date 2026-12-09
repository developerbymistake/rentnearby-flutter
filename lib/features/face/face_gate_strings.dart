import '../outings/models/outing_models.dart';
import 'face_strings.dart';

/// Gate sheet copy (frames gate_01..07, verifyflow_21). Nothing here says how the check works or why one failed (N-52, N-53).
abstract final class FaceGateStrings {
  static const verifyTitle = 'Verify your photo first';
  static const verifyNow = 'Verify now';
  static const notNow = FaceStrings.notNow;

  static const photosTitle = 'Add at least 2 photos first';
  static const photosBody =
      'Your photo check needs at least 2 clear photos of you. Add them, then verify.';
  static const addPhotos = 'Add photos';

  static const reviewTitle = 'Waiting for approval';
  static const reviewBody = FaceStrings.reviewSub;
  static const reviewTime = FaceStrings.reviewTime;
  static const ok = FaceStrings.ok;

  static const verifiedTitle = FaceStrings.verifiedTitle;
  static const verifiedBody =
      'Your profile now shows a blue tick. You can create plans and send join requests.';

  static const reverifyTitle = 'Verify your photo again';
  static const reverifyBody =
      'Your photos changed, so your blue tick is off for now. Verify again to get it back.';

  static String verifyBody(FaceGateReason r) => switch (r) {
    FaceGateReason.createPlan =>
      'Only photo-verified travellers can create plans. It takes about a minute.',
    FaceGateReason.createEvent =>
      'Only photo-verified travellers can create events. It takes about a minute.',
    FaceGateReason.createRide =>
      'Only photo-verified travellers can offer rides. It takes about a minute.',
    FaceGateReason.join =>
      'Only photo-verified travellers can join plans, events and rides. It takes about a minute.',
  };

  static String verifiedButton(FaceGateReason r) => switch (r) {
    FaceGateReason.createPlan => 'Continue to create a plan',
    FaceGateReason.createEvent => 'Continue to create an event',
    FaceGateReason.createRide => 'Continue to offer a ride',
    FaceGateReason.join => 'Continue',
  };
}

enum FaceGateReason {
  createPlan,
  createEvent,
  createRide,
  join;

  static FaceGateReason create(OutingKind k) => switch (k) {
    OutingKind.plan => createPlan,
    OutingKind.event => createEvent,
    OutingKind.ride => createRide,
  };

  OutingKind? get createKind => switch (this) {
    createPlan => OutingKind.plan,
    createEvent => OutingKind.event,
    createRide => OutingKind.ride,
    join => null,
  };
}

enum FaceGateState {
  needsPhotos('NeedsPhotos'),
  notVerified('NotVerified'),
  underReview('UnderReview'),
  rejected('Rejected');

  const FaceGateState(this.wire);

  final String wire;

  /// An unknown or missing value is the plain "verify first" sheet: the app never shows a reason.
  static FaceGateState parse(Object? raw) =>
      values.firstWhere((s) => s.wire == raw, orElse: () => notVerified);
}
