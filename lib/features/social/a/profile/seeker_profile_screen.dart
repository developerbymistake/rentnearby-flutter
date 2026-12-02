import 'dart:async';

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
import '../../../../widgets/profile_photo_circle.dart';
import '../../../../widgets/tab_header.dart';
import '../../../buddy/buddy_strings.dart';
import '../../../buddy/username_actions.dart';
import '../../../buddy/widgets/username_qr_sheet.dart';
import '../../../friends/controllers/friend_quota_controller.dart';
import '../../../friends/models/friend_models.dart';
import '../../../outings/outing_nav.dart';
import '../../../outings/outing_route_names.dart';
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
import '../../shared/widgets/plus_widgets.dart';
import '../social_strings_a.dart';
import '../widgets/social_section_card.dart';
import 'profile_completion.dart';
import 'profile_look.dart';
import 'profile_sections.dart';
import 'profile_strings.dart';

/// P1 / P1b / P2 / P2+: the Seeker's own profile (owners keep [ProfileScreen]).
class SeekerProfileScreen extends StatelessWidget {
  const SeekerProfileScreen({super.key});

  static const Key settingsKey = TabHeaderIcons.settingsKey;
  static const Key editKey = ProfileHeroCard.editKey;
  static const Key myQrKey = ValueKey('seeker_profile_my_qr');
  static const Key copyKey = ValueKey('seeker_profile_copy_username');
  static const Key usernameKey = ValueKey('seeker_profile_username');
  static const Key activityKey = ValueKey('seeker_profile_activity');
  static const Key moreKey = ValueKey('seeker_profile_more');
  static const Key sentKey = ValueKey('seeker_profile_sent_requests');
  static const Key myTripsKey = ValueKey('seeker_profile_my_trips');
  static const Key levelsKey = ValueKey('seeker_profile_travel_levels');
  static const Key chatsKey = ValueKey('seeker_profile_chats');
  static const Key plusKey = ValueKey('plus_banner');

  /// Trips tile: open plans and events I created plus the ones I joined.
  static int tripsCount(SeekerItemLimits limits, MeCounts counts) =>
      (limits.isUnknown ? 0 : limits.plans.used + limits.events.used) + counts.joinedPlans + counts.joinedEvents;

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
        body: TabEntrance(
          tab: AppTabs.profile,
          child: TabHeaderFrame(
            title: title,
            subtitle: null,
            color: ListingPalette.indigo.page,
            onSettings: SocialNav.openSettings,
            settingsOnly: true,
            eyePill: const ProfileViewsPill(),
            child: const _ProfileBody(),
          ),
        ),
      );
    });
  }
}

class _ProfileBody extends StatefulWidget {
  const _ProfileBody();

  @override
  State<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<_ProfileBody> {
  @override
  void initState() {
    super.initState();
    FriendQuotaController.to.load();
  }

  Future<void> _refresh() => Future.wait([SocialMeController.to.refreshQuiet(), FriendQuotaController.to.load()]);

  @override
  Widget build(BuildContext context) {
    final c = SocialMeController.to;
    return Obx(() {
      final me = c.me.value;
      final profile = me?.profile;
      if (me == null && c.loading.value) return const _ProfileSkeleton();
      if (me == null) {
        return StateCard.error(title: SocialStringsA.profileLoadFailed, actionLabel: SocialStrings.retry, onAction: c.load);
      }
      if (profile == null) {
        return StateCard(title: SocialStringsA.obTitle, asset: ListingArt.memo, actionLabel: SocialStringsA.next, onAction: () => Get.toNamed(AppRoutes.onboarding));
      }
      return RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(bottom: BarMetrics.bodyBottomOf(context)),
          child: _ProfileContent(profile: profile, me: me),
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
    return LabeledRowsSection(children: [
      IconRow3D(
        key: SeekerProfileScreen.usernameKey,
        art: ListingArt.key,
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
    ]);
  }

  Widget _activity() {
    final auth = Get.find<AuthController>();
    final limits = me.itemLimits;
    final counts = me.counts;
    final tripsLine = limits.isUnknown ? null : ProfileStrings.tripsLine(limits.plans.used + counts.joinedPlans, limits.events.used + counts.joinedEvents);
    return Obx(() {
      final waiting = FriendQuotaController.to.quota.value?.waiting;
      final rows = <Widget>[
        IconRow3D(
          key: SeekerProfileScreen.myTripsKey,
          art: ListingArt.luggage,
          title: ProfileStrings.myTrips,
          subtitle: tripsLine,
          trailing: _chevron(),
          onTap: () => OutingNav.openMyOutings(),
        ),
        IconRow3D(
          key: SeekerProfileScreen.sentKey,
          art: ListingArt.airplane,
          title: ProfileStrings.sentRequests,
          subtitle: waiting == null ? null : ProfileStrings.waiting(waiting),
          divider: true,
          trailing: _chevron(),
          onTap: () => Get.toNamed(OutingRouteNames.friendRequests, arguments: {OutingRouteArgs.tab: FriendRequestBox.sent.wire}),
        ),
        if (auth.jobsBrowseEnabled && ProfileRows.showsJobsFeed(auth.shellKind.value))
          IconRow3D(art: ListingArt.briefcase, title: SocialStringsA.jobs, divider: true, onTap: () => Get.toNamed(AppRoutes.jobs)),
        if (auth.canOpenRoute(AppRoutes.myJourneys))
          IconRow3D(
            art: ListingArt.compass,
            title: ProfileStrings.myJourneys,
            subtitle: ProfileStrings.myJourneysLine,
            divider: true,
            trailing: _chevron(),
            onTap: () => Get.toNamed(AppRoutes.myJourneys),
          ),
        IconRow3D(art: ListingArt.warning, title: ProfileStrings.myReports, divider: true, trailing: _chevron(), onTap: () => Get.toNamed(AppRoutes.myFiledReports)),
      ];
      return LabeledRowsSection(key: SeekerProfileScreen.activityKey, label: ProfileStrings.activity, children: rows);
    });
  }

  Widget _more() {
    final level = TravelLevels.at(profile.level);
    return LabeledRowsSection(key: SeekerProfileScreen.moreKey, label: ProfileStrings.more, children: [
      IconRow3D(
        key: SeekerProfileScreen.levelsKey,
        art: level.asset,
        title: ProfileStrings.travelLevels,
        subtitle: ProfileStrings.level(level.index),
        trailing: _chevron(),
        onTap: SocialNav.openTravelLevels,
      ),
      IconRow3D(
        key: SeekerProfileScreen.chatsKey,
        art: ListingArt.speechBalloon,
        title: ProfileStrings.chats,
        subtitle: ProfileStrings.chatsLine,
        divider: true,
        trailing: _chevron(),
        onTap: SocialNav.openChats,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Obx(() {
          final hasPhoto = auth.user.value?.profilePhotoUrl != null;
          final percent = ProfileCompletion.percent(ProfileCompletion.filled(
            hasPhoto: hasPhoto,
            about: profile.about,
            interests: profile.interests.length,
            skills: profile.skills.length,
            places: profile.places.length,
            homeCity: profile.homeCity,
          ));
          return ProfileHeroCard(
            name: profile.name,
            age: SeekerProfileScreen.ageOf(profile.birthMonth, profile.birthYear),
            level: profile.level,
            percent: percent,
            crown: me.plus.isPlus && me.plus.showBadge,
            photo: _MyPhoto(initial: profile.initial),
            onEdit: SocialNav.openEditProfile,
          );
        }),
        ProfileTiles(
          trips: SeekerProfileScreen.tripsCount(me.itemLimits, me.counts),
          friends: me.counts.friends,
          requests: me.counts.friendRequests,
          onTrips: () => OutingNav.openMyOutings(),
          onFriends: () => OutingNav.openFriends(),
          onRequests: () => OutingNav.openFriendRequests(),
        ),
        const PlusBanner(),
        PlanStateStrip(margin: DS.gapInsets(l: 20, t: 12, r: 20)),
        LockedItemsBanner(margin: DS.gapInsets(l: 20, t: 12, r: 20)),
        const _RequestLimitSlot(),
        _usernameRow(context),
        _activity(),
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

class _MyPhoto extends StatelessWidget {
  const _MyPhoto({required this.initial});

  final String initial;

  static const Key retryKey = ValueKey('seeker_profile_photo_retry');

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final photo = ProfilePhotoController.ensure();
    final inner = DS.s(ProfileLook.ringP1 - 2 * (CompletionRing.stroke + CompletionRing.border));
    return Obx(() {
      final busy = photo.busy.value;
      final failed = photo.failed.value && photo.localPath.value != null;
      final circle = Stack(
        alignment: Alignment.center,
        children: [
          ProfilePhotoCircle(
            size: inner,
            url: auth.user.value?.profilePhotoUrl,
            localPath: busy ? photo.localPath.value : null,
            placeholderPath: photo.placeholderPath,
            busy: busy,
            failed: failed,
            ring: false,
            failColor: ListingTone.coral.g1,
            fallback: DecoratedBox(
              decoration: BoxDecoration(gradient: ProfileLook.tone.gradient),
              child: Center(child: Text(initial, maxLines: 1, style: Ink3D.text(52, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))),
            ),
          ),
          if (failed) Positioned(right: 0, bottom: 0, child: ProfileRoundButton(key: retryKey, icon: Icons.refresh_rounded, color: ListingTone.coral.g2)),
        ],
      );
      if (!failed) return circle;
      return Tap3D(onTap: photo.retryChange, label: ProfilePhotoStrings.tryAgain, exclude: true, child: circle);
    });
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 20, t: 12, r: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              SkeletonBox(width: DS.s(ProfileLook.ringP1), height: DS.s(ProfileLook.ringP1), borderRadius: DS.circular(ProfileLook.ringP1 / 2)),
              Gap.h(24),
              Expanded(child: SkeletonBox(height: DS.s(90), borderRadius: DS.circular(18))),
            ]),
            Gap.v(20),
            Row(children: [for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.h(10), Expanded(child: SectionTile.skeleton(lines: 3))]]),
            Gap.v(24),
            SkeletonBox(height: DS.s(96), borderRadius: DS.circular(28)),
          ],
        ),
      );
}
