import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../widgets/empty_section_line.dart';
import '../../widgets/profile_avatar.dart';
import '../buddy/shared/widgets/buddy_page.dart';
import '../friends/friends_strings.dart';
import '../friends/widgets/friend_list_parts.dart';
import '../friends/widgets/person_photo.dart';
import '../outings/models/outing_inbox_models.dart';
import '../people/widgets/locked_person_card.dart';
import '../plan_limits/plus_gate.dart';
import '../social/a/profile/profile_look.dart';
import '../social/shared/social_nav.dart';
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

  Widget _count(int n) => Padding(
        padding: DS.gapInsets(l: 20, t: 14, r: 20, b: 14),
        child: Semantics(
          key: ProfileViewsScreen.countKey,
          header: true,
          label: '$n ${ProfileViewsStrings.title}',
          excludeSemantics: true,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: DS.gh(10),
            children: [
              Text('$n', style: Ink3D.text(46, FontWeight.w700, Ink3D.title, height: 1, letterSpacing: 0)),
              Text(ProfileViewsStrings.title, style: Ink3D.text(20, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0)),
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
        sliver: SliverGrid.builder(
          key: ProfileViewsScreen.gridKey,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: DS.gh(12), mainAxisSpacing: DS.gv(12), mainAxisExtent: DS.s(250)),
          itemCount: rows.length,
          itemBuilder: (_, i) => RepaintBoundary(
            child: plus && rows[i].person != null ? _PersonCard(key: ProfileViewsScreen.cardKey(i), row: rows[i]) : _locked(i, rows[i]),
          ),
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
        if (ready) SliverToBoxAdapter(child: _count(n)),
        if (!ready)
          SliverToBoxAdapter(child: _states(s))
        else if (empty)
          SliverToBoxAdapter(child: EmptySectionLine(ProfileViewsStrings.noViews, padding: DS.gapInsets(l: 20, r: 20, b: 8)))
        else ...[
          _grid(rows, plus),
          if (c.loadingMore.value) SliverToBoxAdapter(child: Padding(padding: DS.gapInsets(b: 16), child: const LoadMoreFooter(loading: true))),
        ],
      ];
      return BuddyPage(
        title: '',
        header: SafeArea(bottom: false, child: FlowHeader(tone: ProfileLook.tone, title: '')),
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

class _PersonCard extends StatelessWidget {
  const _PersonCard({super.key, required this.row});

  final ProfileViewRow row;

  @override
  Widget build(BuildContext context) {
    final p = row.person!;
    final ago = _ago(row.viewedAt);
    final name = p.firstName;
    final bright = ProfileAvatar.usable(p.photoUrl) == null;
    final shadows = bright ? BrightCard.nameShadow : null;
    return Tap3D(
      onTap: () => SocialNav.openTraveller(p.userId),
      label: '$name, $ago',
      exclude: true,
      child: ClipRRect(
        borderRadius: DS.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bright)
              BrightPersonFill(seed: p.userId, initial: p.initial)
            else ...[
              PersonPhoto(seed: p.userId, initial: p.initial, photoUrl: p.photoUrl, initialSize: 80),
              const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
            ],
            Positioned(
              left: DS.s(14),
              right: DS.s(14),
              bottom: DS.s(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0).copyWith(shadows: shadows)),
                  Text(ago, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0).copyWith(shadows: shadows)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _ago(DateTime? at) => at == null ? '' : FriendsStrings.ago(DateTime.now().toUtc().difference(at.toUtc()));
