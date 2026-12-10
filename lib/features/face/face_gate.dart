import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../outings/data/outing_errors.dart';
import '../social/shared/social_me_controller.dart';
import '../social/shared/social_models.dart';
import 'face_back_screen.dart';
import 'face_gate_sheet.dart';
import 'face_gate_strings.dart';

/// The client side of the create and join gate. The server decides (403 `FaceVerifyRequired`, only while FACE_GATE is on); the
/// app stops early only when it KNOWS the gate is on, so the kill switch is never overruled by a stale status.
abstract final class FaceGate {
  static const int minPhotos = 2;

  static bool _learnedOn = false;

  static bool get gateOn =>
      SocialMeController.maybe?.me.value?.faceGate ?? _learnedOn;

  static void learnedOn() => _learnedOn = true;

  static void learnedOff() => _learnedOn = false;

  static bool _showing = false;

  static void forgetSession() {
    _learnedOn = false;
    FaceGatePending.reason = null;
  }

  @visibleForTesting
  static void debugReset() {
    forgetSession();
    _showing = false;
  }

  static FaceGateState? stateOf(SocialMe? me) {
    if (me == null || me.faceVerified) return null;
    final photos = me.photoCount;
    return switch (me.faceStatus) {
      'Checking' || 'Review' => FaceGateState.underReview,
      _ when photos != null && photos < minPhotos => FaceGateState.needsPhotos,
      'Rejected' => FaceGateState.rejected,
      _ => FaceGateState.notVerified,
    };
  }

  static Future<bool> ensure(
    FaceGateReason reason, [
    BuildContext? context,
  ]) async {
    final me = SocialMeController.maybe;
    if (me == null || !gateOn) return true;
    if (_showing) return false;
    _showing = true;
    try {
      if (!me.faceVerified) await me.refreshOnShow();
      final state = stateOf(me.me.value);
      if (state == null) return true;
      final ctx = context ?? Get.context;
      if (ctx == null || !ctx.mounted) return true;
      await _stop(ctx, reason, state);
      return false;
    } finally {
      _showing = false;
    }
  }

  static Future<void> _stop(
    BuildContext ctx,
    FaceGateReason reason,
    FaceGateState state,
  ) async {
    FaceGatePending.reason = reason;
    // Kept after Verify now / Add photos: the approval usually arrives later, and then brings the traveller back to this action.
    if (!await FaceGateSheet.show(ctx, reason: reason, state: state)) {
      FaceGatePending.reason = null;
    }
  }

  static Future<bool> handleRefusal(
    OutingFailure f,
    FaceGateReason reason, {
    BuildContext? context,
  }) async {
    if (f is! OutingFaceVerifyRequired) return false;
    learnedOn();
    final me = SocialMeController.maybe;
    unawaited(me?.invalidate());
    final ctx = context ?? Get.context;
    if (ctx == null || !ctx.mounted) return true;
    await _stop(ctx, reason, f.state);
    return true;
  }

  static void noteAccepted() {
    final me = SocialMeController.maybe;
    if (me != null && !me.faceVerified) learnedOff();
  }

  static Future<bool> offerReverify(
    BuildContext context, {
    required bool wasVerified,
  }) async {
    final me = SocialMeController.maybe;
    if (!wasVerified || me == null) return false;
    await me.refreshQuiet();
    if (me.faceVerified || !context.mounted) return false;
    return FaceGateSheet.showReverify(context);
  }
}

abstract final class FaceGatePending {
  static FaceGateReason? reason;

  static void statusChanged(String before, String now) {
    final r = reason;
    if (r == null || before == now || now != 'Verified') return;
    reason = null;
    Get.to<void>(() => FaceBackToActionScreen(reason: r));
  }
}
