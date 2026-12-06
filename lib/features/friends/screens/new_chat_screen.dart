import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/centered_empty_line.dart';
import '../../buddy/shared/buddy_look.dart';
import '../../buddy/shared/widgets/buddy_page.dart';
import '../../social/c/chat/chats_strings.dart';
import '../../social/shared/social_nav.dart';
import '../controllers/friends_controller.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../widgets/friend_list_parts.dart';
import '../widgets/friend_row.dart';

/// Frames NC1-NC1f: New chat = the friends list; the whole card opens the chat, no Message pill, no row menu.
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key, this.controller});

  final FriendsController? controller;

  static const String routeName = '/new-chat';
  static const Key searchKey = ValueKey('new_chat_search');
  static const Key listKey = ValueKey('new_chat_list');
  static const Key bodyKey = ValueKey('new_chat_body');
  static Key rowKey(String userId) => ValueKey('new_chat_friend_$userId');

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  late final String _tag = 'new-chat-${identityHashCode(this)}';
  late final FriendsController c = Get.put(widget.controller ?? FriendsController(), tag: _tag);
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

  bool _showSearch() {
    final s = c.friends.state.value;
    if (c.searching) return true;
    return s != ListLoad.offline && s != ListLoad.failed;
  }

  void _open(FriendItem f) => SocialNav.openDirectChat(userId: f.person.userId, name: f.person.name, photoUrl: f.person.photoUrl);

  Widget _row(FriendItem f) => FriendRow(key: NewChatScreen.rowKey(f.person.userId), person: f.person, onTap: () => _open(f));

  Widget _list() => Obx(() {
        final list = c.friends;
        final items = list.items.toList();
        final searching = c.searching;
        final load = list.state.value;
        final state = load == ListLoad.ready && items.isEmpty
            ? _empty(searching)
            : PeopleStates.of(load, empty: items.isEmpty, emptyTitle: null, onRetry: c.refreshList);
        final more = list.loadingMore.value;
        final label = searching || items.isEmpty ? null : PeopleLabel(FriendsStrings.friendsCount(c.count.value));
        return NotificationListener<ScrollNotification>(
          key: NewChatScreen.bodyKey,
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.refreshList,
            child: state != null
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [state],
                  )
                : ListView.builder(
                    key: NewChatScreen.listKey,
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

  Widget _empty(bool searching) => Column(
        key: PeopleStates.emptyLineKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!searching) const TitleRow3D(title: FriendsStrings.friends),
          CenteredEmptyLine(searching ? FriendsStrings.noMatch : FriendsStrings.noFriends),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: ChatsStrings.newChat,
      header: SafeArea(
        bottom: false,
        child: Padding(
          padding: DS.gapInsets(b: 4),
          child: PageHeader3D(tone: ListingTone.indigo, title: ChatsStrings.newChat, inlineTitle: true, onBack: () => Navigator.of(context).maybePop()),
        ),
      ),
      scroll: false,
      top: Obx(() => _showSearch()
          ? SheetSearchField(
              key: NewChatScreen.searchKey,
              tone: BuddyLook.indigo,
              controller: _ctrl,
              hint: FriendsStrings.searchFriends,
              leadingArt: ListingArt.search,
              inputFormatters: noEmojiInputFormatters,
              onChanged: c.onQuery,
              margin: DS.gapInsets(l: 20, t: 12, r: 20, b: 4),
            )
          : const SizedBox.shrink()),
      body: _list(),
    );
  }
}
