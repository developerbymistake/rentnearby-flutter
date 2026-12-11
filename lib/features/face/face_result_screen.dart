import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../../utils/app_date_format.dart';
import '../../widgets/verified_tick.dart';
import 'face_models.dart';
import 'face_screen_kit.dart';
import 'face_strings.dart';

enum FaceResultKind {
  verified,
  review,
  failed,
  timedOut,
  triesUsed,
  busy,
  limited,
  unavailable,
  cameraProblem,
}

/// Every final or generic answer of the check. The failure screen is generic unless the server sends one of the five quality hints; server text never shows (N-52).
class FaceResultScreen extends StatelessWidget {
  const FaceResultScreen({
    super.key,
    required this.kind,
    required this.onPrimary,
    this.onSecondary,
    this.triesLeft = 0,
    this.nextTryAt,
    this.hint,
  });

  final FaceResultKind kind;
  final VoidCallback onPrimary;
  final VoidCallback? onSecondary;
  final int triesLeft;
  final DateTime? nextTryAt;
  final FaceHint? hint;

  static const _genericTips = [
    (ListingArt.bulb, FaceStrings.tipBright),
    (ListingArt.camera, FaceStrings.tipInside),
    (ListingArt.profileViews, FaceStrings.tipClear),
  ];

  static List<(String, String)> _tipsFor(FaceHint h) => switch (h) {
    FaceHint.faceNotClear => const [
      (ListingArt.camera, FaceStrings.tipInside),
      (ListingArt.profileViews, FaceStrings.tipClear),
    ],
    FaceHint.pictureNotClear => const [
      (ListingArt.bulb, FaceStrings.tipBright),
      (ListingArt.camera, FaceStrings.tipSteady),
    ],
    FaceHint.moreThanOneFace => const [
      (ListingArt.profileViews, FaceStrings.tipOnlyYou),
      (ListingArt.camera, FaceStrings.tipInside),
    ],
    FaceHint.photosNoMatch => const [
      (ListingArt.profileViews, FaceStrings.tipPhotosClear),
      (ListingArt.camera, FaceStrings.tipNoFilters),
    ],
    FaceHint.appNotConfirmed => const [
      (ListingArt.mobilePhone, FaceStrings.tipGetApp),
    ],
  };

  Widget _failed() {
    final h = hint;
    final tips = h == null ? _genericTips : _tipsFor(h);
    return FaceHero(
      art: h == FaceHint.appNotConfirmed
          ? ListingArt.shield
          : ListingArt.warning,
      title: h == null ? FaceStrings.failedTitle : FaceStrings.hintTitle(h),
      sub: h == null
          ? FaceStrings.failedSub(triesLeft)
          : FaceStrings.hintSub(h, triesLeft),
      body: Padding(
        padding: EdgeInsets.only(top: DS.s(18)),
        child: OnbGroupCard(
          children: [
            for (final t in tips)
              FaceTipRow(art: t.$1, title: t.$2, compact: true),
          ],
        ),
      ),
      footer: OnbBottom(
        label: FaceStrings.tryAgain,
        onTap: onPrimary,
        link: FaceSecondButton(
          label: FaceStrings.cancel,
          onTap: onSecondary ?? () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case FaceResultKind.verified:
        return FaceHero(
          art: ListingArt.shield,
          title: FaceStrings.verifiedTitle,
          sub: FaceStrings.verifiedSub,
          body: const FaceBigArt(
            art: VerifiedTick(size: 110, color: DesignColors.brandRoyal),
            line: FaceStrings.verifiedBadge,
          ),
          footer: OnbBottom(label: FaceStrings.continueLabel, onTap: onPrimary),
        );
      case FaceResultKind.review:
        return FaceHero(
          art: ListingArt.alarmClock,
          title: FaceStrings.reviewTitle,
          sub: FaceStrings.reviewSub,
          body: Padding(
            padding: EdgeInsets.only(top: DS.s(24)),
            child: const OnbGroupCard(
              children: [
                FaceTipRow(
                  art: ListingArt.calendar,
                  title: FaceStrings.reviewTime,
                  compact: true,
                ),
              ],
            ),
          ),
          footer: OnbBottom(label: FaceStrings.done, onTap: onPrimary),
        );
      case FaceResultKind.failed:
        return _failed();
      case FaceResultKind.timedOut:
        return FaceHero(
          art: ListingArt.alarmClock,
          title: FaceStrings.timedOutTitle,
          sub: FaceStrings.timedOutSub,
          body: Padding(
            padding: EdgeInsets.only(top: DS.s(18)),
            child: const OnbGroupCard(
              children: [
                FaceTipRow(
                  art: ListingArt.bulb,
                  title: FaceStrings.tipSlow,
                  compact: true,
                ),
                FaceTipRow(
                  art: ListingArt.camera,
                  title: FaceStrings.tipTick,
                  compact: true,
                ),
              ],
            ),
          ),
          footer: OnbBottom(
            label: FaceStrings.tryAgain,
            onTap: onPrimary,
            link: FaceSecondButton(
              label: FaceStrings.notNow,
              onTap: onSecondary ?? () {},
            ),
          ),
        );
      case FaceResultKind.triesUsed:
        return FaceHero(
          art: ListingArt.locked,
          title: FaceStrings.triesUsedTitle,
          sub: nextTryAt == null
              ? FaceStrings.triesUsedSub
              : FaceStrings.triesUsedAfter(AppDateFormat.dateTime(nextTryAt!)),
          body: FaceBigArt(art: FaceBigArt.art3d(ListingArt.calendar)),
          footer: OnbBottom(label: FaceStrings.ok, onTap: onPrimary),
        );
      case FaceResultKind.busy:
        return _retry(
          ListingArt.alarmClock,
          ListingArt.antenna,
          FaceStrings.busyTitle,
          FaceStrings.busySub,
        );
      case FaceResultKind.limited:
        return _retry(
          ListingArt.locked,
          ListingArt.calendar,
          FaceStrings.limitedTitle,
          FaceStrings.limitedSub,
        );
      case FaceResultKind.unavailable:
        return _retry(
          ListingArt.alarmClock,
          ListingArt.antenna,
          FaceStrings.unavailableTitle,
          FaceStrings.unavailableSub,
        );
      case FaceResultKind.cameraProblem:
        return _retry(
          ListingArt.camera,
          ListingArt.mobilePhone,
          FaceStrings.cameraProblemTitle,
          FaceStrings.cameraProblemSub,
        );
    }
  }

  Widget _retry(String art, String big, String title, String sub) => FaceHero(
    art: art,
    title: title,
    sub: sub,
    body: FaceBigArt(art: FaceBigArt.art3d(big)),
    footer: OnbBottom(
      label: FaceStrings.tryAgain,
      onTap: onPrimary,
      link: FaceSecondButton(
        label: FaceStrings.cancel,
        onTap: onSecondary ?? () {},
      ),
    ),
  );
}
