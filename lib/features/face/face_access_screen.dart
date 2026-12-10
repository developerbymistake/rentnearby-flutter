import 'package:flutter/material.dart';

import '../../design/design.dart';
import 'face_screen_kit.dart';
import 'face_strings.dart';

enum FaceAccessKind { location, gps, camera, noFix }

/// Location needed, GPS off, camera blocked: one screen, three texts; the second option is a white pill.
class FaceAccessScreen extends StatelessWidget {
  const FaceAccessScreen({
    super.key,
    required this.kind,
    required this.onPrimary,
    required this.onSecondary,
    required this.onBack,
    this.blocked = false,
  });

  final FaceAccessKind kind;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;
  final VoidCallback onBack;

  /// Camera or location was refused for good: the button says Open Settings (the camera button otherwise asks again).
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final (art, title, sub, big, primary, second) = switch (kind) {
      FaceAccessKind.location => (
        ListingArt.pushpin,
        FaceStrings.locationTitle,
        blocked ? FaceStrings.locationSubSettings : FaceStrings.locationSub,
        ListingArt.worldMap,
        blocked ? FaceStrings.openSettings : FaceStrings.allowLocation,
        FaceStrings.notNow,
      ),
      FaceAccessKind.gps => (
        ListingArt.pushpin,
        FaceStrings.gpsTitle,
        FaceStrings.gpsSub,
        ListingArt.compass,
        FaceStrings.enableLocation,
        FaceStrings.checkAgain,
      ),
      FaceAccessKind.camera => (
        ListingArt.camera,
        FaceStrings.cameraTitle,
        blocked ? FaceStrings.cameraSubSettings : FaceStrings.cameraSub,
        ListingArt.locked,
        blocked ? FaceStrings.openSettings : FaceStrings.allowCamera,
        FaceStrings.notNow,
      ),
      FaceAccessKind.noFix => (
        ListingArt.pushpin,
        FaceStrings.noFixTitle,
        FaceStrings.noFixSub,
        ListingArt.compass,
        FaceStrings.tryAgain,
        FaceStrings.cancel,
      ),
    };
    return FaceHero(
      art: art,
      title: title,
      sub: sub,
      onBack: onBack,
      body: FaceBigArt(art: FaceBigArt.art3d(big)),
      footer: OnbBottom(
        label: primary,
        onTap: onPrimary,
        link: FaceSecondButton(label: second, onTap: onSecondary),
      ),
    );
  }
}
