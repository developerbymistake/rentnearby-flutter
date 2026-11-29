import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../controllers/auth_controller.dart';
import '../../../../design/design.dart';
import '../../../../utils/input_formatters.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_confirm_box.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../../buddy/shared/widgets/buddy_snack.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../../shared/widgets/follow_button.dart';
import '../../shared/widgets/person_actions.dart';
import '../../b/widgets/sliding_tabs.dart';
import '../people/people_widgets.dart';
import '../social_strings_a.dart';
import 'connections_strings.dart';
import 'connections_widgets.dart';
import 'follow_list_controller.dart';

class FollowListScreen extends StatefulWidget {
  const FollowListScreen({super.key, this.tab = SocialNav.tabFollowers});

  final String tab;

  static const Key searchButtonKey = ValueKey('follow_list_search_button');
  static const Key searchFieldKey = ValueKey('follow_list_search');
  static const List<String> tabLabels = [SocialStringsA.followers, SocialStringsA.followingTab];

  static Key removeKey(String userId) => ValueKey('remove_follower_$userId');

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  late final String _tag = 'follow-list-${identityHashCode(this)}';
  late final FollowListController c = Get.put(FollowListController(tab: widget.tab), tag: _tag);
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    Get.delete<FollowListController>(tag: _tag);
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _myName => Get.isRegistered<AuthController>() ? Get.find<AuthController>().profileName.value : '';

  void _snack(String? error) {
    if (error != null && mounted) BuddySnack.show(context, error, danger: true);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.loadCurrent(more: true);
    return false;
  }

  void _toggleSearch() {
    if (c.searching.value) {
      _ctrl.clear();
      _focus.unfocus();
      c.closeSearch();
    } else {
      c.openSearch();
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  Future<void> _confirmRemove(PersonRow r) async {
    final ok = await BuddyConfirmBox.ask(
      context,
      title: ConnectionsStrings.removeFollowerAsk,
      body: ConnectionsStrings.removeFollowerBody,
      confirmLabel: ConnectionsStrings.remove,
      confirmKind: ConfirmKind.danger,
    );
    if (ok) _snack(await c.removeFollower(r.person.userId));
  }

  Future<void> _rowMenu(PersonRow r, {required bool follower}) => PersonActions.showMenu(
        context,
        person: r.person,
        contextName: BuddyContext.profile,
        onBlocked: () => c.onBlocked(r.person.userId),
        extra: [
          if (follower)
            PersonMenuItem(
              art: BuddyArt.panda,
              title: SocialStringsA.removeFollower,
              subtitle: SocialStringsA.removeFollowerLine,
              onSelected: () async => _snack(await c.removeFollower(r.person.userId)),
            ),
          if (r.isBuddy)
            PersonMenuItem(
              art: ListingArt.star,
              title: SocialStringsA.removeBuddy,
              subtitle: SocialStringsA.removeBuddyLine,
              onSelected: () async => _snack(await c.removeBuddy(r.person.userId)),
            ),
        ],
      );

  Widget _follow(PersonRow r) => FollowButton(
        userId: r.person.userId,
        iFollow: r.iFollow,
        followRequested: r.followRequested,
        followsMe: r.followsMe,
        compact: true,
        onChanged: (f, q) => c.onFollowChanged(r.person.userId, f, q),
      );

  Widget _row(PersonRow r, {required bool follower}) => ConnectionRow(
        key: ValueKey('${follower ? 'follower' : 'following'}_${r.person.userId}'),
        person: r.person,
        line: SocialPersonTile.mutualOf(r) ?? SocialPersonTile.relationLine(followsMe: r.followsMe, iFollow: r.iFollow),
        star: r.isBuddy,
        onTap: () => SocialNav.openTraveller(r.person.userId),
        onMenu: () => _rowMenu(r, follower: follower),
        trailing: follower && r.iFollow
            ? RowPill(key: FollowListScreen.removeKey(r.person.userId), label: ConnectionsStrings.remove, onTap: () => _confirmRemove(r))
            : _follow(r),
      );

  Widget _list() => Obx(() {
        final follower = c.onFollowers;
        final list = c.current;
        final items = list.items.toList();
        final searching = c.query.value.trim().isNotEmpty;
        final state = PeopleStates.of(
          list.state.value,
          empty: items.isEmpty,
          emptyTitle: searching
              ? (follower ? SocialStringsA.noMatch : ConnectionsStrings.noFollowingMatch)
              : (follower ? SocialStringsA.noFollowers : SocialStringsA.noFollowing),
          emptyLine: searching ? null : (follower ? SocialStringsA.noFollowersLine : SocialStringsA.noFollowingLine),
          onRetry: c.loadCurrent,
        );
        if (state != null) return state;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Gap.v(14),
          PeopleCard(children: [for (final r in items) _row(r, follower: follower)]),
          LoadMoreFooter(loading: list.loadingMore.value),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final name = _myName;
      return BuddyPage(
          title: name.isEmpty ? SocialStringsA.followers : name,
          subtitle: '${SocialStringsA.followersCount(c.followersCount.value)} · ${SocialStringsA.followingCount(c.followingCount.value)}',
          trailing: [
            HeaderIconButton(key: FollowListScreen.searchButtonKey, icon: Icons.search_rounded, label: ConnectionsStrings.search, onTap: _toggleSearch),
          ],
          scroll: false,
          top: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlidingTabs(labels: FollowListScreen.tabLabels, selected: c.selected.value, onTap: c.select, tone: ListingTone.indigo, margin: DS.gapInsets(l: 18, t: 14, r: 18)),
              if (c.searching.value)
                SheetSearchField(
                  key: FollowListScreen.searchFieldKey,
                  tone: ListingTone.indigo,
                  controller: _ctrl,
                  focusNode: _focus,
                  hint: c.onFollowers ? SocialStringsA.searchFollowers : ConnectionsStrings.searchFollowing,
                  leadingArt: ListingArt.search,
                  inputFormatters: noEmojiInputFormatters,
                  onChanged: c.onQuery,
                  margin: DS.gapInsets(l: 18, t: 12, r: 18),
                ),
            ],
          ),
          body: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: RefreshIndicator(
              onRefresh: c.refreshAll,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: DS.s(24)),
                child: _list(),
              ),
            ),
          ),
        );
    });
  }
}
