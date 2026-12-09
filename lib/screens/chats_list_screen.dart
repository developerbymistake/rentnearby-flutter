import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/paging_strings.dart';
import '../config/shell_kind.dart';
import '../controllers/auth_controller.dart';
import '../features/social/c/chat/chat_criteria.dart';
import '../features/social/c/chat/chat_local_filter.dart';
import '../features/social/c/chat/chats_inbox_widgets.dart';
import '../features/social/c/chat/chats_strings.dart';
import '../features/social/c/chat/dm_room_screen.dart' show ChatConnectionStrip;
import '../features/social/c/chat/models/chat_models.dart';
import '../features/social/c/chat/official/official_chat_controller.dart';
import '../features/social/c/chat/official/official_chat_row.dart';
import '../features/social/c/chat/rooms_controller.dart';
import '../features/social/c/chat/social_room_rows.dart';
import '../features/social/c/social_bindings_c.dart';
import '../features/social/c/widgets/icon_title_header.dart';
import '../features/friends/screens/new_chat_screen.dart';
import '../features/social/shared/social_strings.dart';
import '../utils/input_formatters.dart';
import '../widgets/empty_section_line.dart';

class ChatsListScreen extends StatefulWidget {
  const ChatsListScreen({super.key, this.asTab = false});

  /// The traveller's Chats tab root: no back button, the list ends above the bottom bar.
  final bool asTab;

  @override
  State<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends State<ChatsListScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  late final AnimationController _searchAnim =
      AnimationController(duration: const Duration(milliseconds: 400), vsync: this);
  late final Animation<double> _searchSize = CurvedAnimation(parent: _searchAnim, curve: Curves.fastOutSlowIn);
  String _query = '';
  bool _searchOpen = false;
  ChatFilter _filter = ChatFilter.all;
  // The chip and search the lists were last asked for; while it lags behind the typed text the bones show.
  ChatCriteria _applied = ChatCriteria.none;
  Timer? _debounce;
  static const _typingPause = Duration(milliseconds: 400);
  final _stale = false.obs;
  final _workers = <Worker>[];
  bool _syncQueued = false;

  RoomsController? get _rooms => _socialRooms();

  OfficialChatController? get _official =>
      _rooms == null ? null : OfficialChatController.maybe;

  static RoomsController? _socialRooms() {
    if (!Get.isRegistered<AuthController>()) return null;
    final auth = Get.find<AuthController>();
    if (auth.shellKind.value != ShellKind.seeker || !auth.canUseTravellerFeatures) return null;
    // The tab root outlives the session teardown: never put the rooms back while it runs.
    if (auth.cleaningUp.value || auth.user.value == null) return RoomsController.maybe;
    SocialBindingsC.ensure();
    return RoomsController.maybe;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rooms?.dropCriteria();
    _openLists();
    _bindStale();
    if (widget.asTab && Get.isRegistered<AuthController>()) {
      _workers.add(ever<int>(Get.find<AuthController>().tabIndex, (i) {
        if (i == AppTabs.chats) {
          _rooms?.reloadForOpen();
            unawaited(_official?.load());
          } else {
          _closeSearchNow();
        }
      }));
    }
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200) _loadNext();
    });
  }

  // The saved first pages paint at once; the network refreshes them behind the list.
  void _openLists() {
    final rooms = _rooms;
    unawaited(rooms?.hydrate());
    rooms?.reloadForOpen();
    unawaited(_official?.load());
  }

  void _bindStale() {
    final rooms = _rooms;
    void sync() => _stale.value = rooms?.refreshFailed.value ?? false;
    if (rooms != null) _workers.add(ever<bool>(rooms.refreshFailed, (_) => sync()));
    sync();
  }

  void _retryStale() {
    _rooms?.reloadAll();
  }

  ChatCriteria get _wanted => ChatCriteria(
        unread: _filter == ChatFilter.unread,
        friends: _filter == ChatFilter.friends,
        q: _query.trim(),
      );

  bool get _withPeople => _filter != ChatFilter.groups;

  bool get _withTrips => _filter != ChatFilter.friends;

  void _apply() {
    _debounce?.cancel();
    if (!mounted) return;
    final next = _wanted;
    setState(() => _applied = next);
    _pushCriteria(next);
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
  }

  // A chip alone is answered from the loaded rows; only a source with more pages (or a text search) asks the server.
  void _pushCriteria(ChatCriteria next) {
    final rooms = _rooms;
    final chipOnly = next.q.isEmpty;
    rooms?.setCriteria(next, {
      if (_withPeople && (!chipOnly || rooms.people.hasMore)) RoomBucket.people,
      if (_withTrips && (!chipOnly || rooms.trips.hasMore)) RoomBucket.trips,
    });
  }

  // A chip is on, rows were loaded after it was tapped and a source turned out to have more pages.
  bool _serverGap() {
    if (_applied.isNone || _applied.q.isNotEmpty) return false;
    final rooms = _rooms;
    if (rooms == null) return false;
    return (_withPeople && rooms.people.hasMore && !rooms.asks(RoomBucket.people)) ||
        (_withTrips && rooms.trips.hasMore && !rooms.asks(RoomBucket.trips));
  }

  void _queueServerSync() {
    if (_syncQueued) return;
    _syncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncQueued = false;
      if (mounted && _serverGap()) _pushCriteria(_applied);
    });
  }

  // The list a source shows: the server answer once it is in, else the plain list (filtered locally by the chip).
  RoomsList _source(RoomsController rooms, String bucket) {
    final found = bucket == RoomBucket.trips ? rooms.foundTrips : rooms.foundPeople;
    if (_applied.q.isNotEmpty) return found;
    if (!_applied.isNone && rooms.asks(bucket) && found.state.value == RoomsLoad.ready) return found;
    return rooms.listOf(bucket);
  }

  void _onQuery(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    if (_wanted == _applied) return;
    if (_query.trim().isEmpty) {
      _apply();
    } else {
      _debounce = Timer(_typingPause, _apply);
    }
  }

  void _onFilter(ChatFilter f) {
    if (f == _filter) return;
    _filter = f;
    _apply();
  }

  // The next 20 of every source the chip shows; a failed page waits for its retry tap.
  void _loadNext() {
    final rooms = _rooms;
    if (rooms == null) return;
    for (final bucket in [if (_withPeople) RoomBucket.people, if (_withTrips) RoomBucket.trips]) {
      final list = _source(rooms, bucket);
      if (list.moreFailed.value) continue;
      identical(list, rooms.listOf(bucket)) ? rooms.loadMore(bucket) : rooms.loadMoreFound(bucket);
    }
  }

  bool get _shown => !widget.asTab || !Get.isRegistered<AuthController>() || Get.find<AuthController>().tabIndex.value == AppTabs.chats;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _shown) {
      _rooms?.reloadForOpen();
      unawaited(_official?.load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    _rooms?.dropCriteria();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    _searchAnim.dispose();
    super.dispose();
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
      if (_wanted != _applied) _apply();
    }
  }

  // Leaving the Chats tab (back included) drops an open search, as leaving the old pushed page did.
  void _closeSearchNow() {
    if (!mounted || !_searchOpen) return;
    setState(() {
      _searchOpen = false;
      _query = '';
    });
    _searchAnim.value = 0;
    _searchCtrl.clear();
    if (_wanted != _applied) _apply();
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
                onBack: widget.asTab ? null : () => Get.back(),
                trailing: _headerActions(),
              ),
              ChatConnectionStrip(stalled: _stale, onRetry: _retryStale, topGap: 4),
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
      !_waiting(rooms.people.state.value) && !_waiting(rooms.trips.state.value);

  Widget _fab(RoomsController rooms) => Obx(() {
        final ready = _listReady(rooms);
        if (_searchOpen || !ready) return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
        return Positioned(
          right: DS.s(20),
          bottom: widget.asTab ? OverlayInsets.pillBottom(context) : DS.s(22) + AppInsets.bottomViewPadding(context),
          child: NewChatFab(onTap: _openNewChat),
        );
      });

  Widget _chips(RoomsController rooms) => Obx(() {
        final u = rooms.unread.value;
        return ChatFilterChips(
          selected: _filter,
          unread: u.people + u.trips + u.official,
      onTap: _onFilter,
        );
      });

  Widget _body() {
    final rooms = _rooms;
    return rooms == null ? _buildEmpty(ChatsStrings.noChats, () async {}) : _inbox(rooms);
  }

  static bool _waiting(RoomsLoad s) => s == RoomsLoad.loading || s == RoomsLoad.idle;

  static bool _down(RoomsLoad s) => s == RoomsLoad.failed || s == RoomsLoad.offline;

  // Plan and people rooms. A shell without rooms has nothing to list (see _body).
  // A chip is answered from the loaded rows at once and the server answer replaces them; the list is never blanked.
  Widget _inbox(RoomsController rooms) => Obx(() {
        final filter = _filter;
        final groupsOnly = filter == ChatFilter.groups;
        final searching = !_applied.isNone;
        final pending = _wanted != _applied;
        final peopleList = !_withPeople ? null : _source(rooms, RoomBucket.people);
        final tripList = !_withTrips ? null : _source(rooms, RoomBucket.trips);
        List<ChatRoomModel> rowsOf(RoomsList? l, String bucket) {
          if (l == null) return const [];
          final plain = identical(l, rooms.listOf(bucket));
          return plain && searching ? ChatLocalFilter.rooms(l.items, _applied) : l.items.toList();
        }

        final people = rowsOf(peopleList, RoomBucket.people);
        final trips = rowsOf(tripList, RoomBucket.trips);
        final lists = [?peopleList, ?tripList];


        final states = [for (final l in lists) l.state.value];
        final hasMore = lists.any((l) => l.hasMore);
        final failedPages = [for (final l in lists) if (l.hasMore && l.moreFailed.value) l];
        // A filtered source whose first page failed while others answered is a failed page too.
        final downLists = [for (final l in lists) if (searching && _down(l.state.value)) l];
        final moreFailed = failedPages.isNotEmpty || downLists.isNotEmpty;
        final loadingMore = [for (final l in lists) l.loadingMore.value].contains(true);
        bool isPlain(RoomsList l) => identical(l, rooms.listOf(l.bucket));
        void retry() {
          for (final l in downLists) {
            rooms.load(l.bucket);
          }
          for (final l in failedPages) {
            isPlain(l) ? rooms.loadMore(l.bucket) : rooms.loadMoreFound(l.bucket);
          }
        }

        Future<void> refresh() => Future.wait([rooms.load(RoomBucket.people), rooms.load(RoomBucket.trips), rooms.load(RoomBucket.requests),
      ?_official?.load(),
    ]);

    final latest = _official?.latest;
    final officialShown =
        _official != null &&
        _applied.q.isEmpty &&
        (filter == ChatFilter.all ||
            (filter == ChatFilter.unread && rooms.unread.value.official > 0));
    final official = officialShown
        ? OfficialChatRow(latest: latest, unread: rooms.unread.value.official)
        : null;

        if (_serverGap()) _queueServerSync();
        // Unread only in Requests: say so, so a badge never meets a list with nothing unread.
        final shownUnread = people.any((r) => r.unread > 0) || trips.any((r) => r.unread > 0);
        final requestsUnread = shownUnread || _applied.q.isNotEmpty || !(filter == ChatFilter.all || filter == ChatFilter.unread) ? 0 : rooms.unread.value.requests;
        final banner = requestsUnread > 0 ? ChatUnreadBanner(label: ChatsStrings.unreadInRequests(requestsUnread), onTap: () => Get.toNamed(AppRoutes.chatRequests)) : null;

        if (people.isEmpty && trips.isEmpty) {
          if (pending || states.any(_waiting) || lists.any((l) => l.revalidating.value)) return _buildShimmer(head: official);
          // Never say "no chats" while a list that feeds this filter did not load.
          final down = states.where(_down).toList();
          if (down.isNotEmpty) return _buildRoomsError(rooms, offline: down.isNotEmpty && down.first == RoomsLoad.offline,
          head: official,
        );
          // The server still holds more: never an empty line yet.
          if (hasMore) return moreFailed ? _buildMoreRow(retry, head: official) : _buildShimmer(head: official);
          if (_applied.q.isNotEmpty) return _buildNoMatches();
      if (official != null)
        return _buildOfficialOnly(official, refresh, banner: banner);
          final line = switch (filter) {
            ChatFilter.all => ChatsStrings.noChats,
            ChatFilter.unread => ChatsStrings.noUnread,
            ChatFilter.groups => ChatsStrings.noGroups,
            ChatFilter.friends => ChatsStrings.noFriendChats,
          };
          return _buildEmpty(line, refresh, banner: banner);
        }
        if (pending) return _buildShimmer(head: official);
        final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        final entries = <(DateTime, Widget)>[
          for (var i = 0; i < people.length; i++) (people[i].lastMessageAt ?? epoch, KeyedSubtree(key: ValueKey('room_${people[i].roomId}'), child: SocialPersonRoomRow(room: people[i], index: i))),
          for (var i = 0; i < trips.length; i++) (trips[i].lastMessageAt ?? epoch, KeyedSubtree(key: ValueKey('trip_${trips[i].roomId}'), child: SocialTripRoomRow(room: trips[i], index: i, showTag: !groupsOnly))),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        final tail = loadingMore || moreFailed;
        final fab = DS.s(NewChatFab.height + 22);
        final heads = [?official, ?banner];
    final head = heads.length;
        return RefreshIndicator(
          color: _tone.g2,
          backgroundColor: DesignColors.surface,
          onRefresh: refresh,
          child: ListView.builder(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + fab + _bottomInset(context)),
            itemCount: head + entries.length + (tail ? 1 : 0),
            itemBuilder: (_, i) {
              if (i < head) return heads[i];
              final n = i - head;
              if (n >= entries.length) return loadingMore ? _buildLoadMoreSpinner() : _buildRetryRow(retry);
              return EntranceOnce(key: entries[n].$2.key, index: n < 6 ? n : 6, child: entries[n].$2);
            },
          ),
        );
      });

  // A tab sits above the bottom bar: the dock inset replaces the system inset.
  double _bottomInset(BuildContext context) => widget.asTab ? OverlayInsets.dock(context) : AppInsets.bottomViewPadding(context);

  Widget _buildRoomsError(RoomsController? rooms, {required bool offline,
    Widget? head,
  }) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
      ?head,
      StateCard.error(
            title: offline ? SocialStrings.offline : SocialStrings.failed,
            actionLabel: SocialStrings.retry,
            onAction: () {
              rooms?.reloadAll();
            },
          ),
        ],
  );

  // The pinned Bakhli chat is the whole list: no "No chats yet." line.
  Widget _buildOfficialOnly(
    Widget official,
    Future<void> Function() onRefresh, {
    Widget? banner,
  }) => RefreshIndicator(
    color: _tone.g2,
    backgroundColor: DesignColors.surface,
    onRefresh: onRefresh,
    child: ListView(
      key: const ValueKey('chats_official_only'),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [official, ?banner],
    ),
  );

  Widget _buildEmpty(String line, Future<void> Function() onRefresh, {Widget? banner}) => RefreshIndicator(
        color: _tone.g2,
        backgroundColor: DesignColors.surface,
        onRefresh: onRefresh,
        child: ListView(
          key: const ValueKey('chats_empty'),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [?banner, EmptySectionLine(line)],
        ),
      );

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
        onChanged: _onQuery,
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

  Widget _buildRetryRow(VoidCallback onTap) => Padding(
        padding: DS.gapInsets(t: 4),
        child: Center(child: TextLink(label: PagingStrings.loadMoreFailed, tone: KitTone.brand, onTap: onTap)),
      );

  // Nothing loaded matches and a next page failed: only the retry link, never a "no matches" claim.
  Widget _buildMoreRow(VoidCallback onTap, {Widget? head}) => ListView(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [?head, Gap.v(24), _buildRetryRow(onTap)],
      );

  Widget _buildNoMatches() => ListView(
    physics: const NeverScrollableScrollPhysics(),
    children: [
      ChatStateCard3D(tone: _tone, art: ListingArt.compass, title: 'No matches for "$_query"'),
    ],
  );

  Widget _buildShimmer({Widget? head}) => ListView.builder(
    physics: const NeverScrollableScrollPhysics(),
    itemCount: 6 + (head == null ? 0 : 1),
    itemBuilder: (_, i) =>
        head != null && i == 0 ? head : const SocialChatCardSkeleton(),
  );
}
