import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../social_strings_a.dart';
import 'discover/discover_view.dart';
import 'people_controller.dart';
import 'people_strings.dart';
import 'scan_to_follow.dart';

/// People = Discover only: header Search, Scan QR, Follow requests; Followers / Following / Close friends boxes; chips and cards.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key, this.scanToFollow = const ScanToFollow()});

  final ScanToFollow scanToFollow;

  static const Key searchKey = ValueKey('people_search');
  static const Key scanQrKey = ValueKey('people_scan_qr');
  static const Key requestsKey = ValueKey('people_follow_requests');
  static const Key requestsBadgeKey = ValueKey('people_follow_requests_badge');
  static const Key followersKey = ValueKey('people_box_followers');
  static const Key followingKey = ValueKey('people_box_following');
  static const Key closeFriendsKey = ValueKey('people_box_close_friends');

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  late final String _tag = 'people-${identityHashCode(this)}';
  late final PeopleController c = Get.put(PeopleController(), tag: _tag);

  @override
  void dispose() {
    Get.delete<PeopleController>(tag: _tag);
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.loadTab(c.selected.value, more: true);
    return false;
  }

  // Counts come from the shared /social/me snapshot; 0 until it loads.
  static Widget _me(Widget Function(SocialMe? me) build) {
    final me = SocialMeController.maybe;
    if (me == null) return build(null);
    return Obx(() => build(me.me.value));
  }

  static Future<void> _openThenRefresh(Future<dynamic>? Function() open) async {
    await open();
    SocialMeController.maybe?.refreshQuiet();
  }

  @override
  Widget build(BuildContext context) => BuddyPage(
        title: SocialStringsA.peopleTitle,
        subtitle: SocialStringsA.findTravellers,
        scroll: false,
        trailing: [
          _HeaderButton(
            buttonKey: PeopleScreen.searchKey,
            icon: Icons.search_rounded,
            label: SocialStringsA.findByUsername,
            onTap: () => widget.scanToFollow.findByUsername(context),
          ),
          _HeaderButton(
            buttonKey: PeopleScreen.scanQrKey,
            icon: Icons.qr_code_scanner_rounded,
            label: SocialStringsA.scanQr,
            onTap: () => widget.scanToFollow.start(context),
          ),
          _me((me) {
            final n = me?.followRequests ?? 0;
            return _HeaderButton(
              buttonKey: PeopleScreen.requestsKey,
              icon: Icons.person_add_alt_1_rounded,
              label: PeopleStrings.requestsLabel(n),
              badge: n,
              onTap: () => _openThenRefresh(SocialNav.openFollowRequests),
            );
          }),
        ],
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.pullRefresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _me(_boxes)),
                DiscoverSliver(c: c.discover),
                SliverToBoxAdapter(child: SizedBox(height: DS.s(24))),
              ],
            ),
          ),
        ),
      );

  Widget _boxes(SocialMe? me) {
    final p = me?.profile;
    return Padding(
      padding: DS.gapInsets(l: 18, t: 16, r: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _QuickBox(
              boxKey: PeopleScreen.followersKey,
              count: p?.followers ?? 0,
              label: SocialStringsA.followers,
              icon: Icons.group_rounded,
              iconColor: BuddyLook.indigoText,
              background: ListingPalette.indigo.tint,
              onTap: () => _openThenRefresh(() => SocialNav.openFollowList(tab: SocialNav.tabFollowers)),
            ),
          ),
          Gap.h(10),
          Expanded(
            child: _QuickBox(
              boxKey: PeopleScreen.followingKey,
              count: p?.following ?? 0,
              label: SocialStringsA.followingTab,
              icon: Icons.how_to_reg_rounded,
              iconColor: ListingPalette.teal.text,
              background: ListingPalette.teal.tint,
              onTap: () => _openThenRefresh(() => SocialNav.openFollowList(tab: SocialNav.tabFollowing)),
            ),
          ),
          Gap.h(10),
          Expanded(
            child: _QuickBox(
              boxKey: PeopleScreen.closeFriendsKey,
              count: p?.buddies ?? 0,
              label: PeopleStrings.closeFriends,
              icon: Icons.star_rounded,
              iconColor: DesignColors.onPrimary,
              gradient: ListingPalette.forest.gradient,
              onTap: () => _openThenRefresh(SocialNav.openCloseFriends),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({required this.buttonKey, required this.icon, required this.label, required this.onTap, this.badge = 0});

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Tap3D(
        tapKey: buttonKey,
        onTap: onTap,
        label: label,
        exclude: true,
        child: SizedBox(
          width: DS.s(KitMetrics.touch),
          height: DS.s(KitMetrics.touch),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: DS.s(40),
                height: DS.s(40),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DesignColors.whiteSoft,
                  border: Border.all(color: DesignColors.tint(DesignColors.surface, Alpha.half)),
                ),
                child: Icon(icon, size: DS.s(22), color: DesignColors.textInverse),
              ),
              if (badge > 0)
                Positioned(
                  top: -DS.s(2),
                  right: -DS.s(2),
                  child: Container(
                    key: PeopleScreen.requestsBadgeKey,
                    padding: DS.sym(h: 5, v: 0),
                    constraints: BoxConstraints(minWidth: DS.s(20)),
                    decoration: BoxDecoration(color: BuddyLook.countBadge, borderRadius: DS.circular(10)),
                    child: Text(badge > 99 ? '99+' : '$badge',
                        textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _QuickBox extends StatelessWidget {
  const _QuickBox({
    required this.boxKey,
    required this.count,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.background,
    this.gradient,
  });

  final Key boxKey;
  final int count;
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color? background;
  final Gradient? gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        tapKey: boxKey,
        onTap: onTap,
        label: PeopleStrings.countLabel(count, label),
        exclude: true,
        child: Container(
          padding: DS.sym(h: 4, v: 10),
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.br(CardRadius.card), boxShadow: BuddyLook.cardShadows(DS.size)),
          child: Column(
            children: [
              Container(
                width: DS.s(34),
                height: DS.s(34),
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: gradient == null ? background : null, gradient: gradient),
                child: Icon(icon, size: DS.s(20), color: iconColor),
              ),
              Gap.v(6),
              Text('$count', maxLines: 1, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, ProfileStatColors.label, letterSpacing: 0)),
            ],
          ),
        ),
      );
}
