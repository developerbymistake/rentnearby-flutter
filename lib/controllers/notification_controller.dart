import 'package:get/get.dart';
import '../features/buddy/buddy_live.dart';
import '../features/buddy/notices/controllers/notices_controller.dart';
import '../models/notification_model.dart';
import '../repositories/notification_repository.dart';
import '../utils/keyset_page.dart';

abstract final class NoticeClearTab {
  static const String all = 'all';
  static const String plans = 'plans';
}

/// Owns the Home-screen bell's unread badge and the notification inbox list. [unreadCount] is
/// fetched once per session at onInit() and again on app resume (see main_screen.dart) — that REST
/// anchor alone already covers cold-start/reopen-after-close correctly and is unchanged.
/// [applyLiveNotification] is the separate foreground-live path: NotificationHubService's
/// session-wide "NotificationReceived" push reaches this controller for every event, so the
/// badge/list update immediately instead of waiting for the next resume or a manual
/// pull-to-refresh.
class NotificationController extends GetxController {
  final unreadCount = 0.obs;
  final notifications = <NotificationModel>[].obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final hasMoreNotifications = false.obs;
  final loadFailed = false.obs;
  Object? loadError;
  Object? writeError;
  int _notificationsPage = 1;
  String? _cursor;
  // Bumped on every loadNotifications() call — a pull-to-refresh racing an in-flight
  // loadMoreNotifications() (or vice versa) would otherwise let whichever response lands second
  // silently corrupt the list (e.g. a late page-N append landing after a fresh reset). Only the
  // response matching the latest request id is applied.
  int _requestId = 0;
  bool _listLoaded = false;
  Worker? _noticeTick;

  NotificationRepository get _repo => Get.find<NotificationRepository>();

  @override
  void onInit() {
    super.onInit();
    loadUnreadCount();
    _noticeTick = ever<int>(BuddyLive.notices, (_) => loadUnreadCount());
  }

  @override
  void onClose() {
    _noticeTick?.dispose();
    super.onClose();
  }

  Future<void> loadUnreadCount() async {
    try {
      unreadCount.value = await _repo.getUnreadCount();
    } catch (_) {
      // Best-effort — a network hiccup just means the badge stays at its last-known count.
    }
  }

  Future<void> loadNotifications({bool reset = true}) async {
    final requestId = ++_requestId;
    if (reset) {
      _notificationsPage = 1;
      isLoading.value = true;
    } else {
      isLoadingMore.value = true;
    }
    try {
      final result = await _repo.getNotifications(cursor: reset ? null : _cursor, page: _notificationsPage);
      // A newer loadNotifications() call (refresh or load-more) superseded this one — discard
      // this response rather than letting it corrupt whatever the newer call already applied.
      if (requestId != _requestId) return;
      if (reset) {
        notifications.value = result.items;
        _listLoaded = true;
        loadFailed.value = false;
      } else {
        notifications.addAll(KeysetPage.appendNew(notifications, result.items, (n) => n.id));
      }
      _cursor = result.nextCursor;
      hasMoreNotifications.value = result.hasMore;
    } catch (e) {
      if (requestId == _requestId) {
        if (reset) {
          loadError = e;
          loadFailed.value = true;
        } else {
          _notificationsPage--;
        }
      }
    } finally {
      if (requestId == _requestId) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  Future<void> loadMoreNotifications() async {
    if (!hasMoreNotifications.value || isLoadingMore.value) return;
    _notificationsPage++;
    await loadNotifications(reset: false);
  }

  Future<void> markRead(String id) async {
    final idx = notifications.indexWhere((n) => n.id == id);
    if (idx == -1 || notifications[idx].isRead) return;

    // Optimistic — flip locally and decrement the badge immediately, the API call is fire-and-forget best-effort
    // since MarkNotificationRead is idempotent server-side regardless of retry/failure.
    notifications[idx] = notifications[idx].copyWith(isRead: true);
    if (unreadCount.value > 0) unreadCount.value--;

    try {
      await _repo.markRead(id);
    } catch (_) {}
  }

  /// False when the server did not take it; the rows and the bell are then put back.
  Future<bool> markAllRead() async {
    final noticeCtrl = NoticesController.maybe;
    final hadUnread = notifications.any((n) => !n.isRead) || (noticeCtrl?.notices.any((n) => !n.isRead) ?? false) || unreadCount.value > 0;
    if (!hadUnread) return true;

    final unreadIds = {for (final n in notifications) if (!n.isRead) n.id};
    final noticeRows = noticeCtrl?.notices.toList();
    final noticeUnread = noticeCtrl?.unread.value ?? 0;
    final keepUnread = unreadCount.value;
    notifications.value = notifications.map((n) => n.copyWith(isRead: true)).toList();
    noticeCtrl?.markAllReadLocal();
    unreadCount.value = 0;

    try {
      await _repo.markAllRead();
      return true;
    } catch (e) {
      writeError = e;
      notifications.value = [for (final n in notifications) unreadIds.contains(n.id) ? n.copyWith(isRead: false) : n];
      if (noticeCtrl != null && noticeRows != null) {
        noticeCtrl.notices.assignAll(noticeRows);
        noticeCtrl.unread.value = noticeUnread;
      }
      unreadCount.value = keepUnread;
      return false;
    }
  }

  Future<bool> clearAll({required String tab, required void Function() clearLocal, required void Function() restoreLocal}) async {
    final keepRows = notifications.toList();
    final keepMore = hasMoreNotifications.value;
    final keepCursor = _cursor;
    final keepUnread = unreadCount.value;
    final all = tab == NoticeClearTab.all;
    if (all) {
      notifications.clear();
      hasMoreNotifications.value = false;
      _cursor = null;
      unreadCount.value = 0;
    }
    clearLocal();
    try {
      await _repo.clearAll(tab);
      if (!all) loadUnreadCount();
      return true;
    } catch (e) {
      writeError = e;
      if (all) {
        notifications.assignAll(keepRows);
        hasMoreNotifications.value = keepMore;
        _cursor = keepCursor;
        unreadCount.value = keepUnread;
      }
      restoreLocal();
      return false;
    }
  }

  /// Driven by NotificationHubService's live "NotificationReceived" push — called unconditionally for
  /// every event regardless of [Map] `type`.
  /// unreadCount is incremented unconditionally — the badge should always reflect a genuinely
  /// new push — but the row is only prepended into [notifications] when the list is both already
  /// loaded AND fully paginated (`!hasMoreNotifications`). This list is keyset-paged (`_cursor`), so inserting locally while further pages
  /// are still unfetched would desync the in-memory list from the next loadMoreNotifications()
  /// page fetch (a duplicate or skipped row) — safe only once every page is already in memory,
  /// same as this codebase's other server-anchored counts falling back to "next real fetch picks
  /// up the true value" rather than guessing at a local patch it can't fully reconcile.
  void applyLiveNotification(Map<String, dynamic> data) {
    if (BuddyPushSync.isBuddyType(data['type'] as String?)) {
      loadUnreadCount();
      return;
    }
    unreadCount.value++;
    if (!_listLoaded || hasMoreNotifications.value) return;
    try {
      notifications.insert(
        0,
        NotificationModel(
          id: data['id'] as String,
          type: data['type'] as String? ?? '',
          title: data['title'] as String? ?? '',
          body: data['body'] as String? ?? '',
          actionRoute: data['actionRoute'] as String?,
          actionArguments: NotificationModel.parseArguments(data['actionArguments']),
          isRead: false,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // Malformed/missing id — the unreadCount increment above still stands (a real push landed
      // server-side regardless); the row itself just won't appear until the next loadNotifications().
    }
  }
}
