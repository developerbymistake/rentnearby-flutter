import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../social/shared/social_me_controller.dart';
import '../controllers/friend_quota_controller.dart';
import '../friends_strings.dart';

enum FriendsTab {
  requests(Icons.inbox_rounded, FriendsStrings.tabRequests),
  friends(Icons.group_rounded, FriendsStrings.tabFriends),
  sent(Icons.send_rounded, FriendsStrings.tabSent),
  explore(Icons.explore_rounded, FriendsStrings.tabExplore);

  const FriendsTab(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// The four tabs of the Friends page. Badges show only counts the app already holds (no call is made for them).
class FriendsHubTabs extends StatelessWidget {
  const FriendsHubTabs({super.key, required this.selected, required this.onSelect});

  final FriendsTab selected;
  final ValueChanged<FriendsTab> onSelect;

  static Key tabKey(FriendsTab tab) => ValueKey('friends_tab_${tab.name}');
  static Key badgeKey(FriendsTab tab) => ValueKey('friends_badge_${tab.name}');

  Widget _tabs(Map<FriendsTab, int> counts) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tab in FriendsTab.values)
            Expanded(child: _Tab(tab: tab, selected: tab == selected, count: counts[tab] ?? 0, onTap: () => onSelect(tab))),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    final quota = FriendQuotaController.to;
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
          })),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.count, required this.onTap});

  final FriendsTab tab;
  final bool selected;
  final int count;
  final VoidCallback onTap;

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
                  decoration: BoxDecoration(
                    color: selected ? null : DesignColors.brandTint,
                    gradient: selected ? ListingTone.indigo.gradient : null,
                    borderRadius: DS.circular(18),
                    boxShadow: selected ? DS.shadows(const [BoxShadow(color: DesignColors.brandRoyal50, offset: Offset(1.1, 6), blurRadius: 12)]) : null,
                  ),
                  child: Icon(tab.icon, size: DS.s(23), color: selected ? DesignColors.surface : Ink3D.sub),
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
            Container(
              width: DS.s(22),
              height: DS.s(4),
              decoration: BoxDecoration(color: selected ? DesignColors.brandRoyal : null, borderRadius: DS.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}
