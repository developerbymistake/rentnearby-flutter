import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../widgets/centered_empty_line.dart';
import '../buddy/shared/widgets/buddy_page.dart';
import '../friends/friends_strings.dart';
import '../friends/widgets/friend_list_parts.dart';
import '../outings/models/outing_inbox_models.dart';
import '../explore/models/explore_models.dart';
import '../people/widgets/locked_person_card.dart';
import '../people/going/people_going_tab.dart';
import '../people/widgets/person_portrait_card.dart';
import '../plan_limits/plus_gate.dart';
import '../social/a/profile/profile_look.dart';
import '../social/c/widgets/icon_title_header.dart';
import '../social/shared/social_strings.dart';
import 'profile_views_controller.dart';
import 'profile_views_strings.dart';

/// PV1 (free: blurred cards, gold lock, Unlock) and PV2 (Plus: photo, name only, time; tap opens the profile).
class ProfileViewsScreen extends StatefulWidget {
  const ProfileViewsScreen({super.key});

  static const Key gridKey = ValueKey('profile_views_grid');
  static const Key unlockKey = ValueKey('profile_views_unlock');
  static const Key barKey = ValueKey('profile_views_bar');
  static const Key countKey = ValueKey('profile_views_count');
  static const Key lineKey = ValueKey('profile_views_line');
  static Key cardKey(int i) => ValueKey('profile_view_$i');

  @override
  State<ProfileViewsScreen> createState() => _ProfileViewsScreenState();
}

class _ProfileViewsScreenState extends State<ProfileViewsScreen> {
  late final String _tag = 'profile-views-${identityHashCode(this)}';
  late final ProfileViewsController c = Get.put(ProfileViewsController(), tag: _tag);

  @override
  void dispose() {
    Get.delete<ProfileViewsController>(tag: _tag);
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.loadMore();
    return false;
  }

  Widget _line() => Padding(
        padding: DS.gapInsets(l: 20, t: 14, r: 20),
        child: Text(ProfileViewsStrings.line, key: ProfileViewsScreen.lineKey, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
      );

  Widget _count(int n) => Padding(
        padding: DS.gapInsets(l: 20, t: 10, r: 20, b: 14),
        child: Semantics(
          key: ProfileViewsScreen.countKey,
          label: '$n ${ProfileViewsStrings.window}',
          excludeSemantics: true,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: DS.gh(10),
            children: [
              Text('$n', style: Ink3D.text(46, FontWeight.w700, Ink3D.title, height: 1, letterSpacing: 0)),
              Text(ProfileViewsStrings.window, style: Ink3D.text(20, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0)),
            ],
          ),
        ),
      );

  Widget _states(ViewsLoad s) => switch (s) {
        ViewsLoad.loading => Padding(
            padding: DS.gapInsets(l: 20, r: 20),
            child: Row(children: [
              Expanded(child: SectionTile.skeleton(lines: 6)),
              Gap.h(12),
              Expanded(child: SectionTile.skeleton(lines: 6)),
            ]),
          ),
        ViewsLoad.offline => Padding(padding: DS.gapInsets(t: 30), child: StateCard.error(title: SocialStrings.offline, actionLabel: SocialStrings.retry, onAction: c.load)),
        _ => Padding(padding: DS.gapInsets(t: 30), child: StateCard.error(title: SocialStrings.failed, actionLabel: SocialStrings.retry, onAction: c.load)),
      };

  Widget _grid(List<ProfileViewRow> rows, bool plus) => SliverPadding(
        padding: DS.gapInsets(l: 20, r: 20, b: 16),
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            final gap = DS.gh(12);
            final cardW = (constraints.crossAxisExtent - gap) / 2;
            return SliverGrid.builder(
              key: ProfileViewsScreen.gridKey,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: gap,
                mainAxisSpacing: PeopleGoingTab.rowGap,
                mainAxisExtent: PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid),
              ),
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final p = rows[i].person;
                return plus && p != null
                    ? PersonPortraitCard(key: ProfileViewsScreen.cardKey(i), person: PersonCard.of(p), width: cardW, size: PortraitSize.grid, bottomLine: _ago(rows[i].viewedAt))
                    : RepaintBoundary(child: _locked(i, rows[i]));
              },
            );
          },
        ),
      );

  Widget _locked(int i, ProfileViewRow row) {
    final ago = _ago(row.viewedAt);
    return LockedPersonCard(
      key: ProfileViewsScreen.cardKey(i),
      seed: 'view_$i',
      bottomLine: ago,
      label: '${ProfileViewsStrings.lockedCard}, $ago',
      onTap: () => PlusGate.show(context, PlusFeatures.profileViews),
    );
  }

  Widget _bar(int n, bool plus) => Container(
        key: ProfileViewsScreen.barKey,
        padding: EdgeInsets.fromLTRB(DS.s(20), DS.s(16), DS.s(20), DS.s(16) + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(color: DesignColors.surface, boxShadow: DS.shadows(Ink3D.topEdge)),
        child: Row(
          children: [
            Expanded(child: Text(ProfileViewsStrings.viewedYou(n), maxLines: 2, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
            Gap.h(12),
            plus
                ? Container(
                    padding: DS.sym(h: 26, v: 11),
                    decoration: BoxDecoration(color: ProfileLook.tagFill, borderRadius: DS.circular(26)),
                    child: Text(ProfileViewsStrings.plus, style: Ink3D.text(16, FontWeight.w700, ProfileLook.tagInk, letterSpacing: 0)),
                  )
                : GradientPillButton(
                    key: ProfileViewsScreen.unlockKey,
                    tone: ProfileLook.tone,
                    label: ProfileViewsStrings.unlock,
                    expand: false,
                    height: 50,
                    onTap: () => PlusGate.show(context, PlusFeatures.profileViews),
                  ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final s = c.state.value;
      final rows = c.rows.toList();
      final n = c.count.value;
      final plus = c.plus.value;
      final ready = s == ViewsLoad.ready;
      final empty = ready && rows.isEmpty;
      final slivers = <Widget>[
        SliverToBoxAdapter(child: _line()),
        if (ready) SliverToBoxAdapter(child: _count(n)),
        if (!ready)
          SliverToBoxAdapter(child: _states(s))
        else if (empty)
          const SliverToBoxAdapter(child: CenteredEmptyLine(ProfileViewsStrings.noViews))
        else ...[
          _grid(rows, plus),
          if (c.loadingMore.value) SliverToBoxAdapter(child: Padding(padding: DS.gapInsets(b: 16), child: const LoadMoreFooter(loading: true))),
        ],
      ];
      return BuddyPage(
        title: ProfileViewsStrings.title,
        header: SafeArea(
          bottom: false,
          child: IconTitleHeader(tone: ProfileLook.tone, title: ProfileViewsStrings.title, onBack: () => Navigator.of(context).maybePop()),
        ),
        scroll: false,
        bottomBar: ready && !empty ? _bar(n, plus) : null,
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.load,
            child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: slivers),
          ),
        ),
      );
    });
  }
}

String _ago(DateTime? at) => at == null ? '' : FriendsStrings.ago(DateTime.now().toUtc().difference(at.toUtc()));
