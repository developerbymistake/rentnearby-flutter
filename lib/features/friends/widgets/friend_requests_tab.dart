import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../buddy/buddies/models/buddy_models.dart';
import '../../buddy/notices/notice_strings.dart';
import '../../outings/models/outing_models.dart';
import '../../social/shared/social_nav.dart';
import '../../social/shared/widgets/person_actions.dart';
import '../controllers/friend_requests_controller.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../person_lite_ext.dart';
import 'friend_list_parts.dart';
import 'friend_row.dart';
import 'friends_hub_empty.dart';

/// Requests tab (P5, received, Accept / Decline) and Sent tab (P5b, Withdraw); `box` picks which.
class FriendRequestsTab extends StatefulWidget {
  const FriendRequestsTab({super.key, required this.box});

  final FriendRequestBox box;

  static Key acceptKey(String requestId) => ValueKey('accept_$requestId');
  static Key declineKey(String requestId) => ValueKey('decline_$requestId');
  static Key withdrawKey(String requestId) => ValueKey('withdraw_$requestId');
  static const Key receivedListKey = ValueKey('friend_requests_list');
  static const Key sentListKey = ValueKey('friend_sent_list');

  @override
  State<FriendRequestsTab> createState() => _FriendRequestsTabState();
}

class _FriendRequestsTabState extends State<FriendRequestsTab> {
  late final String _tag = 'friend-requests-${identityHashCode(this)}';
  late final FriendRequestsController c = Get.put(FriendRequestsController(box: widget.box), tag: _tag);

  @override
  void dispose() {
    Get.delete<FriendRequestsController>(tag: _tag);
    super.dispose();
  }

  Future<void> _menu(PersonLite p) =>
      PersonActions.showMenu(context, person: p.social, contextName: BuddyContext.profile, onBlocked: () => c.onBlocked(p.userId));

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.load(more: true);
    return false;
  }

  Widget _received(ReceivedFriendRequest r) => FriendRow(
        key: ValueKey('request_${r.requestId}'),
        person: r.person,
        line: NoticeStrings.friendRequestKind,
        onTap: () => SocialNav.openTraveller(r.person.userId),
        onMenu: () => _menu(r.person),
        actions: [
          RowPill(key: FriendRequestsTab.declineKey(r.requestId), label: FriendsStrings.decline, look: RowPillLook.neutral, onTap: () => c.answer(r, accept: false)),
          RowPill(key: FriendRequestsTab.acceptKey(r.requestId), label: FriendsStrings.accept, onTap: () => c.answer(r, accept: true)),
        ],
      );

  Widget _sent(SentFriendRequest r) {
    final at = r.createdAt;
    return FriendRow(
      key: ValueKey('sent_${r.requestId}'),
      person: r.person,
      line: at == null ? null : FriendsStrings.sentAgo(FriendsStrings.ago(DateTime.now().toUtc().difference(at.toUtc()))),
      onTap: () => SocialNav.openTraveller(r.person.userId),
      onMenu: () => _menu(r.person),
      actions: [
        RowPill(key: FriendRequestsTab.withdrawKey(r.requestId), label: FriendsStrings.withdraw, look: RowPillLook.neutral, onTap: r.canCancel ? () => c.withdraw(r) : null),
      ],
    );
  }

  Widget _list<T>(PeopleList<T> list, Widget Function(T) row, {required Key listKey, required Widget? Function(ListLoad load, bool empty) stateOf}) => Obx(() {
        final items = list.items.toList();
        final state = stateOf(list.state.value, items.isEmpty);
        final more = list.loadingMore.value;
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.refreshList,
            child: state != null
                ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [state])
                : ListView.builder(
                    key: listKey,
                    physics: const AlwaysScrollableScrollPhysics(),
                    addAutomaticKeepAlives: false,
                    padding: DS.gapInsets(t: 12, b: 24),
                    itemCount: items.length + 1,
                    itemBuilder: (_, i) => i == items.length ? LoadMoreFooter(loading: more) : RepaintBoundary(child: row(items[i])),
                  ),
          ),
        );
      });

  Widget? _receivedState(ListLoad load, bool empty) {
    if (load == ListLoad.ready && empty) {
      return const FriendsHubEmpty(icon: Icons.inbox_rounded, title: FriendsStrings.noReceived, line: FriendsStrings.noReceivedLine);
    }
    return PeopleStates.of(load, empty: empty, emptyTitle: null, onRetry: c.refreshList);
  }

  Widget? _sentState(ListLoad load, bool empty) => PeopleStates.of(load, empty: empty, emptyTitle: null, emptyLine: FriendsStrings.noSent, onRetry: c.refreshList);

  @override
  Widget build(BuildContext context) => c.onReceived
      ? _list<ReceivedFriendRequest>(c.received, _received, listKey: FriendRequestsTab.receivedListKey, stateOf: _receivedState)
      : _list<SentFriendRequest>(c.sent, _sent, listKey: FriendRequestsTab.sentListKey, stateOf: _sentState);
}
