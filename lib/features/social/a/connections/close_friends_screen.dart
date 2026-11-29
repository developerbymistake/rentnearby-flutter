import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_confirm_box.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../../buddy/shared/widgets/buddy_snack.dart';
import '../../../buddy/shared/widgets/note_banner.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../../shared/social_strings.dart';
import '../../shared/widgets/person_actions.dart';
import '../people/people_widgets.dart';
import '../social_strings_a.dart';
import 'close_friends_controller.dart';
import 'connections_strings.dart';
import 'connections_widgets.dart';

class CloseFriendsScreen extends StatefulWidget {
  const CloseFriendsScreen({super.key});

  static const Key addKey = ValueKey('close_friends_add');

  static Key removeKey(String userId) => ValueKey('remove_close_friend_$userId');

  @override
  State<CloseFriendsScreen> createState() => _CloseFriendsScreenState();
}

class _CloseFriendsScreenState extends State<CloseFriendsScreen> {
  late final String _tag = 'close-friends-${identityHashCode(this)}';
  late final CloseFriendsController c = Get.put(CloseFriendsController(), tag: _tag);

  @override
  void dispose() {
    Get.delete<CloseFriendsController>(tag: _tag);
    super.dispose();
  }

  void _snack(String? error, {String? done}) {
    if (!mounted) return;
    if (error != null) {
      BuddySnack.show(context, error, danger: true);
    } else if (done != null) {
      BuddySnack.show(context, done);
    }
  }

  Future<void> _remove(BuddyItem b) async {
    final ok = await BuddyConfirmBox.ask(
      context,
      title: ConnectionsStrings.removeCloseFriendAsk,
      body: ConnectionsStrings.removeCloseFriendBody,
      confirmLabel: ConnectionsStrings.remove,
      confirmKind: ConfirmKind.danger,
    );
    if (!ok) return;
    _snack(await c.remove(b.userId), done: ConnectionsStrings.closeFriendRemoved);
  }

  static SocialPerson _person(BuddyItem b) =>
      SocialPerson(userId: b.userId, name: b.name, username: b.username, photoUrl: b.photoUrl, initial: b.initial, gender: b.gender);

  Future<void> _menu(BuddyItem b) => PersonActions.showMenu(
        context,
        person: _person(b),
        contextName: BuddyContext.buddy,
        onBlocked: () => c.onBlocked(b.userId),
        extra: [
          PersonMenuItem(
            art: TravelIcon.chat,
            title: SocialStrings.message,
            onSelected: () async => SocialNav.openDirectChat(userId: b.userId, name: b.name, photoUrl: b.photoUrl),
          ),
        ],
      );

  Widget _list() => Obx(() {
        final list = c.friends;
        final items = list.items.toList();
        final state = PeopleStates.of(list.state.value,
            empty: items.isEmpty, emptyTitle: ConnectionsStrings.noCloseFriends, emptyLine: ConnectionsStrings.noCloseFriendsLine, onRetry: c.load);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (state != null)
            state
          else ...[
            Gap.v(16),
            PeopleCard(children: [
              for (final b in items)
                ConnectionRow(
                  key: ValueKey('close_friend_${b.userId}'),
                  person: _person(b),
                  line: b.tripsTogether > 0 ? SocialStrings.buddyLine(b.tripsTogether) : (b.mutualCount > 0 ? SocialStrings.mutualCount(b.mutualCount) : null),
                  star: true,
                  onTap: () => SocialNav.openTraveller(b.userId),
                  onMenu: () => _menu(b),
                  trailing: RowPill(key: CloseFriendsScreen.removeKey(b.userId), label: ConnectionsStrings.remove, onTap: () => _remove(b)),
                ),
            ]),
            LoadMoreFooter(loading: list.loadingMore.value),
          ],
          const NoteBanner(art: BuddyArt.panda, text: ConnectionsStrings.closeFriendsNote),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    return Obx(() => BuddyPage(
          title: ConnectionsStrings.closeFriends,
          subtitle: ConnectionsStrings.people(c.friends.total.value),
          scroll: false,
          body: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.load(more: true);
              return false;
            },
            child: RefreshIndicator(
              onRefresh: c.load,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: DS.s(24)),
                child: _list(),
              ),
            ),
          ),
          bottomBar: SafeArea(
            top: false,
            child: Padding(
              padding: DS.gapInsets(l: 18, t: 10, r: 18, b: 14),
              child: GradientPillButton(
                key: CloseFriendsScreen.addKey,
                tone: BuddyLook.green,
                label: SocialStringsA.addFromFollowers,
                onTap: SocialNav.openAddBuddies,
              ),
            ),
          ),
        ));
  }
}
