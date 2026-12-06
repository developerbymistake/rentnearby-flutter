import 'dart:async';
import 'package:get/get.dart';
import '../features/social/c/chat/chat_criteria.dart';
import '../features/social/c/chat/sync/chat_list_cache.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';
import '../models/question_template_model.dart';
import '../services/api_service.dart';
import '../utils/app_toast.dart';
import '../utils/dio_error_mapper.dart';
import '../utils/keyset_page.dart';
import '../utils/quick_get.dart';

class ChatController extends GetxController {
  final conversations = <ConversationModel>[].obs;
  final conversationsLoading = false.obs;
  // Separate from conversationsLoading (which gates the initial-load shimmer) — this is for
  // the scroll-triggered "load next page" spinner at the bottom of an already-populated list.
  final loadingMoreConversations = false.obs;
  final hasMoreConversations = false.obs;
  // A failed next page is only asked again by a retry or a reload, never by the list itself.
  final moreConversationsFailed = false.obs;
  // The first page did not load: the list says so instead of "No chats yet.".
  final conversationsFailed = false.obs;
  // A refresh failed while an older list stays on screen.
  final refreshFailed = false.obs;
  bool _convRefreshFailed = false;
  bool _foundRefreshFailed = false;
  DateTime? _convStartedAt;
  ChatListCache? cacheOverride;

  // The server's answer to the Chats chip / search; `conversations` stays whole for its other readers.
  final found = <ConversationModel>[].obs;
  final foundLoading = false.obs;
  final foundLoadingMore = false.obs;
  final foundHasMore = false.obs;
  final foundFailed = false.obs;
  final foundMoreFailed = false.obs;
  ChatCriteria criteria = ChatCriteria.none;
  String? _foundCursor;
  int _foundGen = 0;

  ChatListCache get _store => cacheOverride ?? ChatListCache.instance;

  void _syncFailed() => refreshFailed.value = _convRefreshFailed || _foundRefreshFailed;

  /// Paints the last saved first page at once; a list the network already answered is left alone.
  Future<void> hydrateConversations() async {
    try {
      final data = await _store.loadConversations();
      if (data == null || conversations.isNotEmpty || _convStartedAt != null && !conversationsLoading.value) return;
      final page = KeysetPage.parse(data, ConversationModel.fromJson);
      if (conversations.isNotEmpty) return;
      _noteEnquiryOnly(page.items);
      conversations.value = page.items;
      _convCursor = page.nextCursor;
      hasMoreConversations.value = page.hasMoreAfter(_conversationsPageSize);
    } catch (_) {}
  }

  /// Not asked again when it was asked for within [maxAge].
  Future<void> loadConversationsIfStale({Duration maxAge = const Duration(seconds: 5)}) {
    final at = _convStartedAt;
    if (at != null && !conversationsFailed.value && DateTime.now().difference(at) < maxAge) return Future.value();
    return loadConversations();
  }

  static const _conversationsPageSize = 20;
  String? _convCursor;
  int _convGen = 0;

  // Server-authoritative total unread across ALL conversations (drives the Home header badge).
  // Never derived by summing the loaded `conversations` list — that list is paginated
  // (page size 20), so a local sum silently under-counts whenever an unread conversation
  // sits beyond the loaded pages. Instead the total is anchored to GET /chat/unread-count
  // at every drift-prone moment (app start, app resume, hub reconnect) and adjusted in
  // between only by paths that know an exact per-conversation delta (mark-read, live
  // UnreadCountChanged pushes).
  final unreadCount = 0.obs;

  // Race guards for fetchUnreadCount(): only the newest in-flight fetch may apply its
  // result (sequence number), and a precise delta landing while a fetch is in flight
  // schedules one follow-up fetch — the server total was computed concurrently, so it may
  // or may not already include that delta's change depending on request ordering.
  int _unreadFetchSeq = 0;
  bool _unreadFetchInFlight = false;
  bool _unreadDeltaDuringFetch = false;

  final questionTemplates = <QuestionTemplateModel>[].obs;
  bool _templatesLoaded = false;

  // Broadcast points for ChatHubService — any currently-open conversation
  // screen listens to these via its own ever() worker, filtering by
  // conversationId, without needing a direct dependency on the hub service.
  final incomingMessage = Rxn<MessageModel>();
  final messageUpdated = Rxn<MessageModel>();
  final readEvent = Rxn<Map<String, dynamic>>();
  final conversationStatusChanged = Rxn<Map<String, dynamic>>();
  // Bumped (to the current instant, always a fresh value so ever() reliably refires) every
  // time ChatHubService's connection comes back from a drop — a currently-open conversation
  // screen uses this to fetch anything it missed while offline via getMessages(after: ...).
  final hubReconnected = Rxn<DateTime>();

  @override
  void onClose() {
    _convGen++;
    _foundGen++;
    super.onClose();
  }

  @override
  void onInit() {
    super.onInit();
    // App-start anchor — makes the badge exact before (and independent of) the first
    // conversations-list load, which only ever covers page 1.
    fetchUnreadCount();
  }

  // Anchors unreadCount to the server's total (GET /chat/unread-count — a single cheap SUM
  // across every conversation the user is in). Call sites: onInit (app start), app resume
  // (main_screen.dart), hub reconnect (chat_hub_service.dart — pushes missed while
  // disconnected are the one drift source the delta paths can't cover), and
  // applyUnreadCountChanged's not-loaded branch (no precise delta is knowable there).
  Future<void> fetchUnreadCount() async {
    final seq = ++_unreadFetchSeq;
    _unreadFetchInFlight = true;
    _unreadDeltaDuringFetch = false;
    try {
      final res = await ApiService.get('/chat/unread-count', params: {'chatOnly': true});
      final total = (res['data']?['count'] as num?)?.toInt() ?? 0;
      if (seq != _unreadFetchSeq) return; // superseded by a newer fetch — let that one win
      unreadCount.value = total;
      if (_unreadDeltaDuringFetch) {
        // A delta landed mid-flight; the total above may predate it. Re-anchor once so the
        // value converges instead of a stale server snapshot silently clobbering the delta.
        _unreadDeltaDuringFetch = false;
        unawaited(fetchUnreadCount());
      }
    } catch (_) {
      // Best-effort — the badge keeps its last-known value (deltas still apply on top),
      // and the next sync point re-anchors it.
    } finally {
      if (seq == _unreadFetchSeq) _unreadFetchInFlight = false;
    }
  }

  // Stay enquiry conversations with no real chat message stay out of Chats and the badge.
  final _enquiryOnlyIds = <String>{};

  List<ConversationModel> get visibleConversations =>
      conversations.where((c) => !_enquiryOnlyIds.contains(c.id)).toList();

  static const _realChatTypes = {'text', 'quick_reply', 'contact_request', 'contact_response', 'schedule_proposal', 'schedule_response'};

  void _noteEnquiryOnly(Iterable<ConversationModel> items) {
    for (final c in items) {
      if (c.enquiryOnly) {
        _enquiryOnlyIds.add(c.id);
      } else {
        _enquiryOnlyIds.remove(c.id);
      }
    }
  }

  // The only way the total moves between server anchors — callers must pass an EXACT
  // per-conversation delta (old row count vs new), never a guess.
  void _applyUnreadDelta(int delta) {
    if (delta == 0) return;
    final next = unreadCount.value + delta;
    unreadCount.value = next < 0 ? 0 : next;
    if (_unreadFetchInFlight) _unreadDeltaDuringFetch = true;
  }

  List<ConversationModel> get visibleFound => found.where((c) => !_enquiryOnlyIds.contains(c.id)).toList();

  void setCriteria(ChatCriteria next) {
    criteria = next;
    _foundGen++;
    _foundCursor = null;
    _foundRefreshFailed = false;
    _syncFailed();
    found.clear();
    foundHasMore.value = false;
    foundFailed.value = false;
    foundLoading.value = false;
    foundLoadingMore.value = false;
    foundMoreFailed.value = false;
    if (!next.isNone) unawaited(loadFound());
  }

  // The page closes: no more silent reloads. No list is touched, the widgets are going away.
  void dropCriteria() {
    criteria = ChatCriteria.none;
    _foundGen++;
  }

  Map<String, dynamic> get _foundParams => {
        'chatsOnly': true,
        if (criteria.unread) 'unread': true,
        if (criteria.q.isNotEmpty) 'q': criteria.q,
      };

  Future<void> loadFound() async {
    if (criteria.isNone) return;
    final gen = ++_foundGen;
    foundLoading.value = true;
    foundLoadingMore.value = false;
    foundFailed.value = false;
    try {
      final res = await quickGet('/chat/conversations', params: {'offset': 0, 'limit': _conversationsPageSize, ..._foundParams});
      final page = KeysetPage.parse(res['data'], ConversationModel.fromJson);
      if (gen != _foundGen) return;
      _noteEnquiryOnly(page.items);
      found.value = page.items;
      _foundCursor = page.nextCursor;
      foundHasMore.value = page.hasMoreAfter(_conversationsPageSize);
      foundMoreFailed.value = false;
      _foundRefreshFailed = false;
      _syncFailed();
    } catch (_) {
      if (gen == _foundGen && found.isEmpty) foundFailed.value = true;
      if (gen == _foundGen) {
        _foundRefreshFailed = criteria.q.isEmpty;
        _syncFailed();
      }
    } finally {
      if (gen == _foundGen) foundLoading.value = false;
    }
  }

  Future<void> loadMoreFound() async {
    if (foundLoading.value || foundLoadingMore.value || !foundHasMore.value) return;
    foundLoadingMore.value = true;
    foundMoreFailed.value = false;
    final gen = _foundGen;
    final sent = _foundCursor;
    try {
      final res = await ApiService.get('/chat/conversations', params: {
        ...KeysetPage.nextParams(cursor: sent, loaded: found.length, limit: _conversationsPageSize),
        ..._foundParams,
      });
      final page = KeysetPage.parse(res['data'], ConversationModel.fromJson);
      if (gen != _foundGen) return;
      _noteEnquiryOnly(page.items);
      final fresh = KeysetPage.appendNew(found, page.items, (c) => c.id);
      found.addAll(fresh);
      _foundCursor = page.nextCursor;
      foundHasMore.value = page.hasMoreAfter(_conversationsPageSize) && (fresh.isNotEmpty || page.nextCursor != sent);
    } catch (_) {
      if (gen == _foundGen) foundMoreFailed.value = true;
    } finally {
      if (gen == _foundGen) foundLoadingMore.value = false;
    }
  }

  static ConversationModel _copy(ConversationModel c,
          {String? status, bool? isBlockedByMe, DateTime? lastMessageAt, String? lastMessagePreview, int? unreadCount}) =>
      ConversationModel(
        id: c.id, listingType: c.listingType, listingId: c.listingId,
        listingTitle: c.listingTitle, area: c.area, listingThumbnailUrl: c.listingThumbnailUrl,
        stayTypeId: c.stayTypeId,
        otherPartyId: c.otherPartyId, otherPartyName: c.otherPartyName, otherPartyPhotoUrl: c.otherPartyPhotoUrl,
        isOwner: c.isOwner, status: status ?? c.status, isBlockedByMe: isBlockedByMe ?? c.isBlockedByMe,
        lastMessageAt: lastMessageAt ?? c.lastMessageAt,
        lastMessagePreview: lastMessagePreview ?? c.lastMessagePreview, unreadCount: unreadCount ?? c.unreadCount,
      );

  // The same live change on the filtered list; false when the row is not in it.
  bool _patchFound(String id, ConversationModel Function(ConversationModel) change) {
    final i = found.indexWhere((c) => c.id == id);
    if (i < 0) return false;
    final next = change(found[i]);
    // A read chat leaves the Unread chip's answer; an emptied list with more behind it asks the server again.
    if (criteria.unread && next.unreadCount == 0 && found[i].unreadCount > 0) {
      found.removeAt(i);
      if (found.isEmpty && foundHasMore.value) unawaited(loadFound());
      return true;
    }
    found[i] = next;
    found.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    return true;
  }

  Future<void> loadConversations({bool forceRefresh = false}) async {
    if (!criteria.isNone) unawaited(loadFound());
    if (conversationsLoading.value) return;
    conversationsLoading.value = true;
    _convStartedAt = DateTime.now();
    final gen = ++_convGen;
    final uid = _store.currentUid;
    try {
      final res = await quickGet('/chat/conversations', params: {'offset': 0, 'limit': _conversationsPageSize, 'chatsOnly': true});
      final page = KeysetPage.parse(res['data'], ConversationModel.fromJson);
      if (gen != _convGen || uid != _store.currentUid) return;
      final items = page.items;
      _noteEnquiryOnly(items);
      conversations.value = items;
      _convCursor = page.nextCursor;
      hasMoreConversations.value = page.hasMoreAfter(_conversationsPageSize);
      moreConversationsFailed.value = false;
      conversationsFailed.value = false;
      _convRefreshFailed = false;
      _syncFailed();
      final data = res['data'];
      if (data is Map<String, dynamic>) unawaited(_store.saveConversations(data, uid: uid).catchError((Object _) {}));
      // Deliberately does NOT touch unreadCount — this page-1 load sees at most 20
      // conversations, and summing a partial list is exactly the under-count
      // fetchUnreadCount() exists to prevent.
    } catch (_) {
      if (gen == _convGen && conversations.isEmpty) conversationsFailed.value = true;
      if (gen == _convGen) {
        _convRefreshFailed = conversations.isNotEmpty;
        _syncFailed();
      }
    } finally {
      conversationsLoading.value = false;
    }
  }

  // Re-fetches page 1 through however many conversations were already loaded, in one call
  // (server already supports an arbitrary limit up to 100), instead of always resetting to a
  // single fresh 20-item page 1 like loadConversations() does. Used specifically for a
  // SignalR reconnect — the old behavior silently snapped a scrolled-down Chats list back to
  // the top on every brief network blip, discarding everything past page 1.
  Future<void> reloadPreservingPages() async {
    if (!criteria.isNone) unawaited(loadFound());
    if (conversationsLoading.value) return;
    // Clamped to 100 to match the server's own Math.Clamp(limit, 1, 100) — beyond that,
    // comparing items.length >= targetCount below would never be true even when there
    // genuinely is more, since the server silently caps its response regardless of what
    // limit was requested.
    final targetCount = conversations.length < _conversationsPageSize
        ? _conversationsPageSize
        : conversations.length.clamp(_conversationsPageSize, 100);
    conversationsLoading.value = true;
    final gen = ++_convGen;
    try {
      final res = await ApiService.get('/chat/conversations',
          params: {'offset': 0, 'limit': targetCount, 'chatsOnly': true});
      final page = KeysetPage.parse(res['data'], ConversationModel.fromJson);
      if (gen != _convGen) return;
      final items = page.items;
      _noteEnquiryOnly(items);
      conversations.value = items;
      _convCursor = page.nextCursor;
      hasMoreConversations.value = page.hasMoreAfter(targetCount);
      moreConversationsFailed.value = false;
      conversationsFailed.value = false;
      // No unreadCount recompute here either — the reconnect path that calls this also
      // calls fetchUnreadCount(), which anchors the total properly.
    } catch (_) {
    } finally {
      conversationsLoading.value = false;
    }
  }

  // Appends the page after the last loaded row (keyset cursor), so a chat that moved to the top meanwhile is never repeated.
  Future<void> loadMoreConversations() async {
    if (conversationsLoading.value || loadingMoreConversations.value || !hasMoreConversations.value) return;
    loadingMoreConversations.value = true;
    moreConversationsFailed.value = false;
    final gen = _convGen;
    final sent = _convCursor;
    try {
      final res = await ApiService.get('/chat/conversations', params: {
        ...KeysetPage.nextParams(cursor: sent, loaded: conversations.length, limit: _conversationsPageSize),
        'chatsOnly': true,
      });
      final page = KeysetPage.parse(res['data'], ConversationModel.fromJson);
      if (gen != _convGen) return;
      _noteEnquiryOnly(page.items);
      final fresh = KeysetPage.appendNew(conversations, page.items, (c) => c.id);
      conversations.addAll(fresh);
      _convCursor = page.nextCursor;
      // A page that moves neither the cursor nor the list ends it.
      hasMoreConversations.value = page.hasMoreAfter(_conversationsPageSize) && (fresh.isNotEmpty || page.nextCursor != sent);
    } catch (_) {
      if (gen == _convGen) moreConversationsFailed.value = true;
    } finally {
      loadingMoreConversations.value = false;
    }
  }

  Future<List<QuestionTemplateModel>> loadQuestionTemplates({bool forceRefresh = false}) async {
    if (_templatesLoaded && !forceRefresh) return questionTemplates;
    try {
      final res = await ApiService.get('/chat/question-templates');
      final items = (res['data'] as List)
          .map((e) => QuestionTemplateModel.fromJson(e as Map<String, dynamic>))
          .where((t) => t.isActive)
          .toList();
      questionTemplates.value = items;
      _templatesLoaded = true;
    } catch (_) {}
    return questionTemplates;
  }

  Future<void> markRead(String conversationId) async {
    final index = conversations.indexWhere((c) => c.id == conversationId);
    final row = index != -1 ? conversations[index] : found.firstWhereOrNull((c) => c.id == conversationId);
    if (row != null && row.unreadCount > 0) {
      // Optimistic: the badge and the row drop the moment the thread opens, not after the round-trip.
      if (index != -1) conversations[index] = _copy(row, unreadCount: 0);
      _patchFound(conversationId, (c) => _copy(c, unreadCount: 0));
      // Exact delta: the row held `row.unreadCount` and was just zeroed; the server's UnreadCountChanged push confirms it.
      if (!_enquiryOnlyIds.contains(row.id)) _applyUnreadDelta(-row.unreadCount);
    }
    try {
      await ApiService.post('/chat/conversations/$conversationId/read', {});
      await loadConversations();
    } catch (_) {
      // The optimistic zero above already reflects what SHOULD be true — if the POST
      // actually failed to even reach the server, retry once in the background rather than
      // silently leaving the row wrong until some unrelated future sync happens to correct
      // it. If the POST actually succeeded server-side and only this response was lost, the
      // backend's own MarkRead now also pushes a live UnreadCountChanged event (reaching
      // this exact conversation's row via applyUnreadCountChanged), so this reconciles
      // either way.
      unawaited(loadConversations());
    }
  }

  // Called by ChatHubService when a live "UnreadCountChanged" event arrives —
  // zero REST call, mirrors BannerController.applyFromPush.
  void applyUnreadCountChanged(String conversationId, int newUnreadCount) {
    final index = conversations.indexWhere((c) => c.id == conversationId);
    final inFound = _patchFound(conversationId, (c) => _copy(c, lastMessageAt: DateTime.now(), unreadCount: newUnreadCount));
    if (index != -1) {
      final c = conversations[index];
      // Exact delta: the push carries this conversation's authoritative new count, and we
      // know what the row held locally — the total moves by precisely the difference.
      final oldUnreadCount = c.unreadCount;
      conversations[index] = _copy(c, lastMessageAt: DateTime.now(), unreadCount: newUnreadCount);
      conversations.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      if (!_enquiryOnlyIds.contains(conversationId)) _applyUnreadDelta(newUnreadCount - oldUnreadCount);
      // Newly unread but not in the filtered list: only the server says whether it matches.
      if (!inFound && criteria.unread && newUnreadCount > 0) unawaited(loadFound());
    } else {
      // Conversation isn't in the loaded pages — no local row, so no precise delta is
      // knowable. Reload the list for the row AND re-anchor the total from the server.
      reloadPreservingPages();
      fetchUnreadCount();
    }
  }

  // Called by ChatHubService on a live "MessageReceived" event — bumps the
  // conversation-list preview/timestamp immediately, and broadcasts the raw
  // message for whichever conversation screen (if any) is currently open.
  void applyIncomingMessage(Map<String, dynamic> data) {
    final message = MessageModel.fromJson(data);
    if (_realChatTypes.contains(message.type) && _enquiryOnlyIds.remove(message.conversationId)) {
      unawaited(fetchUnreadCount());
    }
    // Falls back to the previous preview for message types without a plain 'text' payload field (contact/schedule cards).
    final text = message.payload['text'] as String?;
    _patchFound(message.conversationId, (c) => _copy(c, lastMessageAt: message.createdAt, lastMessagePreview: text));
    final index = conversations.indexWhere((c) => c.id == message.conversationId);
    if (index != -1) {
      conversations[index] = _copy(conversations[index], lastMessageAt: message.createdAt, lastMessagePreview: text);
      conversations.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    } else {
      reloadPreservingPages();
    }
    incomingMessage.value = message;
  }

  void applyMessagesRead(Map<String, dynamic> data) => readEvent.value = data;

  // Called by ChatHubService on a live "MessageUpdated" event — an EXISTING message's state
  // changed (e.g. a schedule proposal marked "superseded" by a counter-offer), not a new
  // unread item, so this never touches the conversation list's preview/unread count —
  // only broadcasts for whichever conversation screen (if any) is currently open to swap
  // the matching message in place.
  void applyMessageUpdated(Map<String, dynamic> data) => messageUpdated.value = MessageModel.fromJson(data);

  void notifyHubReconnected() => hubReconnected.value = DateTime.now();

  // Called by ChatHubService on a live "ConversationStatusChanged" event (block/unblock by
  // either party) — updates the Chats-list row's status immediately (drives the dimmed
  // avatar/block badge in chats_list_screen.dart) and broadcasts for whichever conversation
  // screen (if any) is currently open, same two-surface shape as applyIncomingMessage.
  // isBlockedByMe is pre-computed by ChatHubService (which already compares the push's
  // blockedByUserId against the logged-in user's own id, the same place isMine is derived
  // for incoming messages) — only meaningful when status == 'Blocked'.
  void applyConversationStatusChanged(String conversationId, String status, {bool isBlockedByMe = false}) {
    _patchFound(conversationId, (c) => _copy(c, status: status, isBlockedByMe: isBlockedByMe));
    final index = conversations.indexWhere((c) => c.id == conversationId);
    if (index != -1) conversations[index] = _copy(conversations[index], status: status, isBlockedByMe: isBlockedByMe);
    conversationStatusChanged.value = {'conversationId': conversationId, 'status': status, 'isBlockedByMe': isBlockedByMe};
  }

  // ── Message history ───────────────────────────────────────────

  // Pass exactly one of before/after — before is normal backward history-scrolling, after is
  // the reconnect catch-up path ("everything since the last message I already have"). hasMore
  // is true when this page was full-length (server-side heuristic, same one the conversations-
  // list pagination already uses) — drives both load-older-on-scroll-to-top and looping the
  // reconnect catch-up until it's genuinely caught up, not just fetched one page of the gap.
  Future<({List<MessageModel> items, String? status, bool hasMore})> getMessages(String conversationId, {DateTime? before, DateTime? after}) async {
    assert(before == null || after == null, 'Pass either before or after, not both');
    try {
      final params = <String, dynamic>{};
      if (before != null) params['before'] = before.toIso8601String();
      if (after != null) params['after'] = after.toIso8601String();
      final res = await ApiService.get(
        '/chat/conversations/$conversationId/messages',
        params: params.isEmpty ? null : params,
      );
      final items = (res['data']['items'] as List)
          .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final status = res['data']['conversationStatus'] as String?;
      final hasMore = res['data']['hasMore'] as bool? ?? false;
      return (items: items, status: status, hasMore: hasMore);
    } catch (_) {
      return (items: <MessageModel>[], status: null, hasMore: false);
    }
  }

  Future<bool> blockUser(String userId) async {
    try {
      await ApiService.post('/chat/users/$userId/block', {});
      return true;
    } catch (e) {
      AppToast.error(DioErrorMapper.toMessage(
        e,
        'Could not block this user. Please try again.',
        showRawMessageForStatusCodes: const {400, 403},
      ));
      return false;
    }
  }

  Future<bool> unblockUser(String userId) async {
    try {
      await ApiService.post('/chat/users/$userId/unblock', {});
      return true;
    } catch (e) {
      AppToast.error(DioErrorMapper.toMessage(
        e,
        'Could not unblock this user. Please try again.',
        showRawMessageForStatusCodes: const {400, 403},
      ));
      return false;
    }
  }
}
