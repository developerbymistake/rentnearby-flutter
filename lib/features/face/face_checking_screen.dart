import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../social/a/profile/profile_look.dart';
import 'face_screen_kit.dart';
import 'face_strings.dart';

/// Checking (a progress bar and a picture card) and No internet (a connection problem, not a failed check).
class FaceCheckingScreen extends StatelessWidget {
  const FaceCheckingScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  static const Key barKey = ValueKey('face_checking_bar');

  @override
  Widget build(BuildContext context) => FaceHero(
    art: ListingArt.search,
    title: FaceStrings.checkingTitle,
    sub: FaceStrings.checkingSub,
    body: FaceBigArt(
      art: FaceBigArt.art3d(ListingArt.framedPicture),
      above: ClipRRect(
        borderRadius: DS.circular(4),
        child: LinearProgressIndicator(
          key: barKey,
          minHeight: DS.s(8),
          color: OnbLook.royal,
          backgroundColor: ProfileLook.progressTrack,
        ),
      ),
    ),
    footer: const OnbBottom(
      label: FaceStrings.cancel,
      onTap: null,
      enabled: false,
    ),
  );
}

class FaceOfflineScreen extends StatelessWidget {
  const FaceOfflineScreen({
    super.key,
    required this.onRetry,
    required this.onCancel,
  });

  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => FaceHero(
    art: ListingArt.antenna,
    title: FaceStrings.offlineTitle,
    sub: FaceStrings.offlineSub,
    body: FaceBigArt(art: FaceBigArt.art3d(ListingArt.mobilePhone)),
    footer: OnbBottom(
      label: FaceStrings.tryAgain,
      onTap: onRetry,
      link: FaceSecondButton(label: FaceStrings.cancel, onTap: onCancel),
    ),
  );
}
