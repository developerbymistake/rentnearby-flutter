import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../buddy/buddies/models/buddy_models.dart';
import '../../buddy/shared/buddy_look.dart';
import '../../buddy/shared/widgets/buddy_confirm_box.dart';
import '../../buddy/shared/widgets/buddy_page.dart';
import '../../social/shared/social_nav.dart';
import '../../social/shared/widgets/person_actions.dart';
import '../controllers/friends_controller.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../person_lite_ext.dart';
import '../widgets/friend_list_parts.dart';
import '../widgets/friend_row.dart';

/// P6: Friends, a search field and one card per friend with a Message pill; the row menu has Remove friend, Report, Block.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  static const Key searchKey = ValueKey('friends_search');
  static const Key listKey = ValueKey('friends_list');
  static Key messageKey(String userId) => ValueKey('friend_message_$userId');

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late final String _tag = 'friends-${identityHashCode(this)}';
  late final FriendsController c = Get.put(FriendsController(), tag: _tag);
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    Get.delete<FriendsController>(tag: _tag);
    _ctrl.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.load(more: true);
    return false;
  }

  Future<void> _confirmRemove(FriendItem f) async {
    final ok = await BuddyConfirmBox.ask(
      context,
      title: FriendsStrings.removeFriendAsk(f.person.firstName),
      confirmLabel: FriendsStrings.remove,
      cancelLabel: FriendsStrings.cancel,
      confirmKind: ConfirmKind.danger,
    );
    if (ok) await c.remove(f);
  }

  Future<void> _menu(FriendItem f) => PersonActions.showMenu(
        context,
        person: f.person.social,
        contextName: BuddyContext.profile,
        onBlocked: () => c.onBlocked(f.person.userId),
        extra: [
          PersonMenuItem(art: BuddyArt.panda, title: FriendsStrings.removeFriend, danger: true, onSelected: () => _confirmRemove(f)),
        ],
      );

  Widget _row(FriendItem f) => FriendRow(
        key: ValueKey('friend_${f.person.userId}'),
        person: f.person,
        onTap: () => SocialNav.openTraveller(f.person.userId),
        onMenu: () => _menu(f),
        actions: [
          RowPill(
            key: FriendsScreen.messageKey(f.person.userId),
            label: FriendsStrings.message,
            look: RowPillLook.outline,
            onTap: () => SocialNav.openDirectChat(userId: f.person.userId, name: f.person.name, photoUrl: f.person.photoUrl),
          ),
        ],
      );

  Widget _list() => Obx(() {
        final list = c.friends;
        final items = list.items.toList();
        final searching = c.searching;
        final state = PeopleStates.of(
          list.state.value,
          empty: items.isEmpty,
          emptyTitle: searching ? FriendsStrings.noFriendFound : FriendsStrings.noFriends,
          emptyLine: searching ? FriendsStrings.noFriendFoundLine : FriendsStrings.noFriendsLine,
          onRetry: c.refreshList,
        );
        final more = list.loadingMore.value;
        final label = searching ? null : PeopleLabel(FriendsStrings.friendsCount(c.count.value));
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.refreshList,
            child: state != null
                ? ListView(physics: const AlwaysScrollableScrollPhysics(), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [state])
                : ListView.builder(
                    key: FriendsScreen.listKey,
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    addAutomaticKeepAlives: false,
                    padding: DS.gapInsets(b: 24),
                    itemCount: items.length + 2,
                    itemBuilder: (_, i) {
                      if (i == 0) return label ?? Gap.v(12);
                      if (i == items.length + 1) return LoadMoreFooter(loading: more);
                      return RepaintBoundary(child: _row(items[i - 1]));
                    },
                  ),
          ),
        );
      });

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: FriendsStrings.friends,
      scroll: false,
      top: SheetSearchField(
        key: FriendsScreen.searchKey,
        tone: BuddyLook.indigo,
        controller: _ctrl,
        hint: FriendsStrings.searchFriends,
        leadingArt: ListingArt.search,
        inputFormatters: noEmojiInputFormatters,
        onChanged: c.onQuery,
        margin: DS.gapInsets(l: 20, t: 12, r: 20, b: 4),
      ),
      body: _list(),
    );
  }
}
