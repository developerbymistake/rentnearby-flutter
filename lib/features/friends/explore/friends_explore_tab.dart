import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../../widgets/paged_footer.dart';
import '../../buddy/buddy_live.dart';
import '../../explore/home/explore_strings.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_strings.dart';
import '../../people/going/people_going_controller.dart';
import '../../people/going/people_going_tab.dart';
import '../../people/widgets/locked_person_card.dart';
import '../../people/widgets/person_portrait_card.dart';
import '../../plan_limits/item_limit_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../../social/shared/social_nav.dart';
import 'friends_explore_controller.dart';
import 'friends_explore_strings.dart';

/// Friends > Explore: the people grid (paged for Plus), then the locked cards of a free viewer and one Get Plus. No search,
/// no card buttons.
class FriendsExploreTab extends StatefulWidget {
  const FriendsExploreTab({super.key});

  static const Key gridKey = ValueKey('friends_explore_grid');
  static const Key loadingKey = ValueKey('friends_explore_loading');
  static const Key errorKey = ValueKey('friends_explore_error');
  static const Key emptyKey = ValueKey('friends_explore_empty');
  static const Key getPlusKey = ValueKey('friends_explore_get_plus');
  static Key cardKey(String userId) => ValueKey('friends_explore_card_$userId');
  static Key lockedKey(int i) => ValueKey('friends_explore_locked_$i');

  @override
  State<FriendsExploreTab> createState() => _FriendsExploreTabState();
}

class _FriendsExploreTabState extends State<FriendsExploreTab> {
  late final String _tag = 'friends-explore-${identityHashCode(this)}';
  late final FriendsExploreController c;

  @override
  void initState() {
    super.initState();
    c = Get.put(FriendsExploreController(), tag: _tag);
  }

  @override
  void dispose() {
    Get.delete<FriendsExploreController>(tag: _tag);
    super.dispose();
  }

  void _openPlus() => PlusGate.show(context, PlusFeatures.peopleSearch, line: FriendsExploreStrings.plusLine);

  // No reload on the way back (it would lose the scroll position): only this person goes, if he no longer belongs here.
  Future<void> _openProfile(String userId) async {
    final blocks = BuddyLive.blocks.value;
    c.beforeProfile(userId);
    await SocialNav.openTraveller(userId);
    if (mounted) c.afterProfile(userId, blocked: BuddyLive.blocks.value != blocks);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = math.min(box.maxWidth, AppFrame.tabletMaxWidth);
      final cardW = PeopleGoingTab.cardWidthOf(w);
      return Center(
        child: SizedBox(
          width: w,
          child: Obx(() {
            final st = c.state.value;
            final people = c.items.toList();
            final locked = c.lockedCount.value;
            final bottom = MediaQuery.paddingOf(context).bottom + DS.gv(20);
            return PagedScrollTrigger(
              controller: c.list,
              child: RefreshIndicator(
                onRefresh: c.retry,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (people.isNotEmpty || locked > 0) ...[
                      _grid(people, locked, cardW, locked > 0 ? DS.gv(8) : 0),
                      if (locked > 0)
                        SliverToBoxAdapter(child: _plusBlock(bottom))
                      else
                        SliverPadding(padding: EdgeInsets.only(bottom: bottom), sliver: SliverToBoxAdapter(child: PagedFooter(controller: c.list))),
                    ] else
                      SliverToBoxAdapter(child: _state(st, cardW)),
                  ],
                ),
              ),
            );
          }),
        ),
      );
    });
  }

  Widget _grid(List<PersonCard> people, int locked, double cardW, double bottom) => SliverPadding(
        padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(12), PeopleGoingTab.pad, bottom),
        sliver: SliverGrid.builder(
          key: FriendsExploreTab.gridKey,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: PeopleGoingTab.gap,
            mainAxisSpacing: PeopleGoingTab.gap,
            mainAxisExtent: PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid),
          ),
          itemCount: people.length + locked,
          itemBuilder: (_, i) {
            if (i < people.length) {
              final p = people[i];
              return PersonPortraitCard(
                key: FriendsExploreTab.cardKey(p.userId),
                person: p,
                width: cardW,
                size: PortraitSize.grid,
                onTap: () => _openProfile(p.userId),
              );
            }
            final k = i - people.length;
            final seed = 'friends_explore_$k';
            return DecoratedBox(
              decoration: BoxDecoration(borderRadius: DS.circular(PortraitSize.grid.radius), boxShadow: BrightCard.of(seed).shadow),
              child: LockedPersonCard(key: FriendsExploreTab.lockedKey(k), seed: seed, radius: PortraitSize.grid.radius, lockSize: 52, onTap: _openPlus),
            );
          },
        ),
      );

  Widget _plusBlock(double bottom) => Padding(
        padding: EdgeInsets.only(left: DS.s(18), right: DS.s(18), bottom: bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              FriendsExploreStrings.plusLine,
              textAlign: TextAlign.center,
              style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0),
            ),
            Gap.v(10),
            GradientPillButton(
              key: FriendsExploreTab.getPlusKey,
              tone: OutingLook.plan,
              label: ItemLimitStrings.getPlus,
              height: 48,
              onTap: _openPlus,
            ),
          ],
        ),
      );

  Widget _state(PeopleLoad st, double cardW) {
    switch (st) {
      case PeopleLoad.failed || PeopleLoad.offline:
        return Padding(
          key: FriendsExploreTab.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == PeopleLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: c.retry,
          ),
        );
      case PeopleLoad.ready:
        return Padding(key: FriendsExploreTab.emptyKey, padding: DS.gapInsets(t: 16), child: const EmptySectionLine(ExploreStrings.travellersEmpty));
      case PeopleLoad.idle || PeopleLoad.loading:
        final extent = PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid);
        final radius = DS.circular(PortraitSize.grid.radius);
        return Padding(
          key: FriendsExploreTab.loadingKey,
          padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(12), PeopleGoingTab.pad, 0),
          child: Column(children: [
            for (var r = 0; r < 2; r++) ...[
              if (r > 0) SizedBox(height: PeopleGoingTab.gap),
              Row(children: [
                SkeletonBox(width: cardW, height: extent, borderRadius: radius),
                SizedBox(width: PeopleGoingTab.gap),
                SkeletonBox(width: cardW, height: extent, borderRadius: radius),
              ]),
            ],
          ]),
        );
    }
  }
}
