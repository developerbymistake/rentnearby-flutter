import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../../design/design.dart';
import '../../utils/app_date_format.dart';
import '../../widgets/verified_tick.dart';
import '../buddy/shared/buddy_result.dart';
import '../social/a/profile/profile_look.dart';
import '../social/shared/social_me_controller.dart';
import '../social/shared/social_models.dart';
import 'face_api.dart';
import 'face_models.dart';
import 'face_strings.dart';

enum FaceCardState { notVerified, review, verified, triesUsed }

class FaceCardController extends GetxController {
  FaceCardController({FaceApi? api}) : api = api ?? const HttpFaceApi();

  static FaceCardController get to => Get.isRegistered<FaceCardController>()
      ? Get.find<FaceCardController>()
      : Get.put(FaceCardController(), permanent: true);

  final FaceApi api;
  final Rxn<FaceStatusInfo> info = Rxn<FaceStatusInfo>();
  String? _loadedFor;
  bool _loading = false;
  int _epoch = 0;

  /// The tries of a Rejected user are only "used" until the server's next-try time.
  static bool triesUsedAt(FaceStatusInfo? info, DateTime now) {
    if (info == null || info.triesLeft >= 1) return false;
    final next = info.nextTryAt;
    return next == null || next.isAfter(now);
  }

  static DateTime get _now =>
      SocialMeController.maybe?.serverNow() ?? DateTime.now().toUtc();

  /// Only Verified (date) and Rejected (tries) need more than the status the profile already has.
  Future<void> ensure(String status) async {
    if (status != FaceStatusKeys.verified && status != FaceStatusKeys.rejected)
      return;
    final held = info.value;
    final fresh =
        _loadedFor == status &&
        held != null &&
        !(status == FaceStatusKeys.rejected &&
            held.triesLeft < 1 &&
            !triesUsedAt(held, _now));
    if (_loading || fresh) return;
    _loading = true;
    final epoch = _epoch;
    final r = await api.status();
    if (epoch != _epoch) return;
    _loading = false;
    if (r case BuddyOk<FaceStatusInfo>(:final value)) {
      info.value = value;
      _loadedFor = status;
    }
  }

  void forget() {
    _epoch++;
    _loading = false;
    _loadedFor = null;
    info.value = null;
  }

  static void forgetSession() {
    if (Get.isRegistered<FaceCardController>())
      Get.find<FaceCardController>().forget();
  }
}

class FaceProfileCard extends StatefulWidget {
  const FaceProfileCard({super.key});

  static const Key cardKey = ValueKey('face_profile_card');

  static FaceCardState stateOf(
    String status,
    FaceStatusInfo? info,
    DateTime now,
  ) => switch (status) {
    FaceStatusKeys.verified => FaceCardState.verified,
    FaceStatusKeys.checking || FaceStatusKeys.review => FaceCardState.review,
    FaceStatusKeys.rejected when FaceCardController.triesUsedAt(info, now) =>
      FaceCardState.triesUsed,
    _ => FaceCardState.notVerified,
  };

  @override
  State<FaceProfileCard> createState() => _FaceProfileCardState();
}

class _FaceProfileCardState extends State<FaceProfileCard> {
  Worker? _worker;

  @override
  void initState() {
    super.initState();
    final me = SocialMeController.maybe;
    if (me == null) return;
    _worker = ever<SocialMe?>(me.me, (m) {
      if (m != null) unawaited(FaceCardController.to.ensure(m.faceStatus));
    });
    unawaited(FaceCardController.to.ensure(me.faceStatus));
  }

  @override
  void dispose() {
    _worker?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    await Get.toNamed<void>(AppRoutes.faceVerify);
    FaceCardController.to.forget();
    final me = SocialMeController.maybe;
    if (me != null) await FaceCardController.to.ensure(me.faceStatus);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final status = SocialMeController.maybe?.faceStatus ?? FaceStatusKeys.none;
    final info = FaceCardController.to.info.value;
    final state = FaceProfileCard.stateOf(
      status,
      info,
      FaceCardController._now,
    );
    return FaceProfileCardView(
      key: FaceProfileCard.cardKey,
      state: state,
      verifiedAt: info?.verifiedAt,
      nextTryAt: info?.nextTryAt,
      onTap: state == FaceCardState.notVerified ? _open : null,
    );
  });
}

class FaceProfileCardView extends StatelessWidget {
  const FaceProfileCardView({
    super.key,
    required this.state,
    this.verifiedAt,
    this.nextTryAt,
    this.onTap,
  });

  final FaceCardState state;
  final DateTime? verifiedAt;
  final DateTime? nextTryAt;
  final VoidCallback? onTap;

  static const Key chevronKey = ValueKey('face_card_chevron');
  static const Key tickKey = ValueKey('face_card_tick');

  static const LinearGradient _reviewTile = LinearGradient(
    colors: [ProfileLook.reviewFrom, ProfileLook.reviewTo],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient _verifiedTile = LinearGradient(
    colors: [ProfileLook.addFill, ProfileLook.verifiedTo],
  );
  static const LinearGradient _triesTile = LinearGradient(
    colors: [ProfileLook.triesFrom, ProfileLook.triesTo],
  );

  @override
  Widget build(BuildContext context) {
    final (title, line, tile, art) = switch (state) {
      FaceCardState.notVerified => (
        FaceStrings.cardNotVerifiedTitle,
        FaceStrings.cardNotVerifiedLine,
        ProfileLook.nudgeTile,
        ListingArt.shield,
      ),
      FaceCardState.review => (
        FaceStrings.cardReviewTitle,
        FaceStrings.cardReviewLine,
        _reviewTile,
        ListingArt.alarmClock,
      ),
      FaceCardState.verified => (
        FaceStrings.cardVerifiedTitle,
        verifiedAt == null
            ? FaceStrings.cardVerifiedLine
            : FaceStrings.cardVerifiedOn(AppDateFormat.date(verifiedAt!)),
        _verifiedTile,
        ListingArt.shield,
      ),
      FaceCardState.triesUsed => (
        FaceStrings.cardTriesTitle,
        nextTryAt == null
            ? FaceStrings.cardTriesLine
            : FaceStrings.cardTriesAfter(AppDateFormat.dateTime(nextTryAt!)),
        _triesTile,
        ListingArt.locked,
      ),
    };
    final card = Container(
      margin: DS.gapInsets(l: 20, t: 12, r: 20),
      padding: DS.sym(h: 14, v: 12),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.circular(ProfileLook.cardRadius),
        boxShadow: ProfileLook.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: DS.s(52),
            height: DS.s(52),
            decoration: BoxDecoration(
              gradient: tile,
              borderRadius: DS.circular(16),
            ),
            alignment: Alignment.center,
            child: ExcludeSemantics(
              child: Art3D(
                asset: art,
                size: 36,
                shadowBlur: 4,
                shadowOffset: const Offset(2, 4),
              ),
            ),
          ),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Ink3D.text(
                    14,
                    FontWeight.w700,
                    Ink3D.title,
                    letterSpacing: 0,
                  ),
                ),
                Gap.v(2),
                Text(
                  line,
                  maxLines: 2,
                  style: Ink3D.text(
                    12,
                    FontWeight.w400,
                    Ink3D.sub,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
          if (state == FaceCardState.verified)
            const VerifiedTick(
              iconKey: tickKey,
              size: 26,
              color: DesignColors.brandRoyal,
            ),
          if (state == FaceCardState.notVerified)
            Icon(
              Icons.chevron_right_rounded,
              key: chevronKey,
              size: DS.s(26),
              color: Ink3D.sub,
            ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}
