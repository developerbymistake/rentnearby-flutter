import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../config/app_tabs.dart';
import '../../../../config/profile_photo_strings.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/profile_photo_controller.dart';
import '../../../../controllers/tab_config_controller.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/ext_buddy.dart';
import '../../../../screens/profile/profile_rows.dart';
import '../../../../screens/profile_screen.dart';
import '../../../../utils/app_date_format.dart';
import '../../../../widgets/profile_avatar.dart';
import '../../../../widgets/profile_photo_circle.dart';
import '../../../../widgets/tab_header.dart';
import '../../../buddy/buddy_strings.dart';
import '../../../buddy/username_actions.dart';
import '../../../buddy/widgets/username_qr_sheet.dart';
import '../../../friends/controllers/friend_quota_controller.dart';
import '../../../friends/models/friend_models.dart';
import '../../../outings/models/outing_models.dart' show OutingKind;
import '../../../outings/outing_look.dart';
import '../../../outings/outing_nav.dart';
import '../../../plan_limits/item_limit_models.dart';
import '../../../plan_limits/locked_items_banner.dart';
import '../../../plan_limits/plan_state_strip.dart';
import '../../../profile_views/profile_views_pill.dart';
import '../../shared/social_formats.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../../shared/social_strings.dart';
import '../../shared/travel_levels.dart';
import '../social_strings_a.dart';
import '../widgets/social_section_card.dart';
import 'profile_completion.dart';
import 'profile_look.dart';
import 'profile_sections.dart';
import 'profile_strings.dart';

/// The Seeker's own profile, Option A (owners keep [ProfileScreen]).
class SeekerProfileScreen extends StatelessWidget {
  const SeekerProfileScreen({super.key});

  static const Key settingsKey = TabHeaderIcons.settingsKey;
  static const Key editKey = ProfileProgressCard.editKey;
  static const Key coverKey = ValueKey('seeker_profile_cover');
  static const Key myQrKey = ValueKey('seeker_profile_my_qr');
  static const Key copyKey = ValueKey('seeker_profile_copy_username');
  static const Key usernameKey = ValueKey('seeker_profile_username');
  static const Key moreKey = ValueKey('seeker_profile_more');
  static const Key myTripsKey = ValueKey('seeker_profile_my_trips');
  static const Key myEventsKey = ValueKey('seeker_profile_my_events');
  static const Key myRidesKey = ValueKey('seeker_profile_my_rides');
  static const Key levelsKey = ValueKey('seeker_profile_travel_levels');
  static const Key plusKey = ProfilePlusBanner.bannerKey;

  /// Trips stat and My Trips tile: plans I created plus the ones I joined.
  static int tripsCount(SeekerItemLimits limits, MeCounts counts) => (limits.isUnknown ? 0 : limits.plans.used) + counts.joinedPlans;

  /// Events stat and My Events tile: events I created plus the ones I joined.
  static int eventsCount(SeekerItemLimits limits, MeCounts counts) => (limits.isUnknown ? 0 : limits.events.used) + counts.joinedEvents;

  /// Rides stat and My Rides tile: rides I created plus the ones I joined.
  static int ridesCount(SeekerItemLimits limits, MeCounts counts) => (limits.isUnknown ? 0 : limits.rides.used) + counts.joinedRides;

  /// Age from birth month and year (the profile has no day).
  static int? ageOf(int birthMonth, int birthYear, [DateTime? now]) {
    if (birthYear <= 0) return null;
    final t = now ?? DateTime.now();
    var age = t.year - birthYear;
    if (birthMonth > 0 && t.month < birthMonth) age--;
    return age < 0 ? null : age;
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    return Obx(() {
      if (!auth.canUseTravellerFeatures || SocialMeController.maybe == null) return const ProfileScreen();
      final title = Get.isRegistered<TabConfigController>()
          ? Get.find<TabConfigController>().displayNameForIndex(AppTabs.profile, SocialStringsA.profileTitle)
          : SocialStringsA.profileTitle;
      return Scaffold(
        backgroundColor: ListingPalette.indigo.page,
        resizeToAvoidBottomInset: false,
        body: TabEntrance(tab: AppTabs.profile, child: _ProfileBody(title: title)),
      );
    });
  }
}

class _ProfileBody extends StatefulWidget {
  const _ProfileBody({required this.title});

  /// Header title of the loading, error and no-profile states (the ready state has the photo cover instead).
  final String title;

  @override
  State<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<_ProfileBody> {
  bool _pastCover = false;
  Worker? _tabWorker;

  @override
  void initState() {
    super.initState();
    FriendQuotaController.to.load();
    // Built on the first visit only, so this call is that visit and the worker covers the later ones.
    SocialMeController.maybe?.refreshOnShow();
    if (Get.isRegistered<AuthController>()) {
      _tabWorker = ever<int>(Get.find<AuthController>().tabIndex, (i) {
        if (i == AppTabs.profile) SocialMeController.maybe?.refreshOnShow();
      });
    }
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([SocialMeController.to.refreshQuiet(), FriendQuotaController.to.load()]);

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final past = n.metrics.pixels > ProfileHeroCard.height() - MediaQuery.paddingOf(context).top - DS.s(ProfileLook.statsOverlap);
    if (past != _pastCover) setState(() => _pastCover = past);
    return false;
  }

  Widget _framed(Widget child) => TabHeaderFrame(
        title: widget.title,
        subtitle: null,
        color: ListingPalette.indigo.page,
        onSettings: SocialNav.openSettings,
        settingsOnly: true,
        eyePill: const ProfileViewsPill(),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final c = SocialMeController.to;
    return Obx(() {
      final me = c.me.value;
      final profile = me?.profile;
      if (me == null && c.loading.value) return _framed(const _ProfileSkeleton());
      if (me == null) {
        return _framed(StateCard.error(title: SocialStringsA.profileLoadFailed, actionLabel: SocialStrings.retry, onAction: c.load));
      }
      if (profile == null) {
        return _framed(StateCard(title: SocialStringsA.obTitle, asset: ListingArt.memo, actionLabel: SocialStringsA.next, onAction: () => Get.toNamed(AppRoutes.onboarding)));
      }
      final top = MediaQuery.paddingOf(context).top;
      return KitStatusBar(
        lightIcons: !_pastCover,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: RefreshIndicator(
                edgeOffset: top,
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  padding: EdgeInsets.only(bottom: BarMetrics.bodyBottomOf(context)),
                  child: _ProfileContent(profile: profile, me: me),
                ),
              ),
            ),
            if (_pastCover) Positioned(left: 0, right: 0, top: 0, height: top, child: ColoredBox(color: ListingPalette.indigo.page)),
          ],
        ),
      );
    });
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.profile, required this.me});

  final MyProfile profile;
  final SocialMe me;

  static Widget _chevron() => Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled);

  Widget _usernameRow(BuildContext context) {
    final username = profile.username ?? '';
    final has = username.isNotEmpty;
    return Container(
      margin: DS.gapInsets(l: 20, t: 12, r: 20),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ProfileLook.cardRadius), boxShadow: ProfileLook.cardShadow),
      child: IconRow3D(
        key: SeekerProfileScreen.usernameKey,
        art: ListingArt.key,
        tile: 40,
        title: has ? username : BuddyStrings.usernameLoading,
        subtitle: BuddyStrings.myUsername,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BuddyRoundButton(
              key: SeekerProfileScreen.myQrKey,
              icon: Icons.qr_code_2_rounded,
              label: BuddyStrings.showQr,
              onTap: has ? () => UsernameQrSheet.show(context, username: username, name: profile.name) : null,
            ),
            Gap.h(6),
            BuddyRoundButton(
              key: SeekerProfileScreen.copyKey,
              icon: Icons.copy_rounded,
              label: BuddyStrings.copyUsername,
              onTap: has ? () => UsernameActions.copy(username) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _doors() {
    final limits = me.itemLimits;
    final counts = me.counts;
    final known = !limits.isUnknown;
    return Padding(
      padding: DS.gapInsets(l: 20, t: 14, r: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ProfileDoorTile(
              key: SeekerProfileScreen.myTripsKey,
              art: ListingArt.luggage,
              title: ProfileStrings.myTrips,
              line: known ? ProfileStrings.plans(SeekerProfileScreen.tripsCount(limits, counts)) : null,
              gradient: ProfileLook.tripsTile,
              onTap: () => OutingNav.openMyOutings(kind: OutingKind.plan),
            ),
          ),
          Gap.h(11),
          Expanded(
            child: ProfileDoorTile(
              key: SeekerProfileScreen.myEventsKey,
              art: ListingArt.ferrisWheel,
              title: ProfileStrings.myEvents,
              line: known ? ProfileStrings.events(SeekerProfileScreen.eventsCount(limits, counts)) : null,
              gradient: ProfileLook.eventsTile,
              onTap: () => OutingNav.openMyOutings(kind: OutingKind.event),
            ),
          ),
          Gap.h(11),
          Expanded(
            child: ProfileDoorTile(
              key: SeekerProfileScreen.myRidesKey,
              art: OutingLook.art(OutingKind.ride),
              title: ProfileStrings.myRides,
              line: known ? ProfileStrings.rides(SeekerProfileScreen.ridesCount(limits, counts)) : null,
              gradient: ProfileLook.ridesTile,
              onTap: () => OutingNav.openMyOutings(kind: OutingKind.ride),
            ),
          ),
        ],
      ),
    );
  }

  Widget _more() {
    final auth = Get.find<AuthController>();
    final level = TravelLevels.at(profile.level);
    return Obx(() {
      final shell = auth.shellKind.value;
      return LabeledRowsSection(key: SeekerProfileScreen.moreKey, label: ProfileStrings.more, children: [
        IconRow3D(
          key: SeekerProfileScreen.levelsKey,
          art: level.asset,
          tile: 40,
          title: ProfileStrings.travelLevels,
          subtitle: ProfileStrings.level(level.index),
          trailing: _chevron(),
          onTap: SocialNav.openTravelLevels,
        ),
        if (auth.jobsBrowseEnabled && ProfileRows.showsJobsFeed(shell))
          IconRow3D(art: ListingArt.briefcase, tile: 40, title: SocialStringsA.jobs, divider: true, trailing: _chevron(), onTap: () => Get.toNamed(AppRoutes.jobs)),
      ]);
    });
  }

  /// The cover with the stats card over its lower edge, then the completion card.
  Widget _head() {
    final auth = Get.find<AuthController>();
    final cover = ProfileHeroCard.height();
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: cover,
          child: ProfileHeroCard(
            name: profile.name,
            age: SeekerProfileScreen.ageOf(profile.birthMonth, profile.birthYear),
            level: profile.level,
            crown: me.plus.isPlus && me.plus.showBadge,
            photo: _CoverPhoto(key: SeekerProfileScreen.coverKey, initial: profile.initial),
            actions: const TabHeaderIcons(onSettings: SocialNav.openSettings, settingsOnly: true, onDark: true, eyePill: ProfileViewsPill(onDark: true)),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: cover - DS.s(ProfileLook.statsOverlap)),
            ProfileTiles(
              trips: SeekerProfileScreen.tripsCount(me.itemLimits, me.counts),
              events: SeekerProfileScreen.eventsCount(me.itemLimits, me.counts),
              rides: SeekerProfileScreen.ridesCount(me.itemLimits, me.counts),
              friends: me.counts.friends,
              onTrips: () => OutingNav.openMyOutings(kind: OutingKind.plan),
              onEvents: () => OutingNav.openMyOutings(kind: OutingKind.event),
              onRides: () => OutingNav.openMyOutings(kind: OutingKind.ride),
              onFriends: () => OutingNav.openFriends(),
            ),
            Obx(() {
              final hasPhoto = auth.user.value?.profilePhotoUrl != null;
              return ProfileProgressCard(
                percent: ProfileCompletion.percent(ProfileCompletion.filled(
                  hasPhoto: hasPhoto,
                  about: profile.about,
                  interests: profile.interests.length,
                  skills: profile.skills.length,
                  homeCity: profile.homeCity,
                )),
                onEdit: SocialNav.openEditProfile,
              );
            }),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(),
        PlanStateStrip(margin: DS.gapInsets(l: 20, t: 12, r: 20)),
        LockedItemsBanner(margin: DS.gapInsets(l: 20, t: 12, r: 20)),
        const _RequestLimitSlot(),
        _usernameRow(context),
        _doors(),
        const ProfilePlusBanner(),
        _more(),
        Gap.v(14),
      ],
    );
  }
}

/// P1b: shows while the daily friend requests are used up and hides itself at `availableAt` (server clock).
class _RequestLimitSlot extends StatefulWidget {
  const _RequestLimitSlot();

  @override
  State<_RequestLimitSlot> createState() => _RequestLimitSlotState();
}

class _RequestLimitSlotState extends State<_RequestLimitSlot> {
  Timer? _timer;
  Worker? _worker;

  @override
  void initState() {
    super.initState();
    final q = FriendQuotaController.to;
    _worker = ever<FriendQuota?>(q.quota, (_) => _arm());
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    final q = FriendQuotaController.to;
    final left = q.leftUntil(q.quota.value?.availableAt);
    if (left == null) return;
    _timer = Timer(left + const Duration(seconds: 1), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _worker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final q = FriendQuotaController.to;
      final at = q.quota.value?.availableAt;
      if (at == null || !q.dailyBlocked) return const SizedBox.shrink();
      return RequestLimitBanner(when: '${SocialFormats.dayMonth(at)}, ${AppDateFormat.time(at)}');
    });
  }
}

/// The own photo across the cover (a local file wins over the url); no photo = blue gradient with the initial. A tap opens
/// Edit profile, or sends the picture again after a failed upload.
class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({super.key, required this.initial});

  final String initial;

  static const Key retryKey = ValueKey('seeker_profile_photo_retry');

  Widget _fallback() => DecoratedBox(
        decoration: const BoxDecoration(gradient: ProfileLook.coverGradient),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: ProfileLook.coverGlow),
          child: Center(
            child: ExcludeSemantics(
              child: SizedBox(
                height: DS.s(120, scaled: false),
                child: FittedBox(
                  child: Text(initial,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: Ink3D.text(52, FontWeight.w700, DesignColors.onPrimary.withValues(alpha: Alpha.v92), letterSpacing: 0)),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final photo = ProfilePhotoController.ensure();
    return LayoutBuilder(builder: (context, box) {
      final decode = ProfileAvatar.decodeWidth(box.maxWidth, MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0);
      Widget file(String path) => Image.file(File(path), fit: BoxFit.cover, cacheWidth: decode, gaplessPlayback: true, errorBuilder: (_, _, _) => _fallback());
      return Obx(() {
        final busy = photo.busy.value;
        final failed = photo.failed.value && photo.localPath.value != null;
        final local = busy ? photo.localPath.value : null;
        final src = ProfileAvatar.usable(auth.user.value?.profilePhotoUrl);
        final hold = photo.placeholderPath;
        final Widget image;
        if (local != null) {
          image = file(local);
        } else if (src != null) {
          image = CachedNetworkImage(
            imageUrl: src,
            fit: BoxFit.cover,
            memCacheWidth: decode,
            fadeInDuration: ProfileAvatar.fadeIn,
            placeholder: (_, _) => hold != null ? file(hold) : _fallback(),
            errorWidget: (_, _, _) => _fallback(),
          );
        } else {
          image = _fallback();
        }
        return Semantics(
          button: true,
          label: failed ? ProfilePhotoStrings.tryAgain : ProfilePhotoStrings.semProfilePhoto,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: failed ? photo.retryChange : SocialNav.openEditProfile,
            child: Stack(
              fit: StackFit.expand,
              children: [
                image,
                if (local != null || src != null) const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
                if (busy) ...[
                  const ColoredBox(color: DesignColors.scrim),
                  const Center(child: CircularProgressIndicator(color: DesignColors.onPrimary, strokeCap: StrokeCap.round)),
                ],
                if (failed) Center(child: ProfileRoundButton(key: retryKey, icon: Icons.refresh_rounded, color: ListingTone.coral.g2)),
              ],
            ),
          ),
        );
      });
    });
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: DS.gapInsets(l: 20, t: 12, r: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SkeletonBox(height: DS.s(220), borderRadius: DS.circular(28)),
            Gap.v(14),
            Row(children: [for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.h(10), Expanded(child: SectionTile.skeleton(lines: 3))]]),
            Gap.v(14),
            SkeletonBox(height: DS.s(96), borderRadius: DS.circular(28)),
          ],
        ),
      );
}
