import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../config/paging_strings.dart';
import '../config/shell_kind.dart';
import '../controllers/auth_controller.dart';
import '../controllers/chat_controller.dart';
import '../features/buddy/shared/widgets/buddy_avatar.dart';
import '../features/social/c/chat/chats_inbox_widgets.dart';
import '../features/social/c/chat/chats_strings.dart';
import '../features/social/c/chat/chat_strings_outing.dart';
import '../features/social/c/chat/models/chat_models.dart';
import '../features/social/c/chat/rooms_controller.dart';
import '../features/social/c/chat/social_room_rows.dart';
import '../features/social/c/widgets/icon_title_header.dart';
import '../features/friends/screens/new_chat_screen.dart';
import '../features/social/shared/social_strings.dart';
import '../models/conversation_model.dart';
import '../utils/input_formatters.dart';
import '../utils/listing_kind_visuals.dart';
import '../widgets/empty_section_line.dart';

class ChatsListScreen extends StatefulWidget {
  const ChatsListScreen({super.key});
  @override
  State<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends State<ChatsListScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _ctrl = Get.find<ChatController>();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  late final AnimationController _searchAnim =
      AnimationController(duration: const Duration(milliseconds: 400), vsync: this);
  late final Animation<double> _searchSize = CurvedAnimation(parent: _searchAnim, curve: Curves.fastOutSlowIn);
  String _query = '';
  bool _searchOpen = false;
  ChatFilter _filter = ChatFilter.all;
  static const _minFilteredForNoAutoFetch = 8;
  // Pages asked without a tap for one filter and search; after them a "Show more" row goes on.
  static const _maxAutoPages = 5;
  int _autoPages = 0;
  String _autoKey = '';
  final _wanted = <VoidCallback>[];
  late final RoomsController? _rooms = _socialRooms();

  static RoomsController? _socialRooms() {
    if (!Get.isRegistered<AuthController>()) return null;
    final auth = Get.find<AuthController>();
    if (auth.shellKind.value != ShellKind.seeker || !auth.canUseTravellerFeatures) return null;
    return RoomsController.maybe;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl.loadConversations();
    _rooms?.reloadAll();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
          _scrollCtrl.position.maxScrollExtent - 200) {
        if (!_ctrl.moreConversationsFailed.value) _ctrl.loadMoreConversations();
        final rooms = _rooms;
        if (rooms == null) return;
        for (final list in [rooms.people, rooms.trips]) {
          if (!list.moreFailed.value) rooms.loadMore(list.bucket);
        }
      }
    });
  }

  // A list that is empty or too short to scroll asks for its next page itself, one request at a time, until rows show or
  // the list ends. Called while building; the requests go out after the frame.
  void _want(List<VoidCallback> loads) {
    if (loads.isEmpty) return;
    final queued = _wanted.isNotEmpty;
    _wanted
      ..clear()
      ..addAll(loads);
    if (queued) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final run = [..._wanted];
      _wanted.clear();
      if (!mounted) return;
      _autoPages++;
      for (final load in run) {
        load();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _autoPages = 0;
      _ctrl.loadConversations();
      _rooms?.reloadAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    _searchAnim.dispose();
    super.dispose();
  }

  Future<void> _refresh() {
    _autoPages = 0;
    return _ctrl.loadConversations(forceRefresh: true);
  }

  bool _budgetSpent(String key) {
    if (key != _autoKey) {
      _autoKey = key;
      _autoPages = 0;
    }
    return _autoPages >= _maxAutoPages;
  }

  void _showMore() => setState(() => _autoPages = 0);

  void _openConversation(ConversationModel c) {
    Get.toNamed(
      AppRoutes.chatConversation,
      arguments: {
        'conversationId': c.id,
        'listingType': c.listingType,
        'listingId': c.listingId,
        'stayTypeId': c.stayTypeId,
        'otherPartyId': c.otherPartyId,
        'otherPartyName': c.otherPartyName,
        'otherPartyPhotoUrl': c.otherPartyPhotoUrl,
        'listingTitle': c.listingTitle,
        'area': c.area,
        'isOwner': c.isOwner,
        'status': c.status,
        'isBlockedByMe': c.isBlockedByMe,
      },
    );
  }

  List<ConversationModel> _filtered(List<ConversationModel> items) {
    if (_query.trim().isEmpty) return items;
    final q = _query.trim().toLowerCase();
    return items
        .where(
          (c) =>
              c.otherPartyName.toLowerCase().contains(q) ||
              c.listingTitle.toLowerCase().contains(q) ||
              (c.area?.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  static final ListingTone _tone = ListingTone.indigo;
  static final Color _page = ListingPalette.indigo.page;

  void _toggleSearch() {
    final opening = !_searchOpen;
    setState(() {
      _searchOpen = opening;
      if (!opening) _query = '';
    });
    if (opening) {
      _searchAnim.forward();
    } else {
      _searchAnim.reverse();
      _searchCtrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _rooms;
    return KitStatusBar(
      lightIcons: false,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: _page,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              IconTitleHeader(
                tone: _tone,
                title: ChatsStrings.title,
                onBack: () => Get.back(),
                trailing: _headerActions(),
              ),
              Gap.v(14),
              SizeTransition(
                sizeFactor: _searchSize,
                alignment: Alignment.topCenter,
                child: FadeTransition(
                  opacity: _searchAnim,
                  child: (!_searchAnim.isDismissed || _searchOpen)
                      ? _buildSearchBox()
                      : const SizedBox(width: double.infinity),
                ),
              ),
              if (rooms != null) _chips(rooms),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: KeyboardShield(child: _body())),
                    if (rooms != null) _fab(rooms),
                  ],
                ),
              ),
              const KeyboardDock(safeArea: false, child: SizedBox(width: double.infinity)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerActions() {
    final search = _searchOpen
        ? ChatRoundButton3D(icon: Icons.close_rounded, onTap: _toggleSearch, tooltip: 'Close search', tone: _tone, size: IconTitleHeader.button, scaled: false)
        : Tooltip(
            message: 'Search',
            excludeFromSemantics: true,
            child: RoundIconButton3D(asset: ListingArt.search, onTap: _toggleSearch, semanticsLabel: 'Search', size: IconTitleHeader.button, scaled: false),
          );
    final rooms = _rooms;
    if (rooms == null) return search;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        search,
        Gap.h(8),
        Obx(() {
          final n = rooms.requests.items.length;
          return ChatRequestsButton(
            count: n > 0 ? n : rooms.unread.value.requests,
            onTap: () => Get.toNamed(AppRoutes.chatRequests),
            size: IconTitleHeader.button,
          );
        }),
        Gap.h(8),
        Builder(
          builder: (ctx) => ChatRoundButton3D(
            tapKey: const ValueKey('chat_more_button'),
            icon: Icons.more_vert_rounded,
            onTap: () => _openMenu(ctx),
            tooltip: ChatsStrings.more,
            tone: _tone,
            size: IconTitleHeader.button,
            scaled: false,
          ),
        ),
      ],
    );
  }

  void _openMenu(BuildContext anchor) {
    showMenu3D(context, anchor: chatRectOf(anchor), width: 220, items: [
      MenuItem3D(label: ChatsStrings.blockedPeople, art: ListingArt.locked, onTap: () => Get.toNamed(AppRoutes.buddiesBlocked)),
    ]);
  }

  void _openNewChat() => Get.to<void>(() => const NewChatScreen(), routeName: NewChatScreen.routeName);

  bool _listReady(RoomsController rooms) =>
      !_waiting(rooms.people.state.value) && !_waiting(rooms.trips.state.value) && !(_ctrl.conversationsLoading.value && _ctrl.visibleConversations.isEmpty);

  Widget _fab(RoomsController rooms) => Obx(() {
        final ready = _listReady(rooms);
        if (_searchOpen || !ready) return const SizedBox.shrink();
        return Positioned(
          right: DS.s(20),
          bottom: DS.s(22) + AppInsets.bottomViewPadding(context),
          child: NewChatFab(onTap: _openNewChat),
        );
      });

  Widget _chips(RoomsController rooms) => Obx(() {
        final u = rooms.unread.value;
        return ChatFilterChips(
          selected: _filter,
          unread: u.people + u.trips + _ctrl.unreadCount.value,
          onTap: (f) => setState(() => _filter = f),
        );
      });

  Widget _body() {
    final rooms = _rooms;
    if (rooms == null) return _listingList();
    return _inbox(rooms);
  }

  static bool _waiting(RoomsLoad s) => s == RoomsLoad.loading || s == RoomsLoad.idle;

  static bool _down(RoomsLoad s) => s == RoomsLoad.failed || s == RoomsLoad.offline;

  Widget _inbox(RoomsController rooms) => Obx(() {
        final q = _query.trim().toLowerCase();
        final filter = _filter;
        final groupsOnly = filter == ChatFilter.groups;
        final friendsOnly = filter == ChatFilter.friends;
        final unreadOnly = filter == ChatFilter.unread;
        final convs = groupsOnly || friendsOnly ? const <ConversationModel>[] : _filtered(_ctrl.visibleConversations).where((c) => !unreadOnly || c.unreadCount > 0).toList();
        final people = groupsOnly
            ? const <ChatRoomModel>[]
            : rooms.people.items
                .where((r) => (q.isEmpty || (r.peer?.name.toLowerCase().contains(q) ?? false)) && (!unreadOnly || r.unread > 0) && (!friendsOnly || r.peerIsFriend))
                .toList();
        final trips = friendsOnly
            ? const <ChatRoomModel>[]
            : rooms.trips.items.where((r) => (q.isEmpty || (r.lock != RoomLock.left && r.title.toLowerCase().contains(q))) && (!unreadOnly || r.unread > 0)).toList();
        final peopleState = rooms.people.state.value;
        final tripState = rooms.trips.state.value;

        final convMore = !groupsOnly && !friendsOnly && _ctrl.hasMoreConversations.value;
        final convBusy = _ctrl.conversationsLoading.value || _ctrl.loadingMoreConversations.value;
        final convFailed = convMore && _ctrl.moreConversationsFailed.value;
        final peopleMore = !groupsOnly && rooms.people.hasMore;
        final tripMore = !friendsOnly && rooms.trips.hasMore;
        final peopleFailed = rooms.people.moreFailed.value && peopleMore;
        final tripFailed = rooms.trips.moreFailed.value && tripMore;
        final peopleBusy = rooms.people.loadingMore.value;
        final tripBusy = rooms.trips.loadingMore.value;
        final moreFailed = convFailed || peopleFailed || tripFailed;
        void retry() {
          _autoPages = 0;
          if (convFailed) _ctrl.loadMoreConversations();
          if (peopleFailed) rooms.loadMore(RoomBucket.people);
          if (tripFailed) rooms.loadMore(RoomBucket.trips);
        }

        final short = convs.length + people.length + trips.length < _minFilteredForNoAutoFetch;
        final spent = _budgetSpent('${filter.name}|$q');
        final paused = short && spent && !moreFailed && (convMore || peopleMore || tripMore) && !(convMore && convBusy) && !peopleBusy && !tripBusy;
        if (short && !spent) {
          _want([
            if (convMore && !convFailed && !convBusy) _ctrl.loadMoreConversations,
            if (peopleMore && !peopleFailed && !peopleBusy) () => rooms.loadMore(RoomBucket.people),
            if (tripMore && !tripFailed && !tripBusy) () => rooms.loadMore(RoomBucket.trips),
          ]);
        }
        if (convs.isEmpty && people.isEmpty && trips.isEmpty) {
          final waiting = groupsOnly
              ? _waiting(tripState)
              : friendsOnly
                  ? _waiting(peopleState)
                  : (_ctrl.conversationsLoading.value || _waiting(peopleState) || _waiting(tripState));
          if (waiting) return _buildShimmer();
          final down = groupsOnly
              ? _down(tripState)
              : friendsOnly
                  ? _down(peopleState)
                  : (_down(peopleState) && _down(tripState) && _ctrl.visibleConversations.isEmpty);
          if (down && q.isEmpty) return _buildRoomsError(rooms, offline: (groupsOnly ? tripState : peopleState) == RoomsLoad.offline);
          if (convMore || peopleMore || tripMore) {
            if (moreFailed) return _buildMoreRow(retry);
            return paused ? _buildMoreRow(_showMore, label: PagingStrings.showMore) : _buildShimmer();
          }
          if (q.isNotEmpty) return _buildNoMatches();
          // Never say "no chats" while a list that feeds this filter did not load.
          final failed = [if (!friendsOnly) tripState, if (!groupsOnly) peopleState].where(_down).toList();
          if (failed.isNotEmpty) return _buildRoomsError(rooms, offline: failed.first == RoomsLoad.offline);
          final line = switch (filter) {
            ChatFilter.all => ChatsStrings.noChats,
            ChatFilter.unread => ChatsStrings.noUnread,
            ChatFilter.groups => ChatsStrings.noGroups,
            ChatFilter.friends => ChatsStrings.noFriendChats,
          };
          return _buildEmpty(line, () => Future.wait([_refresh(), rooms.load(RoomBucket.people), rooms.load(RoomBucket.trips), rooms.load(RoomBucket.requests)]));
        }
        final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        final entries = <(DateTime, Widget)>[
          for (var i = 0; i < people.length; i++) (people[i].lastMessageAt ?? epoch, KeyedSubtree(key: ValueKey('room_${people[i].roomId}'), child: SocialPersonRoomRow(room: people[i], index: i))),
          for (var i = 0; i < trips.length; i++) (trips[i].lastMessageAt ?? epoch, KeyedSubtree(key: ValueKey('trip_${trips[i].roomId}'), child: SocialTripRoomRow(room: trips[i], index: i, showTag: !groupsOnly))),
          for (final c in convs) (c.lastMessageAt, KeyedSubtree(key: ValueKey('conv_${c.id}'), child: _conversationCard(c))),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        final loadingMore = _ctrl.loadingMoreConversations.value || peopleBusy || tripBusy;
        final tail = loadingMore || moreFailed || paused;
        return RefreshIndicator(
          color: _tone.g2,
          backgroundColor: DesignColors.surface,
          onRefresh: () => Future.wait([_refresh(), rooms.load(RoomBucket.people), rooms.load(RoomBucket.trips), rooms.load(RoomBucket.requests)]),
          child: ListView.builder(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + DS.s(NewChatFab.height + 22) + AppInsets.bottomViewPadding(context)),
            itemCount: entries.length + (tail ? 1 : 0),
            itemBuilder: (_, i) {
              if (i >= entries.length) {
                if (loadingMore) return _buildLoadMoreSpinner();
                return moreFailed ? _buildRetryRow(retry) : _buildRetryRow(_showMore, label: PagingStrings.showMore);
              }
              return EntranceOnce(key: entries[i].$2.key, index: i < 6 ? i : 6, child: entries[i].$2);
            },
          ),
        );
      });

  Widget _buildRoomsError(RoomsController rooms, {required bool offline}) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          StateCard.error(
            title: offline ? SocialStrings.offline : SocialStrings.failed,
            actionLabel: SocialStrings.retry,
            onAction: () {
              _refresh();
              rooms.reloadAll();
            },
          ),
        ],
      );

  Widget _buildEmpty(String line, Future<void> Function() onRefresh) => RefreshIndicator(
        color: _tone.g2,
        backgroundColor: DesignColors.surface,
        onRefresh: onRefresh,
        child: ListView(key: const ValueKey('chats_empty'), physics: const AlwaysScrollableScrollPhysics(), children: [EmptySectionLine(line)]),
      );

  Widget _listingList() => Obx(() {
      final loading = _ctrl.conversationsLoading.value;
      final items = _ctrl.visibleConversations;
      final filtered = _filtered(items);
      final loadingMore = _ctrl.loadingMoreConversations.value;
      final hasMore = _ctrl.hasMoreConversations.value;
      final failed = hasMore && _ctrl.moreConversationsFailed.value;

      final short = filtered.length < _minFilteredForNoAutoFetch;
      final spent = _budgetSpent('|${_query.trim().toLowerCase()}');
      final idle = hasMore && !failed && !loading && !loadingMore;
      if (idle && short && !spent) _want([_ctrl.loadMoreConversations]);
      final paused = idle && short && spent;
      void retry() {
        _autoPages = 0;
        _ctrl.loadMoreConversations();
      }
      if (loading && items.isEmpty) return _buildShimmer();
      if (filtered.isEmpty) {
        if (hasMore) {
          if (failed) return _buildMoreRow(retry);
          return paused ? _buildMoreRow(_showMore, label: PagingStrings.showMore) : _buildShimmer();
        }
        return items.isEmpty ? _buildEmpty(ChatsStrings.noChats, _refresh) : _buildNoMatches();
      }

      return RefreshIndicator(
        color: _tone.g2,
        backgroundColor: DesignColors.surface,
        onRefresh: _refresh,
        child: ListView.builder(
          controller: _scrollCtrl,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
          itemCount: filtered.length + (loadingMore || failed || paused ? 1 : 0),
          itemBuilder: (_, i) {
            if (i >= filtered.length) {
              if (loadingMore) return _buildLoadMoreSpinner();
              return failed ? _buildRetryRow(retry) : _buildRetryRow(_showMore, label: PagingStrings.showMore);
            }
            return EntranceOnce(
              key: ValueKey(filtered[i].id),
              index: i < 6 ? i : 6,
              child: _conversationCard(filtered[i]),
            );
          },
        ),
      );
      });

  Widget _buildSearchBox() {
    return SearchPill(
      tone: _tone,
      value: '',
      buttonArt: '',
      inline: true,
      margin: EdgeInsets.fromLTRB(DS.s(14), DS.gv(4), DS.s(14), DS.gv(14)),
      buttonChild: Icon(Icons.search_rounded, size: DS.s(24), color: DesignColors.onPrimary),
      field: TextField(
        controller: _searchCtrl,
        inputFormatters: noEmojiInputFormatters,
        onChanged: (v) => setState(() => _query = v),
        cursorColor: _tone.g2,
        style: Ink3D.text(16, FontWeight.w400, Ink3D.body, letterSpacing: 0),
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          contentPadding: EdgeInsets.symmetric(vertical: DS.s(10)),
          hintText: ChatsStrings.searchHint,
          hintStyle: Ink3D.text(16, FontWeight.w400, Ink3D.hint, letterSpacing: 0),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }

  Widget _conversationCard(ConversationModel c) {
    final statusLabel = c.isActive
        ? null
        : switch (c.status) {
            'ListingInactive' => 'Listing inactive',
            'ListingRemoved' => 'Listing removed',
            'Blocked' => 'Blocked',
            _ => 'Unavailable',
          };
    final kindLabel = ListingKindVisuals.labelOf(c.listingType);
    final place = '${c.listingTitle}${c.area != null && c.area!.isNotEmpty ? ' · ${c.area}' : ''}';
    final tone = ChatLook3D.toneFor(c.listingType);
    return SocialChatCard(
      leading: BuddyAvatar(initial: ChatLook3D.initialOf(c.otherPartyName), seed: c.otherPartyId, photoUrl: c.otherPartyPhotoUrl),
      title: c.otherPartyName,
      tag: statusLabel == null ? kindLabel : '$kindLabel · ${statusLabel.toUpperCase()}',
      tagColor: tone.g2,
      meta: place,
      preview: c.lastMessagePreview ?? ChatStrings.sayHi,
      at: c.lastMessageAt,
      unread: c.unreadCount,
      dimmed: !c.isActive,
      onTap: () => _openConversation(c),
    );
  }

  Widget _buildLoadMoreSpinner() => Padding(
    padding: EdgeInsets.only(top: DS.s(26), bottom: DS.s(16)),
    child: Center(
      child: SizedBox(
        width: DS.s(24),
        height: DS.s(24),
        child: CircularProgressIndicator(strokeWidth: DS.s(3), color: _tone.g2, backgroundColor: _tone.haloBase.withValues(alpha: Alpha.soft)),
      ),
    ),
  );

  Widget _buildRetryRow(VoidCallback onTap, {String label = PagingStrings.loadMoreFailed}) => Padding(
        padding: DS.gapInsets(t: 4),
        child: Center(child: TextLink(label: label, tone: KitTone.brand, onTap: onTap)),
      );

  // Nothing matches yet and pages remain: only the link (retry, or "Show more"), never a "no matches" claim.
  Widget _buildMoreRow(VoidCallback onTap, {String label = PagingStrings.loadMoreFailed}) => ListView(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [Gap.v(24), _buildRetryRow(onTap, label: label)],
      );

  Widget _buildNoMatches() => ListView(
    physics: const NeverScrollableScrollPhysics(),
    children: [
      ChatStateCard3D(tone: _tone, art: ListingArt.compass, title: 'No matches for "$_query"'),
    ],
  );

  Widget _buildShimmer() => ListView.builder(
    physics: const NeverScrollableScrollPhysics(),
    itemCount: 6,
    itemBuilder: (_, i) => const SocialChatCardSkeleton(),
  );
}
