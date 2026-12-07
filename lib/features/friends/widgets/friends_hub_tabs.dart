import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../social/shared/social_me_controller.dart';
import '../controllers/friend_quota_controller.dart';
import '../friends_strings.dart';

enum FriendsTab {
  requests(ListingArt.friendsTabRequests, ListingArt.friendsTabRequestsOn, FriendsStrings.tabRequests),
  friends(ListingArt.friendsTabFriends, ListingArt.friendsTabFriendsOn, FriendsStrings.tabFriends),
  sent(ListingArt.friendsTabSent, ListingArt.friendsTabSentOn, FriendsStrings.tabSent),
  explore(ListingArt.friendsTabExplore, ListingArt.friendsTabExploreOn, FriendsStrings.tabExplore);

  const FriendsTab(this.art, this.artOn, this.label);

  final String art;
  final String artOn;
  final String label;
}

/// The four tabs of the Friends page. Badges show only counts the app already holds (no call is made for them).
class FriendsHubTabs extends StatelessWidget {
  const FriendsHubTabs({super.key, required this.selected, required this.onSelect});

  final FriendsTab selected;
  final ValueChanged<FriendsTab> onSelect;

  static Key tabKey(FriendsTab tab) => ValueKey('friends_tab_${tab.name}');
  static Key badgeKey(FriendsTab tab) => ValueKey('friends_badge_${tab.name}');
  static Key artKey(FriendsTab tab, {bool on = false}) => ValueKey('friends_art_${tab.name}${on ? '_on' : ''}');
  static const Key slideKey = ValueKey('friends_tab_slide');
  static const Key lineKey = ValueKey('friends_tab_line');
  static const Key plusKey = ValueKey('friends_tab_plus');

  static const Duration slideTime = Duration(milliseconds: 340);
  static const Duration fadeTime = Duration(milliseconds: 250);
  static const Curve _overshoot = Cubic(0.34, 1.25, 0.5, 1);

  // The blue tile sits under the row (a selected tab draws no tint tile) and the underline above it.
  Widget _tabs(Map<FriendsTab, int> counts, bool still) => LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / FriendsTab.values.length;
          final left = slot * selected.index;
          final move = still ? Duration.zero : slideTime;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedPositioned(
                duration: move,
                curve: _overshoot,
                left: left,
                top: 0,
                width: slot,
                height: DS.s(50),
                child: Center(
                  child: Container(
                    key: slideKey,
                    width: DS.s(50),
                    height: DS.s(50),
                    decoration: BoxDecoration(
                      gradient: ListingTone.indigo.gradient,
                      borderRadius: DS.circular(18),
                      boxShadow: DS.shadows(const [BoxShadow(color: DesignColors.brandRoyal50, offset: Offset(1.1, 6), blurRadius: 12)]),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tab in FriendsTab.values)
                    Expanded(child: _Tab(tab: tab, selected: tab == selected, count: counts[tab] ?? 0, still: still, onTap: () => onSelect(tab))),
                ],
              ),
              AnimatedPositioned(
                duration: move,
                curve: _overshoot,
                left: left,
                bottom: 0,
                width: slot,
                height: DS.s(4),
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      key: lineKey,
                      width: DS.s(22),
                      height: DS.s(4),
                      decoration: BoxDecoration(color: DesignColors.brandRoyal, borderRadius: DS.circular(2)),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    final quota = FriendQuotaController.to;
    final still = MediaQuery.disableAnimationsOf(context);
    return Container(
      margin: DS.gapInsets(l: 14, t: 14, r: 14, b: 2),
      padding: DS.insets(l: 6, t: 12, r: 6, b: 8),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.circular(28),
        boxShadow: DS.shadows(const [BoxShadow(color: DesignColors.brandNavy18, offset: Offset(1.1, 4), blurRadius: 16)]),
      ),
      child: Obx(() => _tabs({
            FriendsTab.requests: me?.me.value?.counts.friendRequests ?? 0,
            FriendsTab.sent: quota.quota.value?.waiting ?? 0,
          }, still)),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.count, required this.still, required this.onTap});

  static const Color _plusOn = Color(0xFFA9BDEA);
  static const Color _plusOnRing = Color(0xFF2A5CC4);

  final FriendsTab tab;
  final bool selected;
  final int count;
  final bool still;
  final VoidCallback onTap;

  Widget _picture(String asset, Key key, bool shown) => AnimatedOpacity(
        key: key,
        opacity: shown ? 1 : 0,
        duration: still ? Duration.zero : FriendsHubTabs.fadeTime,
        child: Image.asset(asset, width: DS.s(32), height: DS.s(32), fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      );

  Widget _art() => SizedBox(
        width: DS.s(32),
        height: DS.s(32),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _picture(tab.art, FriendsHubTabs.artKey(tab), !selected),
            _picture(tab.artOn, FriendsHubTabs.artKey(tab, on: true), selected),
            if (tab == FriendsTab.requests)
              Positioned(
                right: -DS.s(3),
                bottom: 0,
                child: AnimatedContainer(
                  key: FriendsHubTabs.plusKey,
                  duration: still ? Duration.zero : FriendsHubTabs.fadeTime,
                  width: DS.s(15),
                  height: DS.s(15),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? _plusOn : DesignColors.brandNavy,
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? _plusOnRing : DesignColors.surface, width: DS.s(1.5)),
                  ),
                  child: Icon(Icons.add, size: DS.s(11), color: DesignColors.onPrimary),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: FriendsHubTabs.tabKey(tab),
      button: true,
      selected: selected,
      label: count > 0 ? '${tab.label}, $count' : tab.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: DS.s(50),
                  height: DS.s(50),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? null : DesignColors.brandTint,
                    borderRadius: DS.circular(18),
                  ),
                  child: _art(),
                ),
                if (count > 0)
                  Positioned(
                    key: FriendsHubTabs.badgeKey(tab),
                    top: -DS.s(5),
                    right: -DS.s(8),
                    child: Container(
                      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(11)),
                      padding: DS.insets(l: 2, t: 2, r: 2, b: 2),
                      child: RoundIconButton3D.count(count > 99 ? '99+' : '$count'),
                    ),
                  ),
              ],
            ),
            Gap.v(7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.label,
                maxLines: 1,
                softWrap: false,
                style: Ink3D.text(12, selected ? FontWeight.w700 : FontWeight.w600, selected ? DesignColors.brandNavy : Ink3D.sub, letterSpacing: 0),
              ),
            ),
            Gap.v(5),
            SizedBox(height: DS.s(4)),
          ],
        ),
      ),
    );
  }
}
