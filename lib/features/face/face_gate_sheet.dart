import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../../design/design.dart';
import '../plan_limits/item_limit_sheet.dart';
import 'face_gate_strings.dart';

abstract final class FaceGateActions {
  static Future<void> Function() openVerify = () async =>
      await Get.toNamed<void>(AppRoutes.faceVerify);

  static Future<void> Function() openPhotos = () async =>
      await Get.toNamed<void>(AppRoutes.yourPhotos);

  static void debugReset() {
    openVerify = () async => await Get.toNamed<void>(AppRoutes.faceVerify);
    openPhotos = () async => await Get.toNamed<void>(AppRoutes.yourPhotos);
  }
}

abstract final class FaceGateSheet {
  static Future<bool> show(
    BuildContext context, {
    required FaceGateReason reason,
    required FaceGateState state,
  }) async {
    final go = await Sheet3D.show<bool>(
      context,
      builder: (sheet) => _body(sheet, reason, state),
    );
    if (go != true) return false;
    if (state == FaceGateState.needsPhotos) {
      await FaceGateActions.openPhotos();
    } else {
      await FaceGateActions.openVerify();
    }
    return true;
  }

  /// Offered after a verified traveller's photos changed and the server took the tick off.
  static Future<bool> showReverify(BuildContext context) async {
    final go = await Sheet3D.show<bool>(
      context,
      builder: (sheet) => PlanSheet(
        art: ListingArt.shield,
        title: FaceGateStrings.reverifyTitle,
        body: FaceGateStrings.reverifyBody,
        primaryLabel: FaceGateStrings.verifyNow,
        onPrimary: () => Navigator.pop(sheet, true),
        secondaryLabel: FaceGateStrings.notNow,
        onSecondary: () => Navigator.pop(sheet, false),
      ),
    );
    if (go != true) return false;
    await FaceGateActions.openVerify();
    return true;
  }

  static Widget _body(
    BuildContext sheet,
    FaceGateReason reason,
    FaceGateState state,
  ) {
    switch (state) {
      case FaceGateState.underReview:
        return PlanSheet(
          art: ListingArt.alarmClock,
          title: FaceGateStrings.reviewTitle,
          body: FaceGateStrings.reviewBody,
          extra: Padding(
            padding: DS.insets(t: 6),
            child: Text(
              FaceGateStrings.reviewTime,
              textAlign: TextAlign.center,
              style: Ink3D.text(
                14,
                FontWeight.w400,
                Ink3D.copy,
                height: 1.5,
                letterSpacing: 0,
              ),
            ),
          ),
          primaryLabel: FaceGateStrings.ok,
          onPrimary: () => Navigator.pop(sheet, false),
        );
      case FaceGateState.needsPhotos:
        return PlanSheet(
          art: ListingArt.camera,
          title: FaceGateStrings.photosTitle,
          body: FaceGateStrings.photosBody,
          primaryLabel: FaceGateStrings.addPhotos,
          onPrimary: () => Navigator.pop(sheet, true),
          secondaryLabel: FaceGateStrings.notNow,
          onSecondary: () => Navigator.pop(sheet, false),
        );
      case FaceGateState.notVerified:
      case FaceGateState.rejected:
        return PlanSheet(
          art: ListingArt.shield,
          title: FaceGateStrings.verifyTitle,
          body: FaceGateStrings.verifyBody(reason),
          primaryLabel: FaceGateStrings.verifyNow,
          onPrimary: () => Navigator.pop(sheet, true),
          secondaryLabel: FaceGateStrings.notNow,
          onSecondary: () => Navigator.pop(sheet, false),
        );
    }
  }
}
