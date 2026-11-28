import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/chat_kit.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/design/extra/ext_notifications.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/notification_types.dart';
import '../config/shell_kind.dart';
import '../config/notification_strings.dart';
import '../controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../features/buddy/notices/controllers/notices_controller.dart';
import '../features/buddy/notices/models/notice_models.dart';
import '../features/buddy/notices/widgets/inbox_feed.dart';
import '../features/buddy/notices/widgets/notice_row.dart';
import '../features/owner_core/session/owner_notice_registry.dart';
import '../features/buddy/notices/widgets/inbox_flat_row.dart';
import '../config/notification_inbox_strings.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../features/owner_core/plan/plan_expired_tap.dart';
import '../utils/app_date_format.dart';
import '../utils/app_toast.dart';
import '../utils/notification_visuals.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _ctrl = Get.find<NotificationController>();
  final _scrollCtrl = ScrollController();
  final _notices = NoticesController.maybe;
  final _unreadOnly = false.obs;

  @override
  void initState() {
    super.initState();
    _ctrl.loadNotifications(reset: true);
    _notices?.refreshFirstPage();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200) {
      _ctrl.loadMoreNotifications();
      _notices?.loadMore();
    }
  }

  Future<void> _refresh() => Future.wait([_ctrl.loadNotifications(reset: true), if (_notices != null) _notices.refreshFirstPage()]);

  void _openNotice(Notice n) {
    if (!n.isRead && _ctrl.unreadCount.value > 0) _ctrl.unreadCount.value--;
    _notices?.markRead(n.id);
    final view = OwnerNoticeRegistry.viewOf(n);
    final live = AppRoutes.liveTarget(view?.route, view?.args);
    if (live == null) return;
    if (!Get.find<AuthController>().canOpenRoute(live.route)) {
      AppToast.info('This is no longer available.');
      return;
    }
    NotificationService.to.openActionRoute(live.route, live.args);
  }

  void _openNotification(NotificationModel n) {
    _ctrl.markRead(n.id);
    if (PlanExpiredTap.handles(n.type)) {
      PlanExpiredTap.open();
      return;
    }
    final live = AppRoutes.liveTarget(n.actionRoute, n.actionArguments);
    if (live == null || live.route == AppRoutes.notifications) return;
    if (!Get.find<AuthController>().canOpenRoute(live.route)) {
      AppToast.info('This is no longer available.');
      return;
    }
    if (ShellState.isOwner && NotificationTypeKeys.opensOwnerHome.contains(n.type)) {
      Get.find<AuthController>().openTab(AppTabs.home);
      return;
    }
    NotificationService.to.openActionRoute(live.route, live.args);
  }

  static final ListingTone _tone = ListingTone.indigo;

  static bool _isUnread(InboxItem i) => switch (i) {
        OldRowItem(row: final n) => !n.isRead,
        NoticeItem(notice: final n) => !n.isRead,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ListingPalette.indigo.page,
      body: SafeArea(
        bottom: false,
        child: Obx(() {
          final loading = _ctrl.isLoading.value;
          final loadingMore = _ctrl.isLoadingMore.value;
          final oldHasMore = _ctrl.hasMoreNotifications.value;
          final noticeList = _notices?.notices.toList() ?? const <Notice>[];
          final noticesHasMore = _notices?.nextCursor.value != null;
          final loadingMore2 = _notices?.isLoadingMore.value ?? false;
          final hasMore = oldHasMore || noticesHasMore;
          final all = InboxFeed.merge(_ctrl.notifications.toList(), noticeList, oldHasMore: oldHasMore, noticesHasMore: noticesHasMore);
          final unreadCount = all.where(_isUnread).length;
          final anyUnread = unreadCount > 0 || _ctrl.unreadCount.value > 0;
          final onlyUnread = _unreadOnly.value;
          final items = onlyUnread ? all.where(_isUnread).toList() : all;
          final canSettings = Get.isRegistered<AuthController>() && Get.find<AuthController>().canUseTravellerFeatures;
          return Column(
            children: [
              _NotificationsHeader(
                tone: _tone,
                showSettings: canSettings,
                showMenu: anyUnread,
                onBack: () => Get.back(),
                onSettings: () => Get.toNamed(AppRoutes.notificationSettings),
                onMarkAll: _ctrl.markAllRead,
              ),
              if (all.isNotEmpty)
                _FilterChips(
                  unreadOnly: onlyUnread,
                  unreadCount: unreadCount,
                  onAll: () => _unreadOnly.value = false,
                  onUnread: () => _unreadOnly.value = true,
                ),
              Expanded(child: _body(loading && all.isEmpty, items, all.isEmpty, hasMore || loadingMore || loadingMore2, onlyUnread)),
            ],
          );
        }),
      ),
    );
  }

  Widget _body(bool shimmer, List<InboxItem> items, bool noneAtAll, bool more, bool onlyUnread) {
    if (shimmer) return _buildShimmer();
    if (noneAtAll && _ctrl.loadFailed.value) {
      return _centred(StateCard3D(
        tone: ListingTone.cC,
        art: TravelIcon.route,
        title: NotificationStrings.loadFailedTitle,
        message: NotificationStrings.loadFailedBody,
        actionLabel: NotificationStrings.retry,
        onAction: _refresh,
        layout: StateLayout.tall,
        actionBelow: true,
      ));
    }
    if (items.isEmpty) return _buildEmpty(onlyUnread && !noneAtAll);

    final cells = groupByDay<InboxItem>(items, (n) => n.time);
    return RefreshIndicator(
      color: _tone.g2,
      backgroundColor: DesignColors.surface,
      displacement: DS.s(30),
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        padding: EdgeInsets.only(bottom: DS.s(20) + AppInsets.bottomViewPadding(context)),
        itemCount: cells.length + (more ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == cells.length) return const NotificationMoreSpinner();
          final cell = cells[i];
          return switch (cell) {
            DayHeaderCell<InboxItem>() => DayLabel3D(cell.label),
            DayItemCell<InboxItem>(item: final item) => EntranceOnce(
                key: ValueKey(item.key),
                index: i,
                child: switch (item) {
                  OldRowItem(row: final n) => _NotificationRow(
                      notification: n,
                      dateText: AppDateFormat.time(n.createdAt),
                      onTap: () => _openNotification(n),
                    ),
                  NoticeItem(notice: final n) => NoticeRow(notice: n, onTap: () => _openNotice(n)),
                },
              ),
          };
        },
      ),
    );
  }

  Widget _centred(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: EdgeInsets.only(bottom: DS.s(20) + AppInsets.bottomViewPadding(context)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - DS.s(20) - AppInsets.bottomViewPadding(context)),
            child: Center(child: child),
          ),
        ),
      );

  Widget _buildEmpty(bool unreadFilter) => _centred(StateCard3D(
        tone: _tone,
        art: NotificationLook.bell,
        title: unreadFilter ? NotificationInboxStrings.noUnread : 'No notifications yet',
        message: unreadFilter ? null : "You'll see updates here as they happen.",
        layout: StateLayout.tall,
      ));

  Widget _buildShimmer() => ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: 6,
        itemBuilder: (_, i) => i == 0 ? const NotificationDaySkeleton() : const NotificationCardSkeleton(),
      );
}

class _NotificationRow extends StatelessWidget {
  final NotificationModel notification;
  final String dateText;
  final VoidCallback onTap;

  const _NotificationRow({required this.notification, required this.dateText, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final kind = NotificationVisuals.kind(notification.type, notification.title);
    final route = notification.actionRoute;
    final tag = NotificationVisuals.listingKind(route, type: notification.type);
    final owner = NotificationVisuals.levelLook(notification.type, route, '${notification.title} ${notification.body}') ?? NotificationVisuals.ownerLook(notification.type, route);
    final tone = owner?.tone ?? NotificationTone.of(kind.name);
    final icon = switch (kind) {
      NotificationKind.approved => Icons.check_circle_rounded,
      NotificationKind.rejected => Icons.cancel_rounded,
      NotificationKind.takedown => Icons.flag_rounded,
      NotificationKind.other => InboxGlyphs.of(tag),
    };
    return InboxFlatRow(
      leading: InboxGlyph(icon: icon, tone: tone),
      line: [TextSpan(text: notification.title, style: InboxFlatRow.strong)],
      body: notification.body,
      time: dateText,
      tag: tag,
      tagTone: tone,
      isRead: notification.isRead,
      semanticLabel: notification.body.isEmpty ? notification.title : '${notification.title}. ${notification.body}',
      onTap: onTap,
    );
  }
}

class _NotificationsHeader extends StatelessWidget {
  const _NotificationsHeader({
    required this.tone,
    required this.showSettings,
    required this.showMenu,
    required this.onBack,
    required this.onSettings,
    required this.onMarkAll,
  });

  final ListingTone tone;
  final bool showSettings;
  final bool showMenu;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final VoidCallback onMarkAll;

  static const Key settingsKey = ValueKey('notifications_settings');
  static const Key menuKey = ValueKey('notifications_menu');
  static const Key markAllKey = ValueKey('notifications_mark_all');

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    const size = 46.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), DS.gv(6)),
      child: SizedBox(
        height: DS.s(size),
        child: Row(
          children: [
            ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: tone, size: size),
            Gap.h(12),
            Expanded(
              child: Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(NotificationInboxStrings.title, maxLines: 1, softWrap: false, style: Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2)),
                ),
              ),
            ),
            if (showSettings) ...[
              Gap.h(10),
              ChatRoundButton3D(tapKey: settingsKey, icon: Icons.settings_rounded, onTap: onSettings, tooltip: NotificationInboxStrings.settings, tone: tone, size: size),
            ],
            if (showMenu) ...[
              Gap.h(10),
              PopupMenuButton<int>(
                key: menuKey,
                tooltip: NotificationInboxStrings.moreOptions,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: DS.circular(12)),
                color: DesignColors.surface,
                onSelected: (_) => onMarkAll(),
                itemBuilder: (_) => [
                  PopupMenuItem<int>(
                    key: markAllKey,
                    value: 0,
                    child: Text(NotificationInboxStrings.markAllRead, style: Ink3D.text(13, FontWeight.w600, Ink3D.title)),
                  ),
                ],
                child: IgnorePointer(child: ChatRoundButton3D(icon: Icons.more_vert_rounded, onTap: () {}, tooltip: '', tone: tone, size: size)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.unreadOnly, required this.unreadCount, required this.onAll, required this.onUnread});

  final bool unreadOnly;
  final int unreadCount;
  final VoidCallback onAll;
  final VoidCallback onUnread;

  static const Key allKey = ValueKey('notifications_chip_all');
  static const Key unreadKey = ValueKey('notifications_chip_unread');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(6), DS.s(18), DS.gv(4)),
      child: Row(
        children: [
          KitChoiceChip(key: allKey, label: NotificationInboxStrings.all, selected: !unreadOnly, onTap: onAll),
          Gap.h(8),
          KitChoiceChip(key: unreadKey, label: NotificationInboxStrings.unread(unreadCount), selected: unreadOnly, onTap: onUnread),
        ],
      ),
    );
  }
}
