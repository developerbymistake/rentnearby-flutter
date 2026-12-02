import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../buddy/buddies/models/buddy_models.dart';
import '../../buddy/shared/widgets/buddy_page.dart';
import '../../outings/models/outing_models.dart';
import '../../social/shared/social_nav.dart';
import '../../social/shared/widgets/person_actions.dart';
import '../controllers/friend_requests_controller.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../person_lite_ext.dart';
import '../widgets/friend_list_parts.dart';
import '../widgets/friend_row.dart';

/// P5 Friend requests (received, Accept / Decline) and P5b / P5c Sent requests (Withdraw); `box` picks the page.
class FriendRequestsScreen extends StatefulWidget {
  const FriendRequestsScreen({super.key, this.box = FriendRequestBox.received});

  final FriendRequestBox box;

  static FriendRequestBox boxOf(Object? tab) => tab == FriendRequestBox.sent.wire ? FriendRequestBox.sent : FriendRequestBox.received;

  static Key acceptKey(String requestId) => ValueKey('accept_$requestId');
  static Key declineKey(String requestId) => ValueKey('decline_$requestId');
  static Key withdrawKey(String requestId) => ValueKey('withdraw_$requestId');
  static const Key listKey = ValueKey('friend_requests_list');

  @override
  State<FriendRequestsScreen> createState() => _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends State<FriendRequestsScreen> {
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
        onTap: () => SocialNav.openTraveller(r.person.userId),
        onMenu: () => _menu(r.person),
        actions: [
          RowPill(key: FriendRequestsScreen.declineKey(r.requestId), label: FriendsStrings.decline, look: RowPillLook.neutral, onTap: () => c.answer(r, accept: false)),
          RowPill(key: FriendRequestsScreen.acceptKey(r.requestId), label: FriendsStrings.accept, onTap: () => c.answer(r, accept: true)),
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
        RowPill(key: FriendRequestsScreen.withdrawKey(r.requestId), label: FriendsStrings.withdraw, onTap: r.canCancel ? () => c.withdraw(r) : null),
      ],
    );
  }

  Widget _list<T>(PeopleList<T> list, Widget Function(T) row, {required String emptyTitle, String? emptyLine}) => Obx(() {
        final items = list.items.toList();
        final state = PeopleStates.of(list.state.value, empty: items.isEmpty, emptyTitle: emptyTitle, emptyLine: emptyLine, onRetry: c.refreshList);
        final more = list.loadingMore.value;
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: c.refreshList,
            child: state != null
                ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [state])
                : ListView.builder(
                    key: FriendRequestsScreen.listKey,
                    physics: const AlwaysScrollableScrollPhysics(),
                    addAutomaticKeepAlives: false,
                    padding: DS.gapInsets(t: 16, b: 24),
                    itemCount: items.length + 1,
                    itemBuilder: (_, i) => i == items.length ? LoadMoreFooter(loading: more) : RepaintBoundary(child: row(items[i])),
                  ),
          ),
        );
      });

  @override
  Widget build(BuildContext context) {
    final received = c.onReceived;
    return BuddyPage(
      title: received ? FriendsStrings.friendRequests : FriendsStrings.sentRequests,
      scroll: false,
      body: received
          ? _list<ReceivedFriendRequest>(c.received, _received, emptyTitle: FriendsStrings.noRequests, emptyLine: FriendsStrings.noRequestsLine)
          : _list<SentFriendRequest>(c.sent, _sent, emptyTitle: FriendsStrings.noSent),
    );
  }
}
